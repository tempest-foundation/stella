mod stdlib.sort;
import "../types.sl";

fn swap_bytes(a [*]mut u8, b [*]mut u8, size usize) {
	let mut i usize = 0;
	for i < size; i += 1 {
		let tmp = a[i];
		a[i] = b[i];
		b[i] = tmp;
	}
}

fn sift_down(
	base [*]mut u8,
	start usize,
	end usize,
	size usize,
	compar $[fn.abi(c)] fn(*opaque, *opaque, ?*mut opaque) types.int,
	arg ?*mut opaque
) {
	let mut root = start;
	for {
		let child = root * 2 + 1;
		if child > end {
			break;
		}
		let mut swap_idx = root;
		if compar(
			(&base[swap_idx * size]) cast _,
			(&base[child * size]) cast _,
			arg
		) < 0 {
			swap_idx = child;
		}
		if child + 1 <= end && compar(
			(&base[swap_idx * size]) cast _,
			(&base[(child + 1) * size]) cast _,
			arg
		) < 0 {
			swap_idx = child + 1;
		}
		if swap_idx == root {
			break;
		}
		swap_bytes(base + root * size, base + swap_idx * size, size);
		root = swap_idx;
	}
}

$[fn.abi(c)]
fn call_plain_cmp(a *opaque, b *opaque, arg ?*mut opaque) types.int {
	let cmp = arg cast $[fn.abi(c)] fn(*opaque, *opaque) types.int;
	cmp(a, b)
}

/// Performs a binary search on a sorted array of `nmemb` elements of `size` bytes.
$[fn.abi(c), link.name]
export fn bsearch(
	key *opaque,
	base *opaque,
	nmemb types.size_t,
	size types.size_t,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) ?*mut opaque {
	if nmemb == 0 || size == 0 {
		return null;
	}
	let p = base cast [*]u8;
	let mut lo usize = 0;
	let mut hi = nmemb;
	for lo < hi {
		let mid = lo + (hi - lo) / 2;
		let elem = (&p[mid * size]) cast *opaque;
		let cmp = compar(key, elem);
		if cmp == 0 {
			return (elem mutcast) cast _;
		}
		if cmp < 0 {
			hi = mid;
		} else {
			lo = mid + 1;
		}
	}
	null
}

/// Sorts an array of `nmemb` elements of `size` bytes using comparator `compar`.
$[fn.abi(c), link.name]
export fn qsort_r(
	base *mut opaque,
	nmemb types.size_t,
	size types.size_t,
	compar $[fn.abi(c)] fn(*opaque, *opaque, ?*mut opaque) types.int,
	arg ?*mut opaque
) {
	if nmemb <= 1 || size == 0 {
		return;
	}
	let p = base cast [*]mut u8;
	let mut start = nmemb / 2;
	for start > 0 {
		start -= 1;
		sift_down(p, start, nmemb - 1, size, compar, arg);
	}
	let mut end = nmemb - 1;
	for end > 0 {
		swap_bytes(p + end * size, p, size);
		end -= 1;
		sift_down(p, 0, end, size, compar, arg);
	}
}

/// Sorts an array of `nmemb` elements of `size` bytes using comparator `compar`.
$[fn.abi(c), link.name]
export fn qsort(
	base *mut opaque,
	nmemb types.size_t,
	size types.size_t,
	compar $[fn.abi(c)] fn(*opaque, *opaque) types.int
) {
	qsort_r(base, nmemb, size, call_plain_cmp, compar cast ?*mut opaque);
}
