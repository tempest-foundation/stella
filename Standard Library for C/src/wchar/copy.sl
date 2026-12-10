mod wchar.copy;
import "../types.sl";
import "./cmp.sl";
import "std/mem/allocator.sl";

$[fn.abi(c), link.name]
extern fn malloc(size types.size_t) ?*mut opaque;

const let WCHAR_BYTES usize = @of.size(types.wchar_t);

/// Copies the NUL-terminated wide string `src` into `dst`.
$[fn.abi(c), link.name]
export fn wcscpy(dst [*]mut types.wchar_t, src [*]types.wchar_t) [*]mut types.wchar_t {
	let n = wchar.cmp.wcslen(src);
	std.mem.copy(dst cast _, src cast _, (n + 1) * WCHAR_BYTES);
	dst
}

/// Copies up to `n` wide characters from `src` into `dst`, padding with NULs.
$[fn.abi(c), link.name]
export fn wcsncpy(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	n types.size_t
) [*]mut types.wchar_t {
	let _ = wcpncpy(dst, src, n);
	dst
}

/// Copies `src` into `dst` including NUL and returns a pointer to the NUL.
$[fn.abi(c), link.name]
export fn wcpcpy(dst [*]mut types.wchar_t, src [*]types.wchar_t) [*]mut types.wchar_t {
	let n = wchar.cmp.wcslen(src);
	std.mem.copy(dst cast _, src cast _, (n + 1) * WCHAR_BYTES);
	(&dst[n]) cast _
}

/// Copies up to `n` wide characters from `src` to `dst`, padding with NULs.
$[fn.abi(c), link.name]
pub export fn wcpncpy(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	n types.size_t
) [*]mut types.wchar_t {
	let slen = wchar.cmp.wcsnlen(src, n);
	if slen > 0 {
		std.mem.copy(dst cast _, src cast _, slen * WCHAR_BYTES);
	}
	let mut i = slen;
	for i < n; i += 1 {
		dst[i] = 0;
	}
	(&dst[slen]) cast _
}

/// Copies up to `size - 1` wide characters from `src` into `dst`, NUL-terminating.
$[fn.abi(c), link.name]
export fn wcslcpy(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	size types.size_t
) types.size_t {
	let slen = wchar.cmp.wcslen(src);
	if size > 0 {
		let copy_len = if slen >= size { size - 1 } else { slen };
		if copy_len > 0 {
			std.mem.copy(dst cast _, src cast _, copy_len * WCHAR_BYTES);
		}
		dst[copy_len] = 0;
	}
	slen
}

/// Appends the NUL-terminated wide string `src` onto `dst`.
$[fn.abi(c), link.name]
export fn wcscat(dst [*]mut types.wchar_t, src [*]types.wchar_t) [*]mut types.wchar_t {
	let off = wchar.cmp.wcslen(dst);
	let n = wchar.cmp.wcslen(src);
	std.mem.copy((&dst[off]) cast _, src cast _, (n + 1) * WCHAR_BYTES);
	dst
}

/// Appends at most `n` wide characters from `src` onto `dst` and NUL-terminates.
$[fn.abi(c), link.name]
export fn wcsncat(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	n types.size_t
) [*]mut types.wchar_t {
	let off = wchar.cmp.wcslen(dst);
	let slen = wchar.cmp.wcsnlen(src, n);
	if slen > 0 {
		std.mem.copy((&dst[off]) cast _, src cast _, slen * WCHAR_BYTES);
	}
	dst[off + slen] = 0;
	dst
}

/// Appends `src` onto `dst` within total buffer `size`, returning total length.
$[fn.abi(c), link.name]
export fn wcslcat(
	dst [*]mut types.wchar_t,
	src [*]types.wchar_t,
	size types.size_t
) types.size_t {
	let dlen = wchar.cmp.wcsnlen(dst, size);
	let slen = wchar.cmp.wcslen(src);
	if dlen < size {
		let avail = size - dlen - 1;
		let copy_len = if slen > avail { avail } else { slen };
		if copy_len > 0 {
			std.mem.copy((&dst[dlen]) cast _, src cast _, copy_len * WCHAR_BYTES);
		}
		dst[dlen + copy_len] = 0;
	}
	dlen + slen
}

/// Returns a newly allocated duplicate of the wide string `s`.
$[fn.abi(c), link.name]
export fn wcsdup(s [*]types.wchar_t) ?[*]mut types.wchar_t {
	let len = wchar.cmp.wcslen(s);
	let raw = malloc((len + 1) * WCHAR_BYTES);
	if raw == null {
		return null;
	}
	let dst = raw cast [*]mut types.wchar_t;
	std.mem.copy(dst cast _, s cast _, (len + 1) * WCHAR_BYTES);
	dst
}
