mod stdlib.alloc;
import "../types.sl";
import "std/mem/allocator.sl";
import "std/mem/heap.sl";
import "std/mem/page.sl";
import "std/sync/mutex.sl";

$[fn.abi(c), link.name]
extern fn __errno_location() *mut types.int;

const let ALLOC_HEADER_SIZE usize = std.mem.heap.ALIGN;

const let EINVAL types.int = 22;

const let ENOMEM types.int = 12;

let mut g_page_alloc std.mem.page.Allocator = std.mem.page.Allocator.init();
let mut g_heap std.mem.heap.Allocator<std.mem.page.Allocator>;
let mut g_heap_ready bool = false;
let mut g_alloc_lock std.sync.Mutex = std.sync.Mutex.init();

fn ensure_heap() {
	if !g_heap_ready {
		g_heap = std.mem.heap.Allocator<std.mem.page.Allocator>.init(&g_page_alloc);
		g_heap_ready = true;
	}
}

fn max_usize() usize {
	(0 cast usize) -% 1
}

/// Allocates `size` bytes of uninitialized storage aligned to `HEAP_ALIGN`.
$[fn.abi(c), link.name]
pub export fn malloc(size types.size_t) ?*mut opaque {
	let eff_size = if size == 0 { 1 } else { size };
	if eff_size > max_usize() - ALLOC_HEADER_SIZE {
		let ep = __errno_location();
		*ep = ENOMEM;
		return null;
	}
	g_alloc_lock.lock();
	defer g_alloc_lock.unlock();
	ensure_heap();
	let total = eff_size + ALLOC_HEADER_SIZE;
	match g_heap.alloc(total, std.mem.heap.ALIGN) {
		.Ok(raw) => {
			let bytes = raw cast [*]mut u8;
			let user = bytes + ALLOC_HEADER_SIZE;
			let hdr = (user - @of.size([2]usize)) cast [*]mut usize;
			hdr[0] = total;
			hdr[1] = raw cast usize;
			return user cast _;
		}
		.Err(_) => {
			let ep = __errno_location();
			*ep = ENOMEM;
		}
	}
	null
}

/// Allocates zero-initialized storage for `nmemb` elements of `size` bytes each.
$[fn.abi(c), link.name]
export fn calloc(nmemb types.size_t, size types.size_t) ?*mut opaque {
	if nmemb != 0 && size > max_usize() / nmemb {
		let ep = __errno_location();
		*ep = ENOMEM;
		return null;
	}
	let total = nmemb * size;
	let ptr = malloc(total);
	if ptr != null && total > 0 {
		std.mem.set(ptr cast _, 0, total);
	}
	ptr
}

/// Deallocates a block previously returned by `malloc`, `calloc`, or `realloc`.
$[fn.abi(c), link.name]
pub export fn free(ptr ?*mut opaque) {
	if ptr == null {
		return;
	}
	g_alloc_lock.lock();
	defer g_alloc_lock.unlock();
	if !g_heap_ready {
		return;
	}
	let bytes = ptr cast [*]mut u8;
	let hdr = (bytes - @of.size([2]usize)) cast [*]usize;
	let total = hdr[0];
	let raw_opt = hdr[1] cast ?*mut u8;
	if raw_opt == null {
		return;
	}
	let raw = raw_opt cast *mut u8;
	g_heap.free(raw, total, std.mem.heap.ALIGN);
}

/// Resizes a previously allocated block to `size` bytes.
$[fn.abi(c), link.name]
pub export fn realloc(ptr ?*mut opaque, size types.size_t) ?*mut opaque {
	if ptr == null {
		return malloc(size);
	}
	if size == 0 {
		free(ptr);
		return null;
	}
	let bytes = ptr cast [*]mut u8;
	let hdr = (bytes - @of.size([2]usize)) cast [*]usize;
	let total = hdr[0];
	let raw_addr = hdr[1];
	let user_off = (bytes cast usize) - raw_addr;
	let old_size = total - user_off;
	if size <= old_size {
		return ptr;
	}
	let next = malloc(size);
	if next == null {
		return null;
	}
	std.mem.copy(next cast _, ptr cast _, old_size);
	free(ptr);
	next
}

/// Allocates `size` bytes aligned to `alignment` (a power of two >= `sizeof(void *)`).
$[fn.abi(c), link.name]
export fn posix_memalign(
	memptr *mut ?*mut opaque,
	alignment types.size_t,
	size types.size_t
) types.int {
	if alignment < @of.size(usize) || (alignment & (alignment - 1)) != 0 {
		return EINVAL;
	}
	let eff_size = if size == 0 { 1 } else { size };
	let eff_align = if alignment < std.mem.heap.ALIGN { std.mem.heap.ALIGN } else { alignment };
	let pad = @of.size([2]usize) + eff_align - 1;
	if eff_size > max_usize() - pad {
		return ENOMEM;
	}
	g_alloc_lock.lock();
	defer g_alloc_lock.unlock();
	ensure_heap();
	let total = eff_size + pad;
	match g_heap.alloc(total, std.mem.heap.ALIGN) {
		.Ok(raw) => {
			let raw_addr = raw cast usize;
			let base = raw_addr + @of.size([2]usize);
			let mask = eff_align - 1;
			let aligned = (base + mask) & (~mask);
			let bytes = raw cast [*]mut u8;
			let user = bytes + (aligned - raw_addr);
			let hdr = (user - @of.size([2]usize)) cast [*]mut usize;
			hdr[0] = total;
			hdr[1] = raw_addr;
			*memptr = user cast _;
			return 0;
		}
		.Err(_) => {}
	}
	ENOMEM
}

/// Returns the byte alignment of pointer `p`, or `0` if `p` is `null`.
$[fn.abi(c), link.name]
export fn memalignment(p ?*opaque) types.size_t {
	if p == null {
		return 0;
	}
	let addr = p cast usize;
	addr & ((0 cast usize) -% addr)
}
