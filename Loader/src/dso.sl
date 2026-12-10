mod loader.dso;
import "./elf.sl";
import "./io.sl";
import "./mem.sl";
import "loader/arch/syscall.sl";

/// ELF `PT_LOAD` and `mmap` protection and flag constants.
pub mod mmap_const {
	/// Memory protection flags (`PROT_*`).
	pub mod prot {
		/// No access (`PROT_NONE`).
		pub const let NONE u32 = 0;
		/// Readable pages (`PROT_READ`).
		pub const let READ u32 = 1;
		/// Writable pages (`PROT_WRITE`).
		pub const let WRITE u32 = 2;
		/// Executable pages (`PROT_EXEC`).
		pub const let EXEC u32 = 4;
	}

	/// Mapping flags (`MAP_*`).
	pub mod map {
		/// Private copy-on-write mapping (`MAP_PRIVATE`).
		pub const let PRIVATE u32 = 0x02;
		/// Fixed virtual address mapping (`MAP_FIXED`).
		pub const let FIXED u32 = 0x10;
		/// Anonymous zero-filled mapping (`MAP_ANONYMOUS`).
		pub const let ANONYMOUS u32 = 0x20;
	}

	/// Read-only open flag (`O_RDONLY`).
	pub const let O_RDONLY u32 = 0;
}

/// Loaded ELF object descriptor (main executable, loader, or shared library).
pub struct Dso {
	/// Path or display name of the mapped object.
	pub name ?[*]u8,
	/// Base address of the reserved virtual address range.
	pub base usize,
	/// Difference between mapped virtual address and ELF `p_vaddr`.
	pub load_bias usize,
	/// Pointer to the object's program header table.
	pub phdr ?[*]loader.elf.Phdr,
	/// Number of program header entries.
	pub phnum usize,
	/// Pointer to the object's `PT_DYNAMIC` table.
	pub dynamic ?[*]loader.elf.Dyn,
	/// Dynamic string table pointer (`DT_STRTAB`).
	pub strtab ?[*]u8,
	/// Size of the dynamic string table (`DT_STRSZ`).
	pub strsz usize,
	/// Dynamic symbol table pointer (`DT_SYMTAB`).
	pub symtab ?[*]loader.elf.Sym,
	/// GNU hash table pointer (`DT_GNU_HASH`).
	pub gnu_hash ?[*]u32,
	/// SysV hash table pointer (`DT_HASH`).
	pub sysv_hash ?[*]u32,
	/// Explicit-addend relocation table (`DT_RELA`).
	pub rela ?[*]loader.elf.Rela,
	/// Size of `DT_RELA` in bytes (`DT_RELASZ`).
	pub relasz usize,
	/// PLT relocation table (`DT_JMPREL`).
	pub jmprel ?[*]loader.elf.Rela,
	/// Size of `DT_JMPREL` in bytes (`DT_PLTRELSZ`).
	pub pltrelsz usize,
	/// Compact relative relocation table (`DT_RELR`).
	pub relr ?[*]usize,
	/// Size of `DT_RELR` in bytes (`DT_RELRSZ`).
	pub relrsz usize,
	/// Legacy initialization function address (`DT_INIT`).
	pub init_fn usize,
	/// Initialization function pointer array (`DT_INIT_ARRAY`).
	pub init_array ?[*]usize,
	/// Size of `DT_INIT_ARRAY` in bytes (`DT_INIT_ARRAYSZ`).
	pub init_arraysz usize,
	/// Search path from `DT_RUNPATH`.
	pub runpath ?[*]u8,
	/// Legacy search path from `DT_RPATH`.
	pub rpath ?[*]u8,
	/// Shared object name from `DT_SONAME`.
	pub soname ?[*]u8,
	/// Start virtual address of `PT_GNU_RELRO`.
	pub relro_addr usize,
	/// Size in bytes of `PT_GNU_RELRO`.
	pub relro_size usize,
	/// Whether `PT_GNU_RELRO` is present.
	pub has_relro bool,
	/// Template virtual address from `PT_TLS`.
	pub tls_vaddr usize,
	/// Initialized `.tdata` byte size from `PT_TLS`.
	pub tls_filesz usize,
	/// Total TLS block byte size including `.tbss`.
	pub tls_memsz usize,
	/// Required TLS alignment in bytes.
	pub tls_align usize,
	/// Assigned static TLS module ID (1-based).
	pub tls_modid usize,
	/// Assigned static TLS offset relative to thread pointer.
	pub tls_offset usize,
	/// Whether `PT_TLS` is present.
	pub has_tls bool,
	/// Whether relocations and `RELRO` have been applied.
	pub relocated bool,
	/// Whether `DT_INIT` and `DT_INIT_ARRAY` have executed.
	pub initialized bool,
	/// Debugger rendezvous `LinkMap` node.
	pub link_map loader.elf.LinkMap
}

