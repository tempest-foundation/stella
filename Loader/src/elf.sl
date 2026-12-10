mod loader.elf;

/// ELF64 file header (`Elf64_Ehdr`).
$mem.repr(c)
pub struct Ehdr {
	/// ELF identification bytes.
	pub ident [16]u8,
	/// Object file type (`e_type`).
	pub type_ u16,
	/// Target instruction set architecture (`e_machine`).
	pub machine u16,
	/// ELF format version (`e_version`).
	pub version u32,
	/// Virtual entry point address (`e_entry`).
	pub entry usize,
	/// Program header table file offset (`e_phoff`).
	pub phoff usize,
	/// Section header table file offset (`e_shoff`).
	pub shoff usize,
	/// Processor-specific flags (`e_flags`).
	pub flags u32,
	/// Size of this header in bytes (`e_ehsize`).
	pub ehsize u16,
	/// Size of one program header entry (`e_phentsize`).
	pub phentsize u16,
	/// Number of program header entries (`e_phnum`).
	pub phnum u16,
	/// Size of one section header entry (`e_shentsize`).
	pub shentsize u16,
	/// Number of section header entries (`e_shnum`).
	pub shnum u16,
	/// Section header string table index (`e_shstrndx`).
	pub shstrndx u16
}

/// ELF64 program header (`Elf64_Phdr`).
$mem.repr(c)
pub struct Phdr {
	/// Segment type (`p_type`).
	pub type_ u32,
	/// Segment permission flags (`p_flags`).
	pub flags u32,
	/// Segment file offset (`p_offset`).
	pub offset usize,
	/// Segment virtual address (`p_vaddr`).
	pub vaddr usize,
	/// Segment physical address (`p_paddr`).
	pub paddr usize,
	/// Size of segment in file (`p_filesz`).
	pub filesz usize,
	/// Size of segment in memory (`p_memsz`).
	pub memsz usize,
	/// Required alignment (`p_align`).
	pub align usize
}

/// ELF64 dynamic section entry (`Elf64_Dyn`).
$mem.repr(c)
pub struct Dyn {
	/// Dynamic entry tag (`d_tag`).
	pub tag i64,
	/// Integer or address value (`d_val` / `d_ptr`).
	pub val usize
}

/// ELF64 symbol table entry (`Elf64_Sym`).
$mem.repr(c)
pub struct Sym {
	/// Offset into string table (`st_name`).
	pub name u32,
	/// Symbol binding and type (`st_info`).
	pub info u8,
	/// Symbol visibility (`st_other`).
	pub other u8,
	/// Section header index (`st_shndx`).
	pub shndx u16,
	/// Symbol value or address (`st_value`).
	pub value usize,
	/// Symbol size in bytes (`st_size`).
	pub size usize
}

/// ELF64 relocation entry with explicit addend (`Elf64_Rela`).
$mem.repr(c)
pub struct Rela {
	/// Relocation target offset (`r_offset`).
	pub offset usize,
	/// Symbol index and relocation type (`r_info`).
	pub info usize,
	/// Constant addend (`r_addend`).
	pub addend isize
}

/// Debugger rendezvous link-map node (`struct link_map`).
$mem.repr(c)
pub struct LinkMap {
	/// Base load bias of the mapped object (`l_addr`).
	pub addr usize,
	/// Path or name of the mapped object (`l_name`).
	pub name ?[*]u8,
	/// Pointer to the object's `PT_DYNAMIC` table (`l_ld`).
	pub ld ?*Dyn,
	/// Next node in the doubly linked list (`l_next`).
	pub next ?*mut Self,
	/// Previous node in the doubly linked list (`l_prev`).
	pub prev ?*mut Self
}

/// Debugger rendezvous structure (`struct r_debug`).
$mem.repr(c)
pub struct RDebug {
	/// Rendezvous protocol version (`r_version`).
	pub version i32,
	/// Head of the `LinkMap` list (`r_map`).
	pub map ?*mut LinkMap,
	/// Address of the debugger notification function (`r_brk`).
	pub brk usize,
	/// Current rendezvous state (`r_state`).
	pub state i32,
	/// Base address of the dynamic linker (`r_ldbase`).
	pub ldbase usize
}

/// ELF identification header constants.
pub mod ident {
	/// First magic byte (`0x7f`).
	pub const let MAG0 u8 = 0x7f;
	/// Second magic byte (`'E'`).
	pub const let MAG1 u8 = 'E' cast u8;
	/// Third magic byte (`'L'`).
	pub const let MAG2 u8 = 'L' cast u8;
	/// Fourth magic byte (`'F'`).
	pub const let MAG3 u8 = 'F' cast u8;
	/// 64-bit ELF class (`ELFCLASS64`).
	pub const let CLASS64 u8 = 2;
	/// Little-endian data encoding (`ELFDATA2LSB`).
	pub const let DATA2LSB u8 = 1;
}

