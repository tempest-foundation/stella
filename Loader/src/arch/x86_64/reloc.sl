mod loader.arch.reloc;
import "../../dso.sl";
import "../../elf.sl";
import "../../io.sl";
import "../../mem.sl";
import "./tls.sl";

/// No relocation (`R_X86_64_NONE`).
pub const let NONE u32 = 0;

/// Direct 64-bit relocation (`R_X86_64_64`).
pub const let ABS64 u32 = 1;

/// Copy symbol at runtime (`R_X86_64_COPY`).
pub const let COPY u32 = 5;

/// GOT entry relocation (`R_X86_64_GLOB_DAT`).
pub const let GLOB_DAT u32 = 6;

/// PLT entry relocation (`R_X86_64_JUMP_SLOT`).
pub const let JUMP_SLOT u32 = 7;

/// Base-relative relocation (`R_X86_64_RELATIVE`).
pub const let RELATIVE u32 = 8;

/// TLS module ID relocation (`R_X86_64_DTPMOD64`).
pub const let DTPMOD64 u32 = 16;

/// TLS offset within module block (`R_X86_64_DTPOFF64`).
pub const let DTPOFF64 u32 = 17;

/// Static TLS offset from thread pointer (`R_X86_64_TPOFF64`).
pub const let TPOFF64 u32 = 18;

/// Indirect function relocation (`R_X86_64_IRELATIVE`).
pub const let IRELATIVE u32 = 37;

/// Applies a single x86_64 `Elf64_Rela` entry for `dso`.
pub fn apply(list *loader.dso.DsoList, dso *loader.dso.Dso, r *loader.elf.Rela) {
	let kind = loader.elf.info.reloc.kind(r.info);
	if kind == NONE {
		return;
	}
	let slot = loader.mem.mut_ptr.at<usize>(dso.load_bias + r.offset);
	if kind == RELATIVE {
		*slot = (dso.load_bias cast isize + r.addend) cast usize;
		return;
	}
	if kind == IRELATIVE {
		let resolver_addr = (dso.load_bias cast isize + r.addend) cast usize;
		let resolver fn() usize = resolver_addr cast _;
		*slot = resolver();
		return;
	}

	let sym_idx = loader.elf.info.reloc.sym(r.info);
	let syms = dso.symtab;
	let strs = dso.strtab;
	let mut target_dso ?*loader.dso.Dso = dso;
	let mut sym_val usize = 0;
	let mut sym_size usize = 0;

	if sym_idx != 0 && syms != null && strs != null {
		let ref_sym = &syms[sym_idx];
		let sym_name = strs + (ref_sym.name cast usize);
		let mut skip ?*loader.dso.Dso = null;
		if kind == COPY {
			skip = dso;
		}
		let res = loader.dso.resolve_symbol(list, sym_name, skip);
		if !res.found {
			if loader.elf.info.sym.bind(ref_sym.info) == loader.elf.info.sym.stb.WEAK {
				target_dso = null;
				sym_val = 0;
			} else {
				loader.io.fatal.with_cstr("undefined symbol", sym_name);
			}
		} else {
			let def = res.sym;
			if def == null {
				loader.io.fatal.msg("resolved symbol missing entry");
			} else {
				target_dso = res.dso;
				sym_val = def.value;
				sym_size = def.size;
			}
		}
	}

	let td = target_dso;
	let sym_addr = if td != null {
		td.load_bias + sym_val
	} else {
		0
	};

	if kind == ABS64 {
		*slot = (sym_addr cast isize + r.addend) cast usize;
	} else if kind == GLOB_DAT || kind == JUMP_SLOT {
		*slot = sym_addr;
	} else if kind == COPY {
		if sym_size > 0 && sym_addr != 0 {
			loader.mem.copy(
				slot cast [*]mut u8,
				loader.mem.at.many<u8>(sym_addr),
				sym_size
			);
		}
	} else if kind == DTPMOD64 {
		*slot = if td != null { td.tls_modid } else { 0 };
	} else if kind == DTPOFF64 {
		*slot = (sym_val cast isize + r.addend) cast usize;
	} else if kind == TPOFF64 {
		if td != null {
			*slot = loader.arch.tls.tpoff(
				td,
				(sym_val cast isize + r.addend) cast usize
			);
		} else {
			*slot = 0;
		}
	} else {
		loader.io.fatal.msg("unsupported x86_64 relocation type");
	}
}
