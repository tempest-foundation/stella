mod loader.main;
import "./dso.sl";
import "./elf.sl";
import "./io.sl";
import "./mem.sl";
import "./reloc.sl";
import "./tls.sl";
import "loader/arch/syscall.sl";

/// Global debugger rendezvous struct inspected via `DT_DEBUG`.
pub export let mut _r_debug loader.elf.RDebug;

/// Debugger breakpoint stub called when `link_map` changes.
$link.name
pub export fn _dl_debug_state() {}

struct BootInfo {
	phdr usize,
	phent usize,
	phnum usize,
	pagesz usize,
	base usize,
	entry usize,
	execfn ?[*]u8,
	stella_lib_path ?[*]u8,
	ld_lib_path ?[*]u8
}

fn parse_boot_info(stack_ptr usize) BootInfo {
	let sp = loader.mem.at.many<usize>(stack_ptr);
	let argc = sp[0];
	let mut p = sp + (argc + (2 cast usize));

	let mut stella_lib_path ?[*]u8 = null;
	let mut ld_lib_path ?[*]u8 = null;
	for p[0] != 0 {
		let env = loader.mem.at.many<u8>(p[0]);
		let slen = loader.mem.cstr.len(env);
		let eslice = env[0..slen];
		if loader.mem.starts_with(eslice, "STELLA_LIBRARY_PATH=") {
			stella_lib_path = env + (20 cast usize);
		} else if loader.mem.starts_with(eslice, "LD_LIBRARY_PATH=") {
			ld_lib_path = env + (16 cast usize);
		}
		p = p + (1 cast usize);
	}
	p = p + (1 cast usize);

	let mut info = BootInfo {
		phdr = 0,
		phent = 0,
		phnum = 0,
		pagesz = 4096,
		base = 0,
		entry = 0,
		execfn = null,
		stella_lib_path = stella_lib_path,
		ld_lib_path = ld_lib_path
	};
	for p[0] != loader.elf.auxv.NULL {
		let key = p[0];
		let val = p[1];
		if key == loader.elf.auxv.PHDR {
			info.phdr = val;
		} else if key == loader.elf.auxv.PHENT {
			info.phent = val;
		} else if key == loader.elf.auxv.PHNUM {
			info.phnum = val;
		} else if key == loader.elf.auxv.PAGESZ {
			if val != 0 {
				info.pagesz = val;
			}
		} else if key == loader.elf.auxv.BASE {
			info.base = val;
		} else if key == loader.elf.auxv.ENTRY {
			info.entry = val;
		} else if key == loader.elf.auxv.EXECFN {
			info.execfn = val cast ?[*]u8;
		}
		p = p + (2 cast usize);
	}
	info
}

fn find_self_base_and_dyn(at_base usize) usize {
	let ehdr = loader.mem.at.ptr<loader.elf.Ehdr>(at_base);
	let phdrs = loader.mem.at.many<loader.elf.Phdr>(at_base + ehdr.phoff);
	let phnum = ehdr.phnum cast usize;
	let mut min_vaddr usize = ~0;
	let mut dyn_vaddr usize = 0;
	for let mut i usize = 0; i < phnum; i += 1 {
		if phdrs[i].type_ == loader.elf.pt.LOAD {
			if phdrs[i].vaddr < min_vaddr {
				min_vaddr = phdrs[i].vaddr;
			}
		} else if phdrs[i].type_ == loader.elf.pt.DYNAMIC {
			dyn_vaddr = phdrs[i].vaddr;
		}
	}
	let load_bias = at_base -% min_vaddr;
	if dyn_vaddr != 0 {
		loader.reloc.self_relocate(load_bias, load_bias + dyn_vaddr);
	}
	load_bias
}

fn load_dependencies(dso_list *mut loader.dso.DsoList) {
	for let mut i usize = 0; i < dso_list.len; i += 1 {
		let items = dso_list.items;
		if items == null {
			break;
		}
		let d = &items[i];
		let dyn_arr = d.dynamic;
		let strs = d.strtab;
		if dyn_arr == null || strs == null {
			continue;
		}
		for let mut j usize = 0; dyn_arr[j].tag != loader.elf.dt.NULL; j += 1 {
			if dyn_arr[j].tag == loader.elf.dt.NEEDED {
				let lib_name = strs + dyn_arr[j].val;
				let _ = loader.dso.load_shared(dso_list, d, lib_name);
			}
		}
	}
}