/// ELF object type constants (`e_type`).
pub mod et {
	/// Executable file (`ET_EXEC`).
	pub const let EXEC u16 = 2;
	/// Shared object or position-independent executable (`ET_DYN`).
	pub const let DYN u16 = 3;
}

/// ELF program header type constants (`p_type`).
pub mod pt {
	/// Unused entry (`PT_NULL`).
	pub const let NULL u32 = 0;
	/// Loadable segment (`PT_LOAD`).
	pub const let LOAD u32 = 1;
	/// Dynamic linking tables (`PT_DYNAMIC`).
	pub const let DYNAMIC u32 = 2;
	/// Program interpreter path (`PT_INTERP`).
	pub const let INTERP u32 = 3;
	/// Program header table (`PT_PHDR`).
	pub const let PHDR u32 = 6;
	/// Thread-local storage template (`PT_TLS`).
	pub const let TLS u32 = 7;
	/// GNU program header types.
	pub mod gnu {
		/// Stack execution permissions (`PT_GNU_STACK`).
		pub const let STACK u32 = 0x6474e551;
		/// Read-only after relocation region (`PT_GNU_RELRO`).
		pub const let RELRO u32 = 0x6474e552;
	}
}

/// ELF program header permission flags (`p_flags`).
pub mod pf {
	/// Executable segment (`PF_X`).
	pub const let X u32 = 1;
	/// Writable segment (`PF_W`).
	pub const let W u32 = 2;
	/// Readable segment (`PF_R`).
	pub const let R u32 = 4;
}

/// ELF dynamic entry tag constants (`d_tag`).
pub mod dt {
	/// End of dynamic table (`DT_NULL`).
	pub const let NULL i64 = 0;
	/// Needed shared library name offset (`DT_NEEDED`).
	pub const let NEEDED i64 = 1;
	/// Size of PLT relocation entries (`DT_PLTRELSZ`).
	pub const let PLTRELSZ i64 = 2;
	/// SysV symbol hash table (`DT_HASH`).
	pub const let HASH i64 = 4;
	/// Dynamic string table (`DT_STRTAB`).
	pub const let STRTAB i64 = 5;
	/// Dynamic symbol table (`DT_SYMTAB`).
	pub const let SYMTAB i64 = 6;
	/// Relocation table with addends (`DT_RELA`).
	pub const let RELA i64 = 7;
	/// Size of `DT_RELA` table in bytes (`DT_RELASZ`).
	pub const let RELASZ i64 = 8;
	/// Size of one `DT_RELA` entry (`DT_RELAENT`).
	pub const let RELAENT i64 = 9;
	/// Size of dynamic string table (`DT_STRSZ`).
	pub const let STRSZ i64 = 10;
	/// Size of one symbol entry (`DT_SYMENT`).
	pub const let SYMENT i64 = 11;
	/// Legacy initialization function (`DT_INIT`).
	pub const let INIT i64 = 12;
	/// Legacy finalization function (`DT_FINI`).
	pub const let FINI i64 = 13;
	/// Shared object name offset (`DT_SONAME`).
	pub const let SONAME i64 = 14;
	/// Legacy library search path (`DT_RPATH`).
	pub const let RPATH i64 = 15;
	/// Symbolic resolution flag (`DT_SYMBOLIC`).
	pub const let SYMBOLIC i64 = 16;
	/// Type of PLT relocation entries (`DT_PLTREL`).
	pub const let PLTREL i64 = 20;
	/// Debugger rendezvous pointer (`DT_DEBUG`).
	pub const let DEBUG i64 = 21;
	/// PLT relocation table (`DT_JMPREL`).
	pub const let JMPREL i64 = 23;
	/// Initialization array dynamic tags.
	pub mod init {
		/// Array of initialization function pointers (`DT_INIT_ARRAY`).
		pub const let ARRAY i64 = 25;
		/// Size of `DT_INIT_ARRAY` in bytes (`DT_INIT_ARRAYSZ`).
		pub const let ARRAYSZ i64 = 27;
	}
	/// Finalization array dynamic tags.
	pub mod fini {
		/// Array of finalization function pointers (`DT_FINI_ARRAY`).
		pub const let ARRAY i64 = 26;
		/// Size of `DT_FINI_ARRAY` in bytes (`DT_FINI_ARRAYSZ`).
		pub const let ARRAYSZ i64 = 28;
	}
	/// Library search path (`DT_RUNPATH`).
	pub const let RUNPATH i64 = 29;
	/// Dynamic flags (`DT_FLAGS`).
	pub const let FLAGS i64 = 30;
	/// Pre-initialization array dynamic tags.
	pub mod preinit {
		/// Pre-initialization function array (`DT_PREINIT_ARRAY`).
		pub const let ARRAY i64 = 32;
		/// Size of `DT_PREINIT_ARRAY` in bytes (`DT_PREINIT_ARRAYSZ`).
		pub const let ARRAYSZ i64 = 33;
	}
	/// Size of `DT_RELR` table in bytes (`DT_RELRSZ`).
	pub const let RELRSZ i64 = 35;
	/// Compact relative relocation table (`DT_RELR`).
	pub const let RELR i64 = 36;
	/// Size of one `DT_RELR` entry (`DT_RELRENT`).
	pub const let RELRENT i64 = 37;
	/// GNU symbol hash table (`DT_GNU_HASH`).
	pub const let GNU_HASH i64 = 0x6ffffef5;
	/// Extended dynamic flags (`DT_FLAGS_1`).
	pub const let FLAGS_1 i64 = 0x6ffffffb;
}

