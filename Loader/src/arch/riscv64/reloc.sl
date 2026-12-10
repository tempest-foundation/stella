mod loader.arch.reloc;
import "../../dso.sl";
import "../../elf.sl";
import "../../io.sl";
import "../../mem.sl";
import "./tls.sl";

/// No relocation (`R_RISCV_NONE`).
pub const let NONE u32 = 0;

/// Direct 64-bit relocation (`R_RISCV_64`).
pub const let ABS64 u32 = 2;

/// Base-relative relocation (`R_RISCV_RELATIVE`).
pub const let RELATIVE u32 = 3;

/// Copy symbol at runtime (`R_RISCV_COPY`).
pub const let COPY u32 = 4;

/// PLT entry relocation (`R_RISCV_JUMP_SLOT`).
pub const let JUMP_SLOT u32 = 5;

/// RISC-V 64 TLS relocation codes.
pub mod tls_reloc {
	/// TLS module ID relocation (`R_RISCV_TLS_DTPMOD64`).
	pub const let DTPMOD64 u32 = 7;
	/// TLS offset within module block (`R_RISCV_TLS_DTPREL64`).
	pub const let DTPREL64 u32 = 9;
	/// Static TLS offset from thread pointer (`R_RISCV_TLS_TPREL64`).
	pub const let TPREL64 u32 = 11;
}

/// Applies a single RISC-V 64 `Elf64_Rela` entry for `dso`.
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

	if kind == ABS64 || kind == JUMP_SLOT {
		*slot = (sym_addr cast isize + r.addend) cast usize;
	} else if kind == COPY {
		if sym_size > 0 && sym_addr != 0 {
			loader.mem.copy(
				slot cast [*]mut u8,
				loader.mem.at.many<u8>(sym_addr),
				sym_size
			);
		}
	} else if kind == tls_reloc.DTPMOD64 {
		*slot = if td != null { td.tls_modid } else { 0 };
	} else if kind == tls_reloc.DTPREL64 {
		*slot = (sym_val cast isize + r.addend) cast usize;
	} else if kind == tls_reloc.TPREL64 {
		if td != null {
			*slot = loader.arch.tls.tpoff(
				td,
				(sym_val cast isize + r.addend) cast usize
			);
		} else {
			*slot = 0;
		}
	} else {
		loader.io.fatal.msg("unsupported riscv64 relocation type");
	}
}