/// Dynamically growable list of loaded `Dso` entries backed by `mmap`.
pub struct DsoList {
	/// Backing array of `Dso` entries.
	pub items ?[*]mut Dso,
	/// Number of populated `Dso` entries.
	pub len usize,
	/// Allocated capacity in entries.
	pub cap usize,
	/// System page size in bytes.
	pub page_size usize,
	/// Directory containing the main executable for `$ORIGIN` expansion.
	pub exec_dir []u8,
	/// Optional `STELLA_LIBRARY_PATH` environment value.
	pub stella_lib_path ?[*]u8,
	/// Optional `LD_LIBRARY_PATH` environment value.
	pub ld_lib_path ?[*]u8
}

/// Allocates zero-initialized pages using `mmap`.
pub fn alloc_pages(size usize, page_size usize) [*]mut u8 {
	let aligned = loader.mem.align.up(size, page_size);
	let res = loader.arch.syscall.mmap(
		0,
		aligned,
		mmap_const.prot.READ | mmap_const.prot.WRITE,
		mmap_const.map.PRIVATE | mmap_const.map.ANONYMOUS,
		-1,
		0
	);
	if res < 0 {
		loader.io.fatal.msg("mmap failed during loader allocation");
	}
	loader.mem.mut_ptr.many_at<u8>(res cast usize)
}

/// Growable `DsoList` management helpers.
pub mod list {
	/// Initializes an empty `DsoList`.
	pub fn init(page_size usize) DsoList {
		let cap usize = 16;
		let bytes = cap * @of.size(Dso);
		let mem = alloc_pages(bytes, page_size);
		.{
			items = mem cast ?[*]mut Dso,
			len = 0,
			cap = cap,
			page_size = page_size,
			exec_dir = ".",
			stella_lib_path = null,
			ld_lib_path = null
		}
	}

	/// Appends a zeroed `Dso` slot to `dso_list` and returns a mutable pointer to it.
	pub fn push(dso_list *mut DsoList) *mut Dso {
		let cur_opt = dso_list.items;
		if cur_opt == null {
			loader.io.fatal.msg("uninitialized DsoList");
		}
		let mut items_addr = cur_opt cast usize;
		if dso_list.len >= dso_list.cap {
			let new_cap = dso_list.cap * 2;
			let new_mem = alloc_pages(new_cap * @of.size(Dso), dso_list.page_size);
			let old_bytes = dso_list.len * @of.size(Dso);
			loader.mem.copy(new_mem, loader.mem.at.many<u8>(items_addr), old_bytes);
			let old_aligned = loader.mem.align.up(
				dso_list.cap * @of.size(Dso),
				dso_list.page_size
			);
			let _ = loader.arch.syscall.munmap(items_addr, old_aligned);
			items_addr = new_mem cast usize;
			dso_list.items = new_mem cast ?[*]mut Dso;
			dso_list.cap = new_cap;
		}
		let items = loader.mem.mut_ptr.many_at<Dso>(items_addr);
		let slot = &items[dso_list.len];
		loader.mem.set(slot cast [*]mut u8, 0, @of.size(Dso));
		dso_list.len += 1;
		slot
	}
}

