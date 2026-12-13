mod tests.mem;
import "harness.sl";
import "std/mem.sl";

struct EmptyZst {}

/// Runs unit tests for `std.mem` byte ops, alignment, and allocator helpers.
pub fn run(s *mut tests.harness.Suite) {
	// Alignment helpers.
	s.check(!std.mem.is_valid_align(0), "mem: align 0 invalid");
	s.check(std.mem.is_valid_align(1) && std.mem.is_valid_align(16), "mem: align 1,16 valid");
	s.check(!std.mem.is_valid_align(3) && !std.mem.is_valid_align(24), "mem: align 3,24 invalid");
	s.check(std.mem.align.up(0, 16).unwrap() == 0, "mem: align.up(0, 16)");
	s.check(std.mem.align.up(1, 16).unwrap() == 16, "mem: align.up(1, 16)");
	s.check(std.mem.align.up(16, 16).unwrap() == 16, "mem: align.up(16, 16)");
	s.check(std.mem.align.up(std.mem.MAX_USIZE, 16).is_none(), "mem: align.up overflow");
	s.check(std.mem.align.up(8, 3).is_none(), "mem: align.up invalid align");
	s.check(std.mem.align.down(31, 16).unwrap() == 16, "mem: align.down(31, 16)");
	s.check(std.mem.align.down(16, 0).is_none(), "mem: align.down invalid align");

	// copy / set / zero / eq / cmp across aligned & misaligned offsets and lengths > 4 words.
	let mut a [128]u8;
	let mut b [128]u8;
	std.mem.set(a[..].ptr, 0xaa, 128);
	let mut set_ok = true;
	for let mut i usize = 0; i < 128; i += 1 {
		if a[i] != 0xaa {
			set_ok = false;
		}
	}
	s.check(set_ok, "mem: set 128 bytes");

	std.mem.zero((&a[3]) cast [*]mut u8, 77);
	let mut zero_ok = a[2] == 0xaa && a[80] == 0xaa;
	for let mut i usize = 3; i < 80; i += 1 {
		if a[i] != 0 {
			zero_ok = false;
		}
	}
	s.check(zero_ok, "mem: zero unaligned middle range");

	for let mut i usize = 0; i < 128; i += 1 {
		a[i] = ((i * 7 + 3) & 0xff) cast u8;
		b[i] = 0;
	}
	// Aligned word-copy path (same offset mod 8).
	std.mem.copy((&b[3]) cast [*]mut u8, (&a[3]) cast [*]u8, 95);
	s.check(
		std.mem.eq((&a[3]) cast [*]u8, (&b[3]) cast [*]u8, 95),
		"mem: copy + eq same-phase unaligned 95 bytes"
	);
	s.check(
		std.mem.cmp((&a[3]) cast [*]u8, (&b[3]) cast [*]u8, 95) == 0,
		"mem: cmp equal 95 bytes"
	);
	// Different-phase unaligned copy + cmp.
	std.mem.copy((&b[1]) cast [*]mut u8, (&a[4]) cast [*]u8, 63);
	s.check(
		std.mem.eq((&a[4]) cast [*]u8, (&b[1]) cast [*]u8, 63),
		"mem: copy + eq diff-phase 63 bytes"
	);
	b[40] = if b[40] == 255 { 254 } else { b[40] + 1 };
	let diff_cmp = std.mem.cmp((&a[4]) cast [*]u8, (&b[1]) cast [*]u8, 63);
	s.check(
		!std.mem.eq((&a[4]) cast [*]u8, (&b[1]) cast [*]u8, 63) && diff_cmp != 0,
		"mem: eq/cmp detect middle difference"
	);
	// Unsigned lexicographical order in cmp (0x01 < 0xff).
	let lo = [
		0x01 cast u8, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x01,
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
	];
	let hi = [
		0x01 cast u8, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0xff,
		0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00
	];
	s.check(std.mem.cmp(lo[..].ptr, hi[..].ptr, 17) == -1, "mem: cmp unsigned word diff <");
	s.check(std.mem.cmp(hi[..].ptr, lo[..].ptr, 17) == 1, "mem: cmp unsigned word diff >");

	// Overlapping move: forward (dst < src) and backward (dst > src), aligned & misaligned.
	for let mut i usize = 0; i < 96; i += 1 {
		a[i] = i cast u8;
	}
	std.mem.move((&a[8]) cast [*]mut u8, (&a[0]) cast [*]u8, 64);
	let mut mv_back_ok = true;
	for let mut i usize = 0; i < 64; i += 1 {
		if a[8 + i] != (i cast u8) {
			mv_back_ok = false;
		}
	}
	s.check(mv_back_ok, "mem: move backward overlapping 8-byte aligned");

	for let mut i usize = 0; i < 96; i += 1 {
		a[i] = i cast u8;
	}
	std.mem.move((&a[3]) cast [*]mut u8, (&a[0]) cast [*]u8, 55);
	let mut mv_back_unaligned = true;
	for let mut i usize = 0; i < 55; i += 1 {
		if a[3 + i] != (i cast u8) {
			mv_back_unaligned = false;
		}
	}
	s.check(mv_back_unaligned, "mem: move backward overlapping unaligned");

	for let mut i usize = 0; i < 96; i += 1 {
		a[i] = i cast u8;
	}
	std.mem.move((&a[0]) cast [*]mut u8, (&a[8]) cast [*]u8, 64);
	let mut mv_fwd_ok = true;
	for let mut i usize = 0; i < 64; i += 1 {
		if a[i] != ((8 + i) cast u8) {
			mv_fwd_ok = false;
		}
	}
	s.check(mv_fwd_ok, "mem: move forward overlapping");

	// swap.
	let mut sx i32 = 11;
	let mut sy i32 = 22;
	std.mem.swap(&sx, &sy);
	s.check(sx == 22 && sy == 11, "mem: swap");

	// empty_slice, dupe empty, ZST slice_with, slice_zeroed, realloc error paths.
	let mut backing [256]u8;
	let mut fixed = std.mem.fixed.Allocator.init(backing[..]);
	let empty_u8 []u8 = "";
	let dup_empty = std.mem.dupe<u8, std.mem.fixed.Allocator>(&fixed, empty_u8).unwrap();
	s.check(dup_empty.len == 0 && fixed.used() == 0, "mem: dupe empty slice allocates 0 bytes");
	std.mem.free_slice_with<u8, std.mem.fixed.Allocator>(&fixed, dup_empty);

	let zst_sl = std.mem.alloc.slice_with<EmptyZst, std.mem.fixed.Allocator>(&fixed, 10).unwrap();
	s.check(zst_sl.len == 10 && fixed.used() == 0, "mem: ZST slice_with allocates 0 bytes");
	std.mem.free_slice_with<EmptyZst, std.mem.fixed.Allocator>(&fixed, zst_sl);

	// Dirty backing buffer to verify slice_zeroed clears bytes.
	std.mem.set(backing[..].ptr, 0x55, 256);
	let z = std.mem.alloc.slice_zeroed<u32, std.mem.fixed.Allocator>(&fixed, 8).unwrap();
	let mut z_ok = z.len == 8;
	for let mut i usize = 0; i < 8; i += 1 {
		if z[i] != 0 {
			z_ok = false;
		}
	}
	s.check(z_ok, "mem: alloc.slice_zeroed zeroes memory");

	// realloc rejects (non-null, old_size == 0) and (null, old_size != 0).
	let p0 = fixed.alloc(16, 8).unwrap();
	let mut zero_sz usize = 0;
	let mut nonzero_sz usize = 16;
	s.check(
		std.mem.realloc(&fixed, p0, zero_sz, 32, 8).unwrap_err() == .InvalidArgument,
		"mem: realloc rejects non-null with old_size == 0"
	);
	s.check(
		std.mem.realloc(&fixed, null, nonzero_sz, 32, 8).unwrap_err() == .InvalidArgument,
		"mem: realloc rejects null with old_size != 0"
	);

	// page.Allocator: dynamic page size, alloc_zeroed, over-alignment, shrink, and mremap growth.
	let page_sz = std.mem.page.size();
	s.check(
		page_sz >= 4096 && std.mem.is_valid_align(page_sz),
		"mem.page: size() returns valid power-of-two page size"
	);
	let mut pa = std.mem.page.Allocator.init();
	s.check(pa.alloc(0, 8).unwrap_err() == .InvalidArgument, "mem.page: alloc rejects size 0");
	s.check(pa.alloc(16, 3).unwrap_err() == .InvalidArgument, "mem.page: alloc rejects bad align");
	s.check(
		pa.alloc(std.mem.MAX_USIZE, 8).unwrap_err() == .CannotAllocateMemory,
		"mem.page: alloc rejects overflow size"
	);

	let zp = pa.alloc_zeroed(page_sz * 2, 16).unwrap();
	let zbytes [*]mut u8 = zp cast _;
	let mut zp_ok = ((zp cast usize) & (page_sz - 1)) == 0;
	for let mut i usize = 0; i < page_sz * 2; i += 511 {
		if zbytes[i] != 0 {
			zp_ok = false;
		}
	}
	s.check(zp_ok, "mem.page: alloc_zeroed returns page-aligned zeroed pages");
	zbytes[0] = 0x42;
	zbytes[page_sz - 17] = 0x7f;
	s.check(pa.resize(zp, page_sz * 2, page_sz, 16), "mem.page: resize shrink succeeds");
	s.check(zbytes[0] == 0x42 && zbytes[page_sz - 17] == 0x7f, "mem.page: shrink preserves data");
	s.check(pa.resize(zp, page_sz, page_sz - 16, 16), "mem.page: same-page resize succeeds");

	// Grow via realloc (uses in-place mremap when possible, fallback otherwise).
	let grown = std.mem.realloc(&pa, zp, page_sz - 16, page_sz * 3, 16).unwrap();
	let gbytes [*]mut u8 = grown cast _;
	s.check(
		gbytes[0] == 0x42 && gbytes[page_sz - 17] == 0x7f,
		"mem.page: realloc grow preserves data"
	);
	gbytes[page_sz * 3 - 1] = 0x99;
	s.check(gbytes[page_sz * 3 - 1] == 0x99, "mem.page: grown pages writable");
	pa.free(grown, page_sz * 3, 16);

	// Shrink then grow back into the just-unmapped trailing page via in-place mremap.
	let gp = pa.alloc(page_sz * 2, 16).unwrap();
	let gp_bytes [*]mut u8 = gp cast _;
	gp_bytes[0] = 0x5a;
	s.check(pa.resize(gp, page_sz * 2, page_sz, 16), "mem.page: shrink before in-place grow");
	let grew_in_place = pa.resize(gp, page_sz, page_sz * 2, 16);
	s.check(grew_in_place && gp_bytes[0] == 0x5a, "mem.page: in-place mremap grow succeeds");
	gp_bytes[page_sz * 2 - 1] = 0xa5;
	s.check(gp_bytes[page_sz * 2 - 1] == 0xa5, "mem.page: in-place grown page writable");
	pa.free(gp, page_sz * 2, 16);

	// Over-aligned allocation (align > page_sz) with tight extra = align - page_sz slack.
	let big_align = page_sz * 4;
	let op = pa.alloc(page_sz + 123, big_align).unwrap();
	s.check(
		((op cast usize) & (big_align - 1)) == 0,
		"mem.page: over-aligned alloc satisfies align > page_sz"
	);
	let obytes [*]mut u8 = op cast _;
	obytes[0] = 0x11;
	obytes[page_sz + 122] = 0x22;
	s.check(obytes[0] == 0x11 && obytes[page_sz + 122] == 0x22, "mem.page: over-aligned writable");
	pa.free(op, page_sz + 123, big_align);

	// heap.Allocator: segregated bins, coalescing, front-split alignment, resize, stress.
	let mut heap = std.mem.heap.Allocator<std.mem.page.Allocator>.init(&pa, 4096);
	defer heap.deinit();

	s.check(heap.alloc(0, 8).unwrap_err() == .InvalidArgument, "mem.heap: alloc rejects size 0");
	s.check(heap.alloc(16, 3).unwrap_err() == .InvalidArgument, "mem.heap: alloc rejects align 3");
	s.check(
		heap.alloc(std.mem.MAX_USIZE, 16).unwrap_err() == .CannotAllocateMemory,
		"mem.heap: alloc rejects overflow"
	);

	// Three-way coalescing (A, B, C) and double-free guard after prev-coalesce.
	let ha = heap.alloc(256, 16).unwrap();
	let hb = heap.alloc(256, 16).unwrap();
	let hc = heap.alloc(256, 16).unwrap();
	std.mem.set(ha cast _, 0x11, 256);
	std.mem.set(hb cast _, 0x22, 256);
	std.mem.set(hc cast _, 0x33, 256);
	heap.free(ha, 256, 16);
	heap.free(hc, 256, 16);
	heap.free(hb, 256, 16);
	// Double-free of prev-coalesced block must be ignored safely.
	heap.free(hb, 256, 16);
	s.check(!heap.resize(hb, 256, 128, 16), "mem.heap: resize rejects freed block");

	// Re-allocate coalesced span at the same start address as ha.
	let hbig = heap.alloc(768, 16).unwrap();
	s.check((hbig cast usize) == (ha cast usize), "mem.heap: 3-way coalesce reuses span");
	s.check(
		!heap.resize(hbig, 100000, 256, 16),
		"mem.heap: resize rejects old_size > payload"
	);

	// Shrink then grow in place with adjacent free space.
	std.mem.set(hbig cast _, 0x5c, 768);
	s.check(heap.resize(hbig, 768, 128, 16), "mem.heap: resize shrink succeeds");
	s.check(heap.resize(hbig, 128, 512, 16), "mem.heap: resize grow in place succeeds");
	let hb_bytes [*]u8 = hbig cast _;
	s.check(hb_bytes[0] == 0x5c && hb_bytes[127] == 0x5c, "mem.heap: resize preserves prefix");

	// Over-aligned allocations inside existing chunk (front-split) and across growth.
	let h_pad = heap.alloc(16, 16).unwrap();
	let h_a64 = heap.alloc(96, 64).unwrap();
	let h_a256 = heap.alloc(128, 256).unwrap();
	let h_a4k = heap.alloc(200, 4096).unwrap();
	s.check(((h_a64 cast usize) & 63) == 0, "mem.heap: align 64 satisfied");
	s.check(((h_a256 cast usize) & 255) == 0, "mem.heap: align 256 satisfied");
	s.check(((h_a4k cast usize) & 4095) == 0, "mem.heap: align 4096 satisfied");
	if (((h_pad cast usize) & 4095) != 0) {
		s.check(
			!heap.resize(h_pad, 16, 32, 4096),
			"mem.heap: resize rejects stricter align than ptr"
		);
	}
	heap.free(h_a4k, 200, 4096);
	heap.free(h_a256, 128, 256);
	heap.free(h_a64, 96, 64);
	heap.free(h_pad, 16, 16);
	heap.free(hbig, 512, 16);

	// Stress test across small exact bins, power-of-two bins, oversized chunks, and realloc.
	let mut ptrs [64]?*mut u8;
	let mut sizes [64]usize;
	for let mut i usize = 0; i < 64; i += 1 {
		let sz = if i < 16 {
			(i + 1) * 16
		} else if i < 48 {
			((i - 15) * 137) + 13
		} else {
			(i - 47) * 1024
		};
		let al usize = if (i & 7) == 0 { 64 } else { 16 };
		let p = heap.alloc(sz, al).unwrap();
		std.mem.set(p cast _, ((i * 31 + 7) & 0xff) cast u8, sz);
		ptrs[i] = p;
		sizes[i] = sz;
	}
	// Free odd slots, reallocate them with larger sizes, verify even slots untouched.
	for let mut i usize = 1; i < 64; i += 2 {
		let p = ptrs[i];
		if p != null {
			let al usize = if (i & 7) == 0 { 64 } else { 16 };
			heap.free(p, sizes[i], al);
			ptrs[i] = null;
		}
	}
	let mut stress_ok = true;
	for let mut i usize = 0; i < 64; i += 2 {
		let p = ptrs[i];
		if p == null {
			stress_ok = false;
			break;
		}
		let expected = ((i * 31 + 7) & 0xff) cast u8;
		let bytes [*]u8 = p cast _;
		if bytes[0] != expected || bytes[sizes[i] - 1] != expected {
			stress_ok = false;
		}
	}
	s.check(stress_ok, "mem.heap: stress alloc/free preserves live payloads");
	for let mut i usize = 0; i < 64; i += 2 {
		let p = ptrs[i];
		if p != null {
			let al usize = if (i & 7) == 0 { 64 } else { 16 };
			let new_sz = sizes[i] + 97;
			let moved = std.mem.realloc(&heap, p, sizes[i], new_sz, al).unwrap();
			let expected = ((i * 31 + 7) & 0xff) cast u8;
			let bytes [*]u8 = moved cast _;
			if bytes[0] != expected || bytes[sizes[i] - 1] != expected {
				stress_ok = false;
			}
			heap.free(moved, new_sz, al);
		}
	}
	s.check(stress_ok, "mem.heap: stress realloc preserves payloads across moves");

	// fixed.Allocator: LIFO alignment-padding reclaim, mark/rewind, resize align check.
	let mut fbuf [256]u8;
	let mut fa = std.mem.fixed.Allocator.init(fbuf[..]);
	let fp1 = fa.alloc(1, 1).unwrap();
	let u1 = fa.used();
	let fp2 = fa.alloc(16, 64).unwrap();
	s.check(((fp2 cast usize) & 63) == 0 && fa.used() > u1 + 16, "mem.fixed: aligned alloc padded");
	fa.free(fp2, 16, 64);
	s.check(fa.used() == u1, "mem.fixed: LIFO free reclaims alignment padding");
	let fm = fa.mark();
	let fp3 = fa.alloc(32, 16).unwrap();
	s.check(fa.resize(fp3, 32, 64, 16), "mem.fixed: resize latest grows in place");
	if (((fp1 cast usize) & 63) != 0) {
		s.check(!fa.resize(fp1, 1, 1, 64), "mem.fixed: resize rejects stricter align");
	}
	fa.rewind(fm);
	s.check(fa.used() == u1, "mem.fixed: rewind restores mark offset");
	fa.reset();
	s.check(fa.used() == 0 && fa.remaining() == 256, "mem.fixed: reset clears offset");

	// arena.Allocator: LIFO padding reclaim, oversized slab non-stranding, mark/rewind.
	let mut arena = std.mem.arena.Allocator<std.mem.page.Allocator>.init(&pa, 4096);
	defer arena.deinit();
	let ap1 = arena.alloc(1, 1).unwrap();
	let ap2 = arena.alloc(16, 64).unwrap();
	s.check(((ap2 cast usize) & 63) == 0, "mem.arena: align 64 satisfied");
	arena.free(ap2, 16, 64);
	let ap2_reuse = arena.alloc(16, 64).unwrap();
	s.check(
		(ap2_reuse cast usize) == (ap2 cast usize),
		"mem.arena: LIFO free reclaims alignment padding"
	);
	let am = arena.mark();
	// Oversized allocation must not strand free space in the active 4 KiB slab.
	let a_big = arena.alloc(8192, 16).unwrap();
	std.mem.set(a_big cast _, 0x77, 8192);
	let ap3 = arena.alloc(32, 16).unwrap();
	let diff_after_big = if (ap3 cast usize) > (ap1 cast usize) {
		(ap3 cast usize) - (ap1 cast usize)
	} else {
		(ap1 cast usize) - (ap3 cast usize)
	};
	s.check(
		diff_after_big < 4096,
		"mem.arena: oversized slab does not strand active slab space"
	);
	// Also allocate enough to push a new active slab ahead of mark, then rewind everything.
	let _ = arena.alloc(3000, 16).unwrap();
	let _ = arena.alloc(3000, 16).unwrap();
	arena.rewind(am);
	let ap3_again = arena.alloc(32, 16).unwrap();
	s.check(
		(ap3_again cast usize) == (ap3 cast usize),
		"mem.arena: rewind frees newer and oversized slabs and restores offset"
	);
	arena.reset();
	let ap_reset = arena.alloc(16, 16).unwrap();
	s.check((ap_reset cast usize) >= (ap1 cast usize) - 64, "mem.arena: reset reuses active slab");

	// pool.Allocator: owns provenance, slot alignment, foreign/mid-slot guard, reset.
	let mut pool = std.mem.pool.Allocator<std.mem.page.Allocator>.init(&pa, 32, 16, 4).unwrap();
	defer pool.deinit();
	let pp0 = pool.alloc(24, 8).unwrap();
	let pp1 = pool.alloc(32, 16).unwrap();
	let pp2 = pool.alloc(16, 16).unwrap();
	let pp3 = pool.alloc(32, 16).unwrap();
	// Triggers 2nd chunk allocation.
	let pp4 = pool.alloc(32, 16).unwrap();
	let mut foreign [32]u8;
	let pp0_bytes [*]mut u8 = pp0 cast _;
	let mid_slot *mut u8 = &pp0_bytes[8];
	s.check(pool.owns(pp0 cast _) && pool.owns(pp4 cast _), "mem.pool: owns valid slots");
	s.check(!pool.owns(foreign[..].ptr cast _), "mem.pool: rejects foreign pointer");
	s.check(!pool.owns(mid_slot cast _), "mem.pool: rejects mid-slot pointer");
	s.check(pool.resize(pp0, 24, 32, 16), "mem.pool: resize accepts owned slot within limit");
	s.check(!pool.resize(foreign[..].ptr cast _, 16, 16, 8), "mem.pool: resize rejects foreign");
	s.check(!pool.resize(mid_slot, 16, 16, 8), "mem.pool: resize rejects mid-slot");
	// Freeing foreign or mid-slot must be ignored safely.
	pool.free(foreign[..].ptr cast _, 16, 8);
	pool.free(mid_slot cast _, 16, 8);
	pool.free(pp1 cast _, 32, 16);
	let pp_reused = pool.alloc(32, 16).unwrap();
	s.check(
		(pp_reused cast usize) == (pp1 cast usize),
		"mem.pool: free/alloc ignores bad frees and reuses valid slot"
	);
	let _ = pp2;
	let _ = pp3;
	pool.reset();
	let mut all_owned = true;
	for let mut i usize = 0; i < 8; i += 1 {
		let p = pool.alloc(32, 16).unwrap();
		if !pool.owns(p cast _) {
			all_owned = false;
		}
	}
	s.check(all_owned, "mem.pool: reset reclaims all slots across chunks");
}