/// Symbol and relocation info extraction helpers.
pub mod info {
	/// ELF symbol binding and section constants.
	pub mod sym {
		/// Symbol binding constants (`ELF64_ST_BIND`).
		pub mod stb {
			/// Local symbol (`STB_LOCAL`).
			pub const let LOCAL u8 = 0;
			/// Global symbol (`STB_GLOBAL`).
			pub const let GLOBAL u8 = 1;
			/// Weak symbol (`STB_WEAK`).
			pub const let WEAK u8 = 2;
		}

		/// Special section index constants (`SHN_*`).
		pub mod shn {
			/// Undefined section index (`SHN_UNDEF`).
			pub const let UNDEF u16 = 0;
		}

		/// Extracts the symbol binding from `st_info`.
		pub fn bind(info u8) u8 {
			info >> 4
		}

		/// Extracts the symbol type from `st_info`.
		pub fn kind(info u8) u8 {
			info & 0x0f
		}
	}

	/// ELF relocation info field helpers.
	pub mod reloc {
		/// Extracts the symbol table index from `r_info`.
		pub fn sym(info usize) u32 {
			(info >> 32) cast u32
		}

		/// Extracts the relocation type code from `r_info`.
		pub fn kind(info usize) u32 {
			(info & 0xffffffff) cast u32
		}
	}
}

/// Linux auxiliary vector keys.
pub mod auxv {
	/// End of auxiliary vector (`AT_NULL`).
	pub const let NULL usize = 0;
	/// Program headers address (`AT_PHDR`).
	pub const let PHDR usize = 3;
	/// Size of one program header (`AT_PHENT`).
	pub const let PHENT usize = 4;
	/// Number of program headers (`AT_PHNUM`).
	pub const let PHNUM usize = 5;
	/// System page size (`AT_PAGESZ`).
	pub const let PAGESZ usize = 6;
	/// Interpreter base address (`AT_BASE`).
	pub const let BASE usize = 7;
	/// Auxiliary flags (`AT_FLAGS`).
	pub const let FLAGS usize = 8;
	/// Executable entry point (`AT_ENTRY`).
	pub const let ENTRY usize = 9;
	/// Hardware capability bitmask (`AT_HWCAP`).
	pub const let HWCAP usize = 16;
	/// Random bytes pointer (`AT_RANDOM`).
	pub const let RANDOM usize = 25;
	/// Extended hardware capability bitmask (`AT_HWCAP2`).
	pub const let HWCAP2 usize = 26;
	/// Executed filename string (`AT_EXECFN`).
	pub const let EXECFN usize = 31;
}

/// Debugger rendezvous state constants (`r_state`).
pub mod rdebug {
	/// Link map is consistent (`RT_CONSISTENT`).
	pub const let CONSISTENT i32 = 0;
	/// Adding shared objects (`RT_ADD`).
	pub const let ADD i32 = 1;
	/// Removing shared objects (`RT_DELETE`).
	pub const let DELETE i32 = 2;
}

/// ELF symbol hash helpers.
pub mod hash {
	/// Computes the standard SysV ELF hash of a NUL-terminated symbol name.
	pub fn sysv(name [*]u8) u32 {
		let mut h u32 = 0;
		for let mut i usize = 0; name[i] != 0; i += 1 {
			h = (h << 4) + (name[i] cast u32);
			let g = h & 0xf0000000;
			if g != 0 {
				h ^= g >> 24;
			}
			h &= ~g;
		}
		h
	}

	/// Computes the GNU ELF hash of a NUL-terminated symbol name.
	pub fn gnu(name [*]u8) u32 {
		let mut h u32 = 5381;
		for let mut i usize = 0; name[i] != 0; i += 1 {
			h = (h << 5) + h + (name[i] cast u32);
		}
		h
	}
}