/// Parses `PT_DYNAMIC` entries for `dso`.
pub fn parse_dynamic(dso *mut Dso) {
	let dyn_arr = dso.dynamic;
	if dyn_arr == null {
		return;
	}
	let mut strtab_val usize = 0;
	let mut symtab_val usize = 0;
	let mut gnu_hash_val usize = 0;
	let mut sysv_hash_val usize = 0;
	let mut rela_val usize = 0;
	let mut jmprel_val usize = 0;
	let mut relr_val usize = 0;
	let mut init_val usize = 0;
	let mut init_array_val usize = 0;
	let mut runpath_off usize = 0;
	let mut rpath_off usize = 0;
	let mut soname_off usize = 0;
	let mut has_runpath = false;
	let mut has_rpath = false;
	let mut has_soname = false;

	for let mut i usize = 0; dyn_arr[i].tag != loader.elf.dt.NULL; i += 1 {
		let tag = dyn_arr[i].tag;
		let val = dyn_arr[i].val;
		if tag == loader.elf.dt.STRTAB {
			strtab_val = val;
		} else if tag == loader.elf.dt.SYMTAB {
			symtab_val = val;
		} else if tag == loader.elf.dt.STRSZ {
			dso.strsz = val;
		} else if tag == loader.elf.dt.GNU_HASH {
			gnu_hash_val = val;
		} else if tag == loader.elf.dt.HASH {
			sysv_hash_val = val;
		} else if tag == loader.elf.dt.RELA {
			rela_val = val;
		} else if tag == loader.elf.dt.RELASZ {
			dso.relasz = val;
		} else if tag == loader.elf.dt.JMPREL {
			jmprel_val = val;
		} else if tag == loader.elf.dt.PLTRELSZ {
			dso.pltrelsz = val;
		} else if tag == loader.elf.dt.RELR {
			relr_val = val;
		} else if tag == loader.elf.dt.RELRSZ {
			dso.relrsz = val;
		} else if tag == loader.elf.dt.INIT {
			init_val = val;
		} else if tag == loader.elf.dt.init.ARRAY {
			init_array_val = val;
		} else if tag == loader.elf.dt.init.ARRAYSZ {
			dso.init_arraysz = val;
		} else if tag == loader.elf.dt.RUNPATH {
			runpath_off = val;
			has_runpath = true;
		} else if tag == loader.elf.dt.RPATH {
			rpath_off = val;
			has_rpath = true;
		} else if tag == loader.elf.dt.SONAME {
			soname_off = val;
			has_soname = true;
		}
	}

	let bias = dso.load_bias;
	if strtab_val != 0 {
		dso.strtab = (bias + strtab_val) cast ?[*]u8;
	}
	if symtab_val != 0 {
		dso.symtab = (bias + symtab_val) cast ?[*]loader.elf.Sym;
	}
	if gnu_hash_val != 0 {
		dso.gnu_hash = (bias + gnu_hash_val) cast ?[*]u32;
	}
	if sysv_hash_val != 0 {
		dso.sysv_hash = (bias + sysv_hash_val) cast ?[*]u32;
	}
	if rela_val != 0 {
		dso.rela = (bias + rela_val) cast ?[*]loader.elf.Rela;
	}
	if jmprel_val != 0 {
		dso.jmprel = (bias + jmprel_val) cast ?[*]loader.elf.Rela;
	}
	if relr_val != 0 {
		dso.relr = (bias + relr_val) cast ?[*]usize;
	}
	if init_val != 0 {
		dso.init_fn = bias + init_val;
	}
	if init_array_val != 0 {
		dso.init_array = (bias + init_array_val) cast ?[*]usize;
	}
	let strs = dso.strtab;
	if strs != null {
		if has_runpath {
			dso.runpath = strs + runpath_off;
		}
		if has_rpath {
			dso.rpath = strs + rpath_off;
		}
		if has_soname {
			dso.soname = strs + soname_off;
		}
	}
	dso.link_map.addr = dso.load_bias;
	dso.link_map.name = dso.name;
	dso.link_map.ld = dyn_arr cast ?*loader.elf.Dyn;
}

