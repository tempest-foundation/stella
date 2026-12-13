mod loader.arch.tls;
import "../../dso.sl";
import "../../mem.sl";
import "./syscall.sl";

/// Size of the x86_64 Variant II Thread Control Block.
pub const let TCB_SIZE usize = 32;

/// Computed pointers for the main thread's TLS allocation.
pub struct TlsPointers {
	/// Thread pointer (`%fs` base) pointing to the TCB.
	pub tp usize,
	/// Dynamic Thread Vector address.
	pub dtv_addr usize
}

/// Returns the initial static TLS size cursor (0 on Variant II).
pub fn initial_cursor() usize {
	0
}

/// Assigns a Variant II negative-offset slot for `dso` and returns the updated cursor.
pub fn assign_offset(dso *mut loader.dso.Dso, cursor usize) usize {
	let align = loader.mem.align.or_one(dso.tls_align);
	let vaddr_mod = dso.tls_vaddr & (align - 1);
	let next = loader.mem.align.up(cursor + dso.tls_memsz + vaddr_mod, align) - vaddr_mod;
	dso.tls_offset = next;
	next
}

/// Computes `tp` (aligned to `tp_align`) and `dtv_addr` within `base` for `total_tls_size`.
pub fn compute_pointers(base usize, total_tls_size usize, tp_align usize) TlsPointers {
	let tp = loader.mem.align.up(base + total_tls_size, tp_align);
	let dtv_addr = tp + TCB_SIZE;
	.{
		tp = tp,
		dtv_addr = dtv_addr
	}
}

/// Returns the address of a module's static TLS block given `tp` and `offset`.
pub fn module_block_addr(tp usize, offset usize) usize {
	tp - offset
}

/// Computes the `TPOFF64` value relative to `%fs` base.
pub fn tpoff(dso *loader.dso.Dso, sym_val usize) usize {
	(sym_val cast isize - dso.tls_offset cast isize) cast usize
}

/// Initializes the x86_64 TCB header (`tcb[0] = tp`, `tcb[1] = dtv`).
pub fn write_tcb(tp usize, dtv_addr usize) {
	let tcb = loader.mem.mut_ptr.many_at<usize>(tp);
	tcb[0] = tp;
	tcb[1] = dtv_addr;
}

/// Sets the x86_64 `%fs` base register to `tp`.
pub fn set_tp(tp usize) {
	let _ = loader.arch.syscall.arch_set_fs(tp);
}
