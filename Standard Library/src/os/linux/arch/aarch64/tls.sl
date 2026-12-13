mod std.os.sys.tls;
import "std/err.sl";
import "std/mem.sl";
import "std/mem/allocator.sl";
import "std/mem/page.sl";
import "std/os/mem.sl";
import "std/tls/elf.sl";

const let TCB_SIZE usize = 16;

const let META_SIZE usize = 16;

fn checked_add(a usize, b usize) std.err.Option<usize> {
	if a > std.mem.MAX_USIZE - b {
		return .None;
	}
	.Some(a + b)
}

/// Returns the current thread pointer (`tpidr_el0`).
$opt.inline
pub export fn get() usize {
	let mut tp usize = 0;
	asm volatile {
		"mrs x0, tpidr_el0"
		: "=x0" (tp)
		:
		:
	};
	tp
}

/// Sets the current thread pointer (`tpidr_el0`).
$opt.inline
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
///
/// Leaves ABI TCB slots `[tp, tp + 16)` zeroed (`tcb[0]` = DTV) and stores
/// internal allocation metadata in the 16-byte header immediately before `tp`.
pub export fn alloc_block(img *std.tls.elf.Image) std.err.Result<usize, std.err.Code> {
	let mut tls_align = img.align;
	if tls_align == 0 || !std.mem.is_valid_align(tls_align) {
		tls_align = 1;
	}
	let tp_align usize = if tls_align < 16 { 16 } else { tls_align };
	// Per AArch64 ELF TLS ABI: minimal offset >= 16 congruent to vaddr_mod (mod tls_align).
	let tls_offset = TCB_SIZE + ((img.vaddr_mod -% TCB_SIZE) & (tls_align - 1));
	let memsz usize = if img.found { img.memsz } else { 0 };
	let s1 = match checked_add(META_SIZE, tp_align) {
		.Some(v) => v,
		.None => return .Err(.CannotAllocateMemory)
	};
	let s2 = match checked_add(s1, tls_offset) {
		.Some(v) => v,
		.None => return .Err(.CannotAllocateMemory)
	};
	let total_raw = match checked_add(s2, memsz) {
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
	let base_plus = match checked_add(base, META_SIZE) {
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

	let meta [*]mut usize = ((raw cast [*]mut u8) + (tp - base - META_SIZE)) cast _;
	meta[0] = base;
	meta[1] = alloc_size;

	let tcb [*]mut usize = ((raw cast [*]mut u8) + (tp - base)) cast _;
	tcb[0] = 0;
	tcb[1] = 0;

	if img.found && img.filesz > 0 && img.template_addr != 0 {
		let src ?[*]u8 = img.template_addr cast _;
		if src != null {
			let dst = (raw cast [*]mut u8) + ((tp - base) + tls_offset);
			std.mem.copy(dst, src, img.filesz);
		}
	}
	.Ok(tp)
}

/// Frees a TLS block previously allocated by `alloc_block`.
pub export fn free(tp usize) {
	if tp <= META_SIZE {
		return;
	}
	let meta ?[*]usize = (tp - META_SIZE) cast _;
	if meta == null {
		return;
	}
	let base = meta[0];
	let alloc_size = meta[1];
	let base_ptr ?*u8 = base cast _;
	if base_ptr != null && alloc_size != 0 {
		std.os.mem.free(base_ptr, alloc_size);
	}
}