fn publish_r_debug(dso_list *mut loader.dso.DsoList, ld_base usize) {
	let items = dso_list.items;
	if items == null {
		return;
	}
	_r_debug.version = 1;
	_r_debug.brk = (&_dl_debug_state) cast usize;
	_r_debug.state = loader.elf.rdebug.ADD;
	_r_debug.ldbase = ld_base;
	if dso_list.len > 0 {
		_r_debug.map = &items[0].link_map;
	} else {
		_r_debug.map = null;
	}

	for let mut i usize = 0; i < dso_list.len; i += 1 {
		let lm = &items[i].link_map;
		if i > 0 {
			lm.prev = &items[i - 1].link_map;
		} else {
			lm.prev = null;
		}
		if i + 1 < dso_list.len {
			lm.next = &items[i + 1].link_map;
		} else {
			lm.next = null;
		}
	}

	if dso_list.len > 0 {
		let dyn_arr = items[0].dynamic;
		if dyn_arr != null {
			for let mut j usize = 0; dyn_arr[j].tag != loader.elf.dt.NULL; j += 1 {
				if dyn_arr[j].tag == loader.elf.dt.DEBUG {
					dyn_arr[j].val = (&_r_debug) cast usize;
					break;
				}
			}
		}
	}
	_dl_debug_state();
	_r_debug.state = loader.elf.rdebug.CONSISTENT;
	_dl_debug_state();
}

fn run_initializers(dso_list *mut loader.dso.DsoList, argc usize, argv usize, envp usize) {
	let items = dso_list.items;
	if items == null {
		return;
	}
	// Run constructors in reverse dependency order (dependencies before main executable).
	let mut i = dso_list.len;
	for i > 0 {
		i -= 1;
		let d = &items[i];
		if d.initialized {
			continue;
		}
		d.initialized = true;
		if d.init_fn != 0 {
			let f = d.init_fn cast fn(usize, usize, usize);
			f(argc, argv, envp);
		}
		let arr = d.init_array;
		if arr != null && d.init_arraysz > 0 {
			let count = d.init_arraysz / @of.size(usize);
			for let mut k usize = 0; k < count; k += 1 {
				let addr = arr[k];
				if addr != 0 && addr != (~0 cast usize) {
					let f = addr cast fn(usize, usize, usize);
					f(argc, argv, envp);
				}
			}
		}
	}
}

fn loader_continue(info *BootInfo, stack_ptr usize, ld_base usize) usize {
	if info.phdr == 0 || info.phnum == 0 || info.entry == 0 {
		loader.io.fatal.msg("missing AT_PHDR or AT_ENTRY in auxiliary vector");
	}
	let mut dso_list = loader.dso.list.init(info.pagesz);
	dso_list.stella_lib_path = info.stella_lib_path;
	dso_list.ld_lib_path = info.ld_lib_path;
	let efn = info.execfn;
	if efn != null {
		let elen = loader.mem.cstr.len(efn);
		dso_list.exec_dir = loader.mem.dirname(efn[0..elen]);
	}

	let main_dso = loader.dso.list.push(&dso_list);
	let main_name = if info.execfn != null { info.execfn } else { c"<main>" };
	loader.dso.init_from_phdrs(
		main_dso,
		loader.mem.at.many<loader.elf.Phdr>(info.phdr),
		info.phnum,
		main_name
	);

	load_dependencies(&dso_list);
	let tls_size = loader.tls.layout_static(&dso_list);
	publish_r_debug(&dso_list, ld_base);

	// Relocate dependencies first, then main executable.
	let items = dso_list.items;
	if items != null {
		let mut i = dso_list.len;
		for i > 0 {
			i -= 1;
			loader.reloc.relocate_dso(&dso_list, &items[i]);
		}
	}

	loader.tls.init_main_thread(&dso_list, tls_size);

	let sp = loader.mem.at.many<usize>(stack_ptr);
	let argc = sp[0];
	let argv = (sp + (1 cast usize)) cast usize;
	let envp = (sp + (argc + (2 cast usize))) cast usize;
	run_initializers(&dso_list, argc, argv, envp);

	info.entry
}

/// Loader entry point invoked by `_start` with the raw initial kernel stack pointer.
$link.used
$link.name
pub export fn rt_load(stack_ptr usize) usize {
	let info = parse_boot_info(stack_ptr);
	let mut ld_base = info.base;
	if ld_base != 0 {
		ld_base = find_self_base_and_dyn(info.base);
	}
	loader_continue(&info, stack_ptr, ld_base)
}