/// Populates `dso` metadata from an already-mapped `Phdr` table (e.g. main executable).
pub fn init_from_phdrs(
	dso *mut Dso,
	phdrs [*]loader.elf.Phdr,
	phnum usize,
	name ?[*]u8
) {
	dso.name = name;
	dso.phdr = phdrs;
	dso.phnum = phnum;

	let mut bias usize = 0;
	let mut has_pt_phdr = false;
	for let mut i usize = 0; i < phnum; i += 1 {
		if phdrs[i].type_ == loader.elf.pt.PHDR {
			bias = (phdrs cast usize) -% phdrs[i].vaddr;
			has_pt_phdr = true;
			break;
		}
	}
	if !has_pt_phdr {
		bias = 0;
	}
	dso.load_bias = bias;
	dso.base = bias;

	for let mut i usize = 0; i < phnum; i += 1 {
		let p = &phdrs[i];
		if p.type_ == loader.elf.pt.DYNAMIC {
			dso.dynamic = (bias + p.vaddr) cast ?[*]loader.elf.Dyn;
		} else if p.type_ == loader.elf.pt.gnu.RELRO {
			dso.relro_addr = bias + p.vaddr;
			dso.relro_size = p.memsz;
			dso.has_relro = true;
		} else if p.type_ == loader.elf.pt.TLS {
			dso.tls_vaddr = p.vaddr;
			dso.tls_filesz = p.filesz;
			dso.tls_memsz = p.memsz;
			dso.tls_align = if p.align == 0 { 1 } else { p.align };
			dso.has_tls = true;
		}
	}
	parse_dynamic(dso);
}

fn prot_from_pflags(flags u32) u32 {
	let mut prot u32 = 0;
	if (flags & loader.elf.pf.R) != 0 {
		prot |= mmap_const.prot.READ;
	}
	if (flags & loader.elf.pf.W) != 0 {
		prot |= mmap_const.prot.WRITE;
	}
	if (flags & loader.elf.pf.X) != 0 {
		prot |= mmap_const.prot.EXEC;
	}
	prot
}

fn read_exact(fd isize, buf [*]mut u8, len usize) bool {
	let mut off usize = 0;
	for off < len {
		let n = loader.arch.syscall.read(fd, buf + off, len - off);
		if n < 0 {
			if n == -4 {
				continue;
			}
			return false;
		}
		if n == 0 {
			return false;
		}
		off += n cast usize;
	}
	true
}

/// Checks whether a library matching `name` is already loaded in `dso_list`.
pub fn find_loaded(dso_list *DsoList, name [*]u8) ?*mut Dso {
	let items = dso_list.items;
	if items == null {
		return null;
	}
	for let mut i usize = 0; i < dso_list.len; i += 1 {
		let d = &items[i];
		let sname = d.soname;
		if sname != null && loader.mem.cstr.eq(sname, name) {
			return d;
		}
		let dname = d.name;
		if dname != null && loader.mem.cstr.eq(dname, name) {
			return d;
		}
	}
	null
}

fn try_open_path(path [*]u8) isize {
	loader.arch.syscall.open(path, mmap_const.O_RDONLY, 0)
}

fn join_and_open(dir []u8, name [*]u8, out_path [*]mut u8, out_cap usize) isize {
	let name_len = loader.mem.cstr.len(name);
	if dir.len + 1 + name_len + 1 > out_cap {
		return -1;
	}
	loader.mem.copy(out_path, dir.ptr, dir.len);
	let mut pos = dir.len;
	if dir.len > 0 && dir[dir.len - 1] != ('/' cast u8) {
		out_path[pos] = '/' cast u8;
		pos += 1;
	}
	loader.mem.copy(out_path + pos, name, name_len);
	pos += name_len;
	out_path[pos] = 0;
	try_open_path(out_path cast [*]u8)
}

