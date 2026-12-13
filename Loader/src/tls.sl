mod loader.tls;
import "./dso.sl";
import "./mem.sl";
import "loader/arch/tls.sl";

/// Assigns static TLS module IDs and offsets across all loaded DSOs.
pub fn layout_static(list *mut loader.dso.DsoList) usize {
	let items = list.items;
	if items == null {
		return loader.arch.tls.initial_cursor();
	}
	let mut next_modid usize = 1;
	let mut cursor = loader.arch.tls.initial_cursor();

	for let mut i usize = 0; i < list.len; i += 1 {
		let d = &items[i];
		if !d.has_tls || d.tls_memsz == 0 {
			continue;
		}
		d.tls_modid = next_modid;
		next_modid += 1;
		cursor = loader.arch.tls.assign_offset(d, cursor);
	}
	cursor
}

/// Allocates and initializes the main thread's static TLS block, DTV, and thread pointer.
pub fn init_main_thread(list *loader.dso.DsoList, total_tls_size usize) {
	let items = list.items;
	if items == null {
		return;
	}
	let mut mod_count usize = 0;
	let mut max_align usize = 16;
	for let mut i usize = 0; i < list.len; i += 1 {
		if items[i].has_tls && items[i].tls_memsz > 0 {
			mod_count += 1;
			let align = loader.mem.align.or_one(items[i].tls_align);
			if align > max_align {
				max_align = align;
			}
		}
	}
	let dtv_entries = mod_count + 1;
	let dtv_bytes = dtv_entries * @of.size(usize);
	let tcb_bytes = loader.arch.tls.TCB_SIZE;
	let total_alloc = total_tls_size + tcb_bytes + dtv_bytes + max_align + 16;
	let raw = loader.dso.alloc_pages(total_alloc, list.page_size);
	let base = raw cast usize;

	let layout = loader.arch.tls.compute_pointers(base, total_tls_size, max_align);
	let dtv = loader.mem.mut_ptr.many_at<usize>(layout.dtv_addr);
	dtv[0] = mod_count;

	for let mut i usize = 0; i < list.len; i += 1 {
		let d = &items[i];
		if !d.has_tls || d.tls_memsz == 0 {
			continue;
		}
		let block_addr = loader.arch.tls.module_block_addr(layout.tp, d.tls_offset);
		if d.tls_filesz > 0 {
			let src = loader.mem.at.many<u8>(d.load_bias + d.tls_vaddr);
			loader.mem.copy(loader.mem.mut_ptr.many_at<u8>(block_addr), src, d.tls_filesz);
		}
		if d.tls_memsz > d.tls_filesz {
			let bss = loader.mem.mut_ptr.many_at<u8>(block_addr + d.tls_filesz);
			loader.mem.set(bss, 0, d.tls_memsz - d.tls_filesz);
		}
		dtv[d.tls_modid] = block_addr;
	}

	loader.arch.tls.write_tcb(layout.tp, layout.dtv_addr);
	loader.arch.tls.set_tp(layout.tp);
}
