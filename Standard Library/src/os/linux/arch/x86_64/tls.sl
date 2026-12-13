mod std.os.sys.tls;
import "./syscall.sl";
import "std/err.sl";
import "std/mem.sl";
import "std/mem/allocator.sl";
import "std/mem/page.sl";
import "std/os/errno.sl";
import "std/os/mem.sl";
import "std/tls/elf.sl";

const let ARCH_SET_FS usize = 0x1002;

const let ARCH_GET_FS usize = 0x1003;

const let TCB_HEADER_SIZE usize = 32;

fn checked_add(a usize, b usize) std.err.Option<usize> {
	if a > std.mem.MAX_USIZE - b {
		return .None;
	}
	.Some(a + b)
}

/// Returns the current thread pointer (`%fs` base).
pub export fn get() usize {
	let mut tp usize = 0;
	let raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.ARCH_PRCTL,
		ARCH_GET_FS,
		(&tp) cast usize
	);
	if std.os.errno.is_err(raw) {
		return 0;
	}
	tp
}

/// Sets the current thread pointer (`%fs` base).
pub export fn set(tp usize) bool {
	let raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.ARCH_PRCTL,
		ARCH_SET_FS,
		tp
	);
	!std.os.errno.is_err(raw)
}

/// Allocates and initializes a Variant II static TLS block + TCB for x86_64.
pub export fn alloc_block(img *std.tls.elf.Image) std.err.Result<usize, std.err.Code> {
	let mut tls_align = img.align;
	if tls_align == 0 || !std.mem.is_valid_align(tls_align) {
		tls_align = 1;
	}
	let tp_align usize = if tls_align < 16 { 16 } else { tls_align };
	let tls_offset usize = if img.found && img.memsz > 0 {
		let sum = match checked_add(img.memsz, img.vaddr_mod) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		};
		match std.mem.align.up(sum, tls_align) {
			.Some(v) => v,
			.None => return .Err(.CannotAllocateMemory)
		}
	} else {
		0
	};
	let r1 = match checked_add(tls_offset, TCB_HEADER_SIZE) {
		.Some(v) => v,
		.None => return .Err(.CannotAllocateMemory)
	};
	let total_raw = match checked_add(r1, tp_align) {
		.Some(v) => v,
		.None => return .Err(.CannotAllocateMemory)
	};
	let alloc_size = match std.mem.align.up(total_raw, std.mem.page.size()) {
		.Some(v) => v,
		.None => return .Err(.CannotAllocateMemory)
	};
	let raw ?*mut u8 = std.os.mem.alloc(alloc_size);
	if raw == null {
		return .Err(.CannotAllocateMemory);
	}
	let base usize = raw cast _;
	let base_plus = match checked_add(base, tls_offset) {
		.Some(v) => v,
		.None => {
			std.os.mem.free(raw, alloc_size);
			return .Err(.CannotAllocateMemory);
		}
	};
	let tp = match std.mem.align.up(base_plus, tp_align) {
		.Some(v) => v,
		.None => {
			std.os.mem.free(raw, alloc_size);
			return .Err(.CannotAllocateMemory);
		}
	};

	let tcb [*]mut usize = ((raw cast [*]mut u8) + (tp - base)) cast _;
	tcb[0] = tp;
	tcb[1] = 0;
	tcb[2] = base;
	tcb[3] = alloc_size;

	if img.found && img.filesz > 0 && img.template_addr != 0 {
		let tls_start = tp - tls_offset + img.vaddr_mod;
		let dst [*]mut u8 = (raw cast [*]mut u8) + (tls_start - base);
		let src ?[*]u8 = img.template_addr cast _;
		if src != null {
			std.mem.copy(dst, src, img.filesz);
		}
	}
	.Ok(tp)
}

/// Frees a TLS block previously allocated by `alloc_block`.
pub export fn free(tp usize) {
	if tp == 0 {
		return;
	}
	let tcb ?[*]usize = tp cast _;
	if tcb == null {
		return;
	}
	let base = tcb[2];
	let alloc_size = tcb[3];
	let base_ptr ?*u8 = base cast _;
	if base_ptr != null && alloc_size != 0 {
		std.os.mem.free(base_ptr, alloc_size);
	}
}