fn search_colon_list(
	dso_list *DsoList,
	colon_list [*]u8,
	name [*]u8,
	out_path [*]mut u8,
	out_cap usize
) isize {
	let mut start usize = 0;
	let mut i usize = 0;
	for {
		let ch = colon_list[i];
		if ch == (':' cast u8) || ch == 0 {
			let seg_len = i - start;
			if seg_len > 0 {
				let seg = (colon_list + start)[0..seg_len];
				let mut expanded_buf [1024]u8;
				let dir = if loader.mem.starts_with(seg, "$ORIGIN") {
					let rest = seg[7..seg.len];
					if dso_list.exec_dir.len + rest.len > 1024 {
						seg
					} else {
						let eb = (&expanded_buf[0]) cast [*]mut u8;
						loader.mem.copy(
							eb,
							dso_list.exec_dir.ptr,
							dso_list.exec_dir.len
						);
						loader.mem.copy(
							eb + dso_list.exec_dir.len,
							rest.ptr,
							rest.len
						);
						eb[0..(dso_list.exec_dir.len + rest.len)]
					}
				} else {
					seg
				};
				let fd = join_and_open(dir, name, out_path, out_cap);
				if fd >= 0 {
					return fd;
				}
			}
			if ch == 0 {
				break;
			}
			start = i + 1;
		}
		i += 1;
	}
	-1
}

fn open_shared_object(
	dso_list *DsoList,
	requester *Dso,
	name [*]u8,
	path_buf [*]mut u8,
	path_cap usize
) isize {
	if loader.mem.cstr.has_slash(name) {
		let nlen = loader.mem.cstr.len(name);
		if nlen + 1 <= path_cap {
			loader.mem.copy(path_buf, name, nlen + 1);
		}
		return try_open_path(name);
	}
	let runpath = requester.runpath;
	if runpath != null {
		let fd = search_colon_list(dso_list, runpath, name, path_buf, path_cap);
		if fd >= 0 {
			return fd;
		}
	}
	let rpath = requester.rpath;
	if rpath != null {
		let fd = search_colon_list(dso_list, rpath, name, path_buf, path_cap);
		if fd >= 0 {
			return fd;
		}
	}
	let slp = dso_list.stella_lib_path;
	if slp != null {
		let fd = search_colon_list(dso_list, slp, name, path_buf, path_cap);
		if fd >= 0 {
			return fd;
		}
	}
	let llp = dso_list.ld_lib_path;
	if llp != null {
		let fd = search_colon_list(dso_list, llp, name, path_buf, path_cap);
		if fd >= 0 {
			return fd;
		}
	}
	let defaults = [
		"/lib/stella",
		"/usr/local/lib/stella",
		"/usr/lib/stella",
		"/lib",
		"/usr/lib"
	];
	for let mut i usize = 0; i < defaults.len; i += 1 {
		let fd = join_and_open(defaults[i], name, path_buf, path_cap);
		if fd >= 0 {
			return fd;
		}
	}
	-1
}

