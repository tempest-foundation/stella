mod libgen;

let mut g_dot [2]u8 = ['.' cast u8, 0];
let mut g_slash [2]u8 = ['/' cast u8, 0];

fn trim_trailing_slashes(path [*]mut u8) usize {
	let mut len usize = 0;
	for path[len] != 0; len += 1 {}
	for len > 0 && path[len - 1] == ('/' cast _); len -= 1 {}
	len
}

/// Returns the final component of `path`, modifying `path` in place if needed.
$[fn.abi(c), link.name]
export fn basename(path ?[*]mut u8) [*]mut u8 {
	if path == null {
		return (&g_dot[0]) cast _;
	}
	let p = path cast [*]mut u8;
	if p[0] == 0 {
		return (&g_dot[0]) cast _;
	}
	let end = trim_trailing_slashes(p);
	if end == 0 {
		return (&g_slash[0]) cast _;
	}
	p[end] = 0;
	let mut i = end;
	for i > 0; i -= 1 {
		if p[i - 1] == ('/' cast _) {
			return (&p[i]) cast _;
		}
	}
	p
}

/// Returns the parent directory component of `path`, modifying `path` in place.
$[fn.abi(c), link.name]
export fn dirname(path ?[*]mut u8) [*]mut u8 {
	if path == null {
		return (&g_dot[0]) cast _;
	}
	let p = path cast [*]mut u8;
	if p[0] == 0 {
		return (&g_dot[0]) cast _;
	}
	let mut end = trim_trailing_slashes(p);
	if end == 0 {
		return (&g_slash[0]) cast _;
	}
	for end > 0 && p[end - 1] != ('/' cast _); end -= 1 {}
	if end == 0 {
		return (&g_dot[0]) cast _;
	}
	for end > 0 && p[end - 1] == ('/' cast _); end -= 1 {}
	if end == 0 {
		return (&g_slash[0]) cast _;
	}
	p[end] = 0;
	p
}
