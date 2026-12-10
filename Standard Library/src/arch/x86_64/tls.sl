mod std.arch.tls;
import "std/arch/mem.sl";
import "std/err.sl";
import "std/mem.sl";
import "std/mem/allocator.sl";
import "std/mem/page.sl";
import "std/sync/mutex.sl";
import "std/tls/elf.sl";

mod syscall_number {
	pub export const let ARCH_PRCTL u64 = 158;
}

mod arch_prctl {
	pub mod fs {
		pub export const let SET usize = 0x1002;
		pub export const let GET usize = 0x1003;
	}
}

const let TCB_HEADER_SIZE usize = 32;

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

/// Returns the current thread pointer (`%fs` base).
pub export fn get() usize {
	let mut tp usize = 0;
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (std.arch.tls.syscall_number.ARCH_PRCTL),
		"{rdi}" (std.arch.tls.arch_prctl.fs.GET), "{rsi}" (&tp)
		: "rcx", "r11", "memory"
	};
	if res < 0 {
		return 0;
	}
	tp
}

/// Sets the current thread pointer (`%fs` base).
pub export fn set(tp usize) bool {
	let mut res isize = 0;
	asm volatile {
		"syscall"
		: "=rax" (res)
		: "{rax}" (std.arch.tls.syscall_number.ARCH_PRCTL),
		"{rdi}" (std.arch.tls.arch_prctl.fs.SET), "{rsi}" (tp)
		: "rcx", "r11", "memory"
	};
	res == 0
}

/// Allocates and initializes a Variant II static TLS block + TCB for a thread.
pub export fn alloc() std.err.Result<usize, std.err.Code> {
	ensure.image();
	let mut tls_align = g_image.align;
	if tls_align == 0 || !std.mem.is_valid_align(tls_align) {
		tls_align = 1;
	}
	let tp_align usize = if tls_align < 16 { 16 } else { tls_align };
	let tls_offset usize = if g_image.found && g_image.memsz > 0 {
		align_up_val(g_image.memsz + g_image.vaddr_mod, tls_align)
	} else {
		0
	};
	let total_raw = tls_offset + TCB_HEADER_SIZE + tp_align;
	let alloc_size = align_up_val(total_raw, std.mem.page.SIZE);
	let raw ?*mut u8 = std.arch.mem.alloc(alloc_size);
	if raw == null {
		return .Err(.CannotAllocateMemory);
	}
	let base usize = raw cast _;
	let tp = align_up_val(base + tls_offset, tp_align);

	let tcb [*]mut usize = ((raw cast [*]mut u8) + (tp - base)) cast _;
	tcb[0] = tp;
	tcb[1] = 0;
	tcb[2] = base;
	tcb[3] = alloc_size;

	if g_image.found && g_image.filesz > 0 && g_image.template_addr != 0 {
		let tls_start = tp - tls_offset + g_image.vaddr_mod;
		let dst [*]mut u8 = (raw cast [*]mut u8) + (tls_start - base);
		let tpl ?[*]u8 = g_image.template_addr cast ?[*]u8;
		if tpl != null {
			std.mem.copy(
				dst,
				tpl,
				g_image.filesz
			);
		}
	}
	.Ok(tp)
}

/// Frees a TLS block previously allocated by `std.arch.tls.alloc`.
pub export fn free(tp usize) {
	if tp == 0 {
		return;
	}
	let tcb ?[*]usize = tp cast ?[*]usize;
	if tcb == null {
		return;
	}
	let base = tcb[2];
	let alloc_size = tcb[3];
	if base != 0 && alloc_size != 0 {
		let base_ptr ?*u8 = base cast ?*u8;
		if base_ptr != null {
			std.arch.mem.free(base_ptr, alloc_size);
		}
	}
}

/// Initializes TLS for the calling thread if not already set.
pub export fn init(argc usize = 0, argv ?**u8 = null) std.err.Code {
	ensure.image(argc, argv);
	init_thread()
}
