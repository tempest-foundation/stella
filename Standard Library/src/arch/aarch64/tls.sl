mod std.arch.tls;
import "std/arch/mem.sl";
import "std/err.sl";
import "std/mem.sl";
import "std/mem/allocator.sl";
import "std/mem/page.sl";
import "std/sync/mutex.sl";
import "std/tls/elf.sl";

const let TCB_SIZE usize = 16;

let mut g_image std.tls.elf.Image;
let mut g_image_lock std.sync.Mutex;
let mut g_image_ready u32;

mod ensure {
	pub fn image(argc usize = 0, argv ?**u8 = null) {
		if @atomic.load(&g_image_ready, acquire) != 0 {
			return;
		}
		g_image_lock.lock();
		if @atomic.load(&g_image_ready, relaxed) == 0 {
			g_image = if argv == null {
				std.tls.elf.find_proc()
			} else {
				std.tls.elf.find(argc, argv)
			};
			@atomic.store(&g_image_ready, 1, release);
		}
		g_image_lock.unlock();
	}
}

fn init_thread() std.err.Code {
	if get() != 0 {
		return .Success;
	}
	match alloc() {
		.Ok(tp) => {
			if !set(tp) {
				free(tp);
				return .OperationNotPermitted;
			}
			.Success
		}
		.Err(e) => e
	}
}

fn align_up_val(val usize, align usize) usize {
	std.err.option.unwrap_or(std.mem.align.up(val, align), val)
}

/// Returns the current thread pointer (`tpidr_el0`).
pub export fn get() usize {
	let mut tp usize = 0;
	asm volatile {
		"mrs x0, tpidr_el0"
		: "=x0" (tp)
		:
		: "memory"
	};
	tp
}

/// Sets the current thread pointer (`tpidr_el0`).
pub export fn set(tp usize) bool {
	asm volatile {
		"msr tpidr_el0, x0"
		:
		: "{x0}" (tp)
		: "memory"
	};
	true
}

/// Allocates and initializes a Variant I static TLS block + TCB for AArch64.
pub export fn alloc() std.err.Result<usize, std.err.Code> {
	ensure.image();
	let mut tls_align = g_image.align;
	if tls_align == 0 || !std.mem.is_valid_align(tls_align) {
		tls_align = 1;
	}
	let tp_align usize = if tls_align < 16 { 16 } else { tls_align };
	let tls_offset = align_up_val(TCB_SIZE, tls_align);
	let memsz usize = if g_image.found { g_image.memsz } else { 0 };
	let total_raw = tls_offset + memsz + g_image.vaddr_mod + tp_align;
	let alloc_size = align_up_val(total_raw, std.mem.page.SIZE);
	let raw = std.arch.mem.alloc(alloc_size);
	if raw == null {
		return .Err(.CannotAllocateMemory);
	}
	let base usize = raw cast _;
	let tp = align_up_val(base, tp_align);

	let tcb [*]mut usize = ((raw cast [*]mut u8) + (tp - base)) cast _;
	tcb[0] = base;
	tcb[1] = alloc_size;

	if g_image.found && g_image.filesz > 0 {
		let template ?[*]u8 = g_image.template_addr cast _;
		let tls_start = tp + tls_offset + g_image.vaddr_mod;
		if template != null {
			let dest = (raw cast [*]mut u8) + (tls_start - base);
			std.mem.copy(dest, template, g_image.filesz);
		}
	}
	.Ok(tp)
}

/// Frees a TLS block previously allocated by `std.arch.tls.alloc`.
pub export fn free(tp usize) {
	if tp == 0 {
		return;
	}
	let tcb ?[*]usize = tp cast _;
	if tcb == null {
		return;
	}
	let base = tcb[0];
	let alloc_size = tcb[1];
	let base_ptr ?*u8 = base cast _;
	if base_ptr != null && alloc_size != 0 {
		std.arch.mem.free(base_ptr, alloc_size);
	}
}

/// Initializes TLS for the calling thread if not already set.
pub export fn init(argc usize = 0, argv ?**u8 = null) std.err.Code {
	ensure.image(argc, argv);
	init_thread()
}
