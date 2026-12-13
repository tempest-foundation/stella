mod loader.arch.tls;
import "../../dso.sl";
import "../../mem.sl";

/// Size of the RISC-V 64 Variant I Thread Control Block.
pub const let TCB_SIZE usize = 16;

/// Computed pointers for the main thread's TLS allocation.
pub struct TlsPointers {
	/// Thread pointer (`tp`) pointing immediately after the TCB (start of static TLS).
	pub tp usize,
	/// Dynamic Thread Vector address.
	pub dtv_addr usize
}

/// Returns the initial static TLS offset cursor (`0` on RISC-V psABI; TCB sits below `tp`).
pub fn initial_cursor() usize {
	0
}

/// Assigns a Variant I positive-offset slot for `dso` and returns the updated cursor.
pub fn assign_offset(dso *mut loader.dso.Dso, cursor usize) usize {
	let align = loader.mem.align.or_one(dso.tls_align);
	let vaddr_mod = dso.tls_vaddr & (align - 1);
	let offset = cursor + ((vaddr_mod -% cursor) & (align - 1));
	dso.tls_offset = offset;
	offset + dso.tls_memsz
}

/// Computes `tp` (aligned to `tp_align`, after TCB) and `dtv_addr` within `base`.
pub fn compute_pointers(base usize, total_tls_size usize, tp_align usize) TlsPointers {
	let tp = loader.mem.align.up(base + TCB_SIZE, tp_align);
	let dtv_addr = loader.mem.align.up(tp + total_tls_size, 16);
	.{
		tp = tp,
		dtv_addr = dtv_addr
	}
}

/// Returns the address of a module's static TLS block given `tp` and `offset`.
pub fn module_block_addr(tp usize, offset usize) usize {
	tp + offset
}

/// Computes the `TLS_TPREL64` value relative to `tp`.
pub fn tpoff(dso *loader.dso.Dso, sym_val usize) usize {
	dso.tls_offset + sym_val
}

/// Initializes the RISC-V 64 TCB header immediately below `tp` (`tcb[0] = dtv`, `tcb[1] = 0`).
pub fn write_tcb(tp usize, dtv_addr usize) {
	let tcb = loader.mem.mut_ptr.many_at<usize>(tp - TCB_SIZE);
	tcb[0] = dtv_addr;
	tcb[1] = 0;
}

/// Sets the RISC-V 64 `tp` register to `tp`.
pub fn set_tp(tp usize) {
	asm volatile {
		"mv tp, a0"
		:
		: "{a0}" (tp)
		: "memory"
	};
}
