mod loader.reloc;
import "./dso.sl";
import "./elf.sl";
import "./mem.sl";
import "loader/arch/reloc.sl";

/// Relocation application helpers.
pub mod apply {
	/// Applies `DT_RELR` relative relocations using `load_bias`.
	pub fn relr(load_bias usize, relr [*]usize, relrsz usize) {
		let count = relrsz / @of.size(usize);
		let mut where_addr usize = 0;
		for let mut i usize = 0; i < count; i += 1 {
			let entry = relr[i];
			if (entry & 1) == 0 {
				where_addr = load_bias + entry;
				let slot = loader.mem.mut_ptr.at<usize>(where_addr);
				*slot = *slot + load_bias;
				where_addr += @of.size(usize);
			} else {
				let mut bitmap = entry >> 1;
				let mut slot_addr = where_addr;
				for bitmap != 0 {
					if (bitmap & 1) != 0 {
						let slot = loader.mem.mut_ptr.at<usize>(slot_addr);
						*slot = *slot + load_bias;
					}
					bitmap >>= 1;
					slot_addr += @of.size(usize);
				}
				where_addr += 63 * @of.size(usize);
			}
		}
	}

	/// Helper `rela_table`.
	pub fn rela_table(
		list *loader.dso.DsoList,
		dso *loader.dso.Dso,
		rela [*]loader.elf.Rela,
		bytes usize
	) {
		let count = bytes / @of.size(loader.elf.Rela);
		for let mut i usize = 0; i < count; i += 1 {
			loader.arch.reloc.apply(list, dso, &rela[i]);
		}
	}
}

/// Applies self-relocations (`DT_RELR` and `R_*_RELATIVE` in `DT_RELA`) for the loader itself.
pub fn self_relocate(load_bias usize, dyn_addr usize) {
	let dyn_arr = loader.mem.at.many<loader.elf.Dyn>(dyn_addr);
	let mut rela_val usize = 0;
	let mut relasz usize = 0;
	let mut relr_val usize = 0;
	let mut relrsz usize = 0;

	for let mut i usize = 0; dyn_arr[i].tag != loader.elf.dt.NULL; i += 1 {
		let tag = dyn_arr[i].tag;
		let val = dyn_arr[i].val;
		if tag == loader.elf.dt.RELA {
			rela_val = val;
		} else if tag == loader.elf.dt.RELASZ {
			relasz = val;
		} else if tag == loader.elf.dt.RELR {
			relr_val = val;
		} else if tag == loader.elf.dt.RELRSZ {
			relrsz = val;
		}
	}

	if relr_val != 0 && relrsz != 0 {
		apply.relr(load_bias, loader.mem.at.many<usize>(load_bias + relr_val), relrsz);
	}
	if rela_val != 0 && relasz != 0 {
		let rela = loader.mem.at.many<loader.elf.Rela>(load_bias + rela_val);
		let count = relasz / @of.size(loader.elf.Rela);
		for let mut i usize = 0; i < count; i += 1 {
			let r = &rela[i];
			if loader.elf.info.reloc.kind(r.info) == loader.arch.reloc.RELATIVE {
				let slot = loader.mem.mut_ptr.at<usize>(load_bias + r.offset);
				*slot = (load_bias cast isize + r.addend) cast usize;
			}
		}
	}
}

/// Applies all eager relocations (`RELR`, `RELA`, `JMPREL`) and `PT_GNU_RELRO` for `dso`.
pub fn relocate_dso(list *loader.dso.DsoList, dso *mut loader.dso.Dso) {
	if dso.relocated {
		return;
	}
	let relr = dso.relr;
	if relr != null && dso.relrsz != 0 {
		apply.relr(dso.load_bias, relr, dso.relrsz);
	}
	let rela = dso.rela;
	if rela != null && dso.relasz != 0 {
		apply.rela_table(list, dso, rela, dso.relasz);
	}
	let jmprel = dso.jmprel;
	if jmprel != null && dso.pltrelsz != 0 {
		apply.rela_table(list, dso, jmprel, dso.pltrelsz);
	}
	loader.dso.protect_relro(dso, list.page_size);
	dso.relocated = true;
}