/// Maps an ELF64 shared library (`ET_DYN`) into memory and appends it to `dso_list`.
pub fn load_shared(dso_list *mut DsoList, requester *Dso, name [*]u8) *mut Dso {
	let existing = find_loaded(dso_list, name);
	if existing != null {
		return existing;
	}

	let mut path_buf [2048]u8;
	let pbuf = (&path_buf[0]) cast [*]mut u8;
	let fd = open_shared_object(dso_list, requester, name, pbuf, 2048);
	if fd < 0 {
		loader.io.fatal.with_cstr("cannot open shared object", name);
	}

	let mut ehdr loader.elf.Ehdr;
	if !read_exact(fd, (&ehdr) cast [*]mut u8, @of.size(loader.elf.Ehdr)) {
		let _ = loader.arch.syscall.close(fd);
		loader.io.fatal.with_cstr("failed to read ELF header", name);
	}
	if ehdr.ident[0] != loader.elf.ident.MAG0
		|| ehdr.ident[1] != loader.elf.ident.MAG1
		|| ehdr.ident[2] != loader.elf.ident.MAG2
		|| ehdr.ident[3] != loader.elf.ident.MAG3
		|| ehdr.ident[4] != loader.elf.ident.CLASS64
		|| ehdr.ident[5] != loader.elf.ident.DATA2LSB
		|| ehdr.type_ != loader.elf.et.DYN {
		let _ = loader.arch.syscall.close(fd);
		loader.io.fatal.with_cstr("invalid ELF64 shared object", name);
	}

	let ph_bytes = ehdr.phnum cast usize * ehdr.phentsize cast usize;
	let ph_mem = alloc_pages(ph_bytes, dso_list.page_size);
	let _ = loader.arch.syscall.lseek(fd, ehdr.phoff cast i64, 0);
	if !read_exact(fd, ph_mem, ph_bytes) {
		let _ = loader.arch.syscall.close(fd);
		loader.io.fatal.with_cstr("failed to read program headers", name);
	}

	let phdrs = ph_mem cast [*]loader.elf.Phdr;
	let phnum = ehdr.phnum cast usize;
	let mut min_vaddr usize = ~0;
	let mut max_vaddr usize = 0;
	let mut has_load = false;
	for let mut i usize = 0; i < phnum; i += 1 {
		if phdrs[i].type_ == loader.elf.pt.LOAD {
			let lo = loader.mem.align.down(phdrs[i].vaddr, dso_list.page_size);
			let hi = loader.mem.align.up(
				phdrs[i].vaddr + phdrs[i].memsz,
				dso_list.page_size
			);
			if lo < min_vaddr {
				min_vaddr = lo;
			}
			if hi > max_vaddr {
				max_vaddr = hi;
			}
			has_load = true;
		}
	}
	if !has_load || max_vaddr <= min_vaddr {
		let _ = loader.arch.syscall.close(fd);
		loader.io.fatal.with_cstr("shared object has no PT_LOAD segments", name);
	}

	let span = max_vaddr - min_vaddr;
	let reservation = loader.arch.syscall.mmap(
		0,
		span,
		mmap_const.prot.NONE,
		mmap_const.map.PRIVATE | mmap_const.map.ANONYMOUS,
		-1,
		0
	);
	if reservation < 0 {
		let _ = loader.arch.syscall.close(fd);
		loader.io.fatal.with_cstr("mmap reservation failed", name);
	}
	let load_bias = (reservation cast usize) -% min_vaddr;

	for let mut i usize = 0; i < phnum; i += 1 {
		let p = &phdrs[i];
		if p.type_ != loader.elf.pt.LOAD {
			continue;
		}
		let seg_start = loader.mem.align.down(p.vaddr, dso_list.page_size);
		let file_off = loader.mem.align.down(p.offset, dso_list.page_size);
		let page_off = p.vaddr - seg_start;
		let prot = prot_from_pflags(p.flags);
		let map_prot = if p.memsz > p.filesz {
			prot | mmap_const.prot.WRITE
		} else {
			prot
		};

		if p.filesz > 0 || page_off > 0 {
			let file_end = loader.mem.align.up(
				page_off + p.filesz,
				dso_list.page_size
			);
			let res = loader.arch.syscall.mmap(
				load_bias + seg_start,
				file_end,
				map_prot,
				mmap_const.map.PRIVATE | mmap_const.map.FIXED,
				fd,
				file_off cast i64
			);
			if res < 0 {
				let _ = loader.arch.syscall.close(fd);
				loader.io.fatal.with_cstr("mmap PT_LOAD file segment failed", name);
			}
		}

		let bss_start = load_bias + p.vaddr + p.filesz;
		let bss_end = load_bias + p.vaddr + p.memsz;
		if bss_end > bss_start {
			let page_end = loader.mem.align.up(bss_start, dso_list.page_size);
			let zero_end = if bss_end < page_end { bss_end } else { page_end };
			if zero_end > bss_start {
				loader.mem.set(
					loader.mem.mut_ptr.many_at<u8>(bss_start),
					0,
					zero_end - bss_start
				);
			}
			let total_end = loader.mem.align.up(bss_end, dso_list.page_size);
			if total_end > page_end {
				let res = loader.arch.syscall.mmap(
					page_end,
					total_end - page_end,
					prot,
					mmap_const.map.PRIVATE
						| mmap_const.map.FIXED
						| mmap_const.map.ANONYMOUS,
					-1,
					0
				);
				if res < 0 {
					let _ = loader.arch.syscall.close(fd);
					loader.io.fatal.with_cstr("mmap PT_LOAD .bss failed", name);
				}
			}
			if map_prot != prot && page_end > load_bias + seg_start {
				let _ = loader.arch.syscall.mprotect(
					load_bias + seg_start,
					page_end - (load_bias + seg_start),
					prot
				);
			}
		}
	}
	let _ = loader.arch.syscall.close(fd);

	let path_len = loader.mem.cstr.len(pbuf cast [*]u8);
	let saved_name = alloc_pages(path_len + 1, dso_list.page_size);
	loader.mem.copy(saved_name, pbuf cast [*]u8, path_len + 1);

	let dso = list.push(dso_list);
	dso.name = saved_name cast ?[*]u8;
	dso.base = reservation cast usize;
	dso.load_bias = load_bias;
	dso.phdr = phdrs;
	dso.phnum = phnum;
	for let mut i usize = 0; i < phnum; i += 1 {
		let p = &phdrs[i];
		if p.type_ == loader.elf.pt.DYNAMIC {
			dso.dynamic = (load_bias + p.vaddr) cast ?[*]loader.elf.Dyn;
		} else if p.type_ == loader.elf.pt.gnu.RELRO {
			dso.relro_addr = load_bias + p.vaddr;
			dso.relro_size = p.memsz;
			dso.has_relro = true;
		} else if p.type_ == loader.elf.pt.TLS {
			dso.tls_vaddr = p.vaddr;
			dso.tls_filesz = p.filesz;
			dso.tls_memsz = p.memsz;
			dso.tls_align = if p.align == 0 { 1 } else { p.align };
			dso.has_tls = true;
		}
	}
	parse_dynamic(dso);
	dso
}

