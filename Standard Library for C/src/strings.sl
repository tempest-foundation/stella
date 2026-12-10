mod strings;
import "./ctype.sl";
import "./types.sl";

fn ffs_u64(val u64) types.int {
	if val == 0 {
		return 0;
	}
	let mut v = val;
	let mut pos types.int = 1;
	if (v & 0xffffffff) == 0 {
		v >>= 32;
		pos += 32;
	}
	if (v & 0xffff) == 0 {
		v >>= 16;
		pos += 16;
	}
	if (v & 0xff) == 0 {
		v >>= 8;
		pos += 8;
	}
	if (v & 0xf) == 0 {
		v >>= 4;
		pos += 4;
	}
	if (v & 0x3) == 0 {
		v >>= 2;
		pos += 2;
	}
	if (v & 0x1) == 0 {
		pos += 1;
	}
	pos
}

/// Returns the 1-based index of the least significant set bit in `i`, or `0`.
$[fn.abi(c), link.name]
export fn ffs(i types.int) types.int {
	ffs_u64((i cast types.uint) cast u64)
}

/// Returns the 1-based index of the least significant set bit in `i`, or `0`.
$[fn.abi(c), link.name]
export fn ffsl(i types.long) types.int {
	ffs_u64((i cast types.ulong) cast u64)
}

/// Returns the 1-based index of the least significant set bit in `i`, or `0`.
$[fn.abi(c), link.name]
export fn ffsll(i types.longlong) types.int {
	ffs_u64(i cast u64)
}

/// Compares two NUL-terminated strings ignoring ASCII case.
$[fn.abi(c), link.name]
export fn strcasecmp(s1 [*]u8, s2 [*]u8) types.int {
	strncasecmp(s1, s2, (0 cast usize) -% 1)
}

/// Compares at most `n` bytes of two strings ignoring ASCII case.
$[fn.abi(c), link.name]
export fn strncasecmp(s1 [*]u8, s2 [*]u8, n types.size_t) types.int {
	let mut i usize = 0;
	for i < n; i += 1 {
		let c1 = ctype.tolower(s1[i] cast _);
		let c2 = ctype.tolower(s2[i] cast _);
		if c1 != c2 || c1 == 0 {
			return c1 - c2;
		}
	}
	0
}