/// Applies read-only protection to `PT_GNU_RELRO` pages after relocations complete.
pub fn protect_relro(dso *Dso, page_size usize) {
	if !dso.has_relro || dso.relro_size == 0 {
		return;
	}
	let start = loader.mem.align.down(dso.relro_addr, page_size);
	let end = loader.mem.align.up(dso.relro_addr + dso.relro_size, page_size);
	if end > start {
		let _ = loader.arch.syscall.mprotect(start, end - start, mmap_const.prot.READ);
	}
}

/// Symbol table lookup helpers within a single `Dso`.
pub mod lookup {
	mod hash {
		pub fn gnu(dso *Dso, name [*]u8) ?*loader.elf.Sym {
		let ht = dso.gnu_hash;
		let syms = dso.symtab;
		let strs = dso.strtab;
		if ht == null || syms == null || strs == null {
			return null;
		}
		let nbuckets = ht[0] cast usize;
		let symoffset = ht[1];
		let bloom_size = ht[2] cast usize;
		let bloom_shift = ht[3] & 63;

		let bloom = loader.mem.at.many<usize>((ht cast usize) + 16);
		let buckets = loader.mem.at.many<u32>(
			(bloom cast usize) + bloom_size * @of.size(usize)
		);
		let chains = loader.mem.at.many<u32>((buckets cast usize) + nbuckets * 4);

		let h = loader.elf.hash.gnu(name);
		let word = bloom[((h cast usize) / 64) % bloom_size];
		let mask = ((1 cast usize) << ((h & 63) cast usize))
			| ((1 cast usize) << (((h >> bloom_shift) & 63) cast usize));
		if (word & mask) != mask {
			return null;
		}

		let mut idx = buckets[(h cast usize) % nbuckets];
		if idx < symoffset {
			return null;
		}
		for {
			let sym = &syms[idx];
			let chain_val = chains[idx - symoffset];
			if ((chain_val ^ h) >> 1) == 0 {
				let sname = strs + (sym.name cast usize);
				if loader.mem.cstr.eq(sname, name) {
					return sym;
				}
			}
			if (chain_val & 1) != 0 {
				break;
			}
			idx += 1;
		}
		null
	}

		pub fn sysv(dso *Dso, name [*]u8) ?*loader.elf.Sym {
			let ht = dso.sysv_hash;
			let syms = dso.symtab;
			let strs = dso.strtab;
			if ht == null || syms == null || strs == null {
				return null;
			}
			let nbucket = ht[0] cast usize;
			if nbucket == 0 {
				return null;
			}
			let buckets = ht + (2 cast usize);
			let chains = ht + ((2 cast usize) + nbucket);
			let h = loader.elf.hash.sysv(name);
			let mut idx = buckets[(h cast usize) % nbucket];
			for idx != 0 {
				let sym = &syms[idx];
				let sname = strs + (sym.name cast usize);
				if loader.mem.cstr.eq(sname, name) {
					return sym;
				}
				idx = chains[idx];
			}
			null
		}
	}

	/// Looks up a defined global or weak symbol in `dso`.
	pub fn in_dso(dso *Dso, name [*]u8) ?*loader.elf.Sym {
		if dso.symtab == null || dso.strtab == null {
			return null;
		}
		let sym = if dso.gnu_hash != null {
			hash.gnu(dso, name)
		} else if dso.sysv_hash != null {
			hash.sysv(dso, name)
		} else {
			null
		};
		if sym == null {
			return null;
		}
		if sym.shndx == loader.elf.info.sym.shn.UNDEF {
			return null;
		}
		if loader.elf.info.sym.bind(sym.info) == loader.elf.info.sym.stb.LOCAL {
			return null;
		}
		sym
	}
}

/// Resolved symbol location across loaded DSOs.
pub struct ResolvedSym {
	/// Defining DSO, or `null` if unresolved.
	pub dso ?*Dso,
	/// Defining ELF symbol entry, or `null` if unresolved.
	pub sym ?*loader.elf.Sym,
	/// Whether a matching symbol definition was found.
	pub found bool
}

/// Resolves `name` in breadth-first load order across `dso_list`, preferring strong over weak.
pub fn resolve_symbol(dso_list *DsoList, name [*]u8, skip_dso ?*Dso) ResolvedSym {
	let items = dso_list.items;
	if items == null {
		return .{
			dso = null,
			sym = null,
			found = false
		};
	}
	let mut weak_dso ?*Dso = null;
	let mut weak_sym ?*loader.elf.Sym = null;

	for let mut i usize = 0; i < dso_list.len; i += 1 {
		let d = &items[i];
		if skip_dso != null && (d cast usize) == (skip_dso cast usize) {
			continue;
		}
		let s = lookup.in_dso(d, name);
		if s == null {
			continue;
		}
		if loader.elf.info.sym.bind(s.info) == loader.elf.info.sym.stb.WEAK {
			if weak_sym == null {
				weak_dso = d;
				weak_sym = s;
			}
		} else {
			return .{
				dso = d,
				sym = s,
				found = true
			};
		}
	}
	if weak_sym != null {
		return .{
			dso = weak_dso,
			sym = weak_sym,
			found = true
		};
	}
	.{
		dso = null,
		sym = null,
		found = false
	}
}
