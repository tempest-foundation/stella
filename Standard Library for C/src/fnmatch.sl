mod fnmatch;
import "types.sl";

mod fnm {
	pub const let NOMATCH types.int = 1;
	pub const let PATHNAME types.int = 1;
	pub const let NOESCAPE types.int = 2;
	pub const let PERIOD types.int = 4;
}

fn match_bracket(pat [*]u8, pi *mut usize, ch u8, flags types.int) types.int {
	let mut i = *pi;
	let negate = pat[i] == '!' || pat[i] == '^';
	if negate { i += 1; }
	let mut matched = false;
	let mut first = true;
	for pat[i] != 0 {
		if pat[i] == ']' && !first {
			*pi = i + 1;
			if matched != negate { return 1; }
			return 0;
		}
		first = false;
		let mut c1 = pat[i];
		if c1 == '\\' && (flags & fnm.NOESCAPE) == 0 && pat[i + 1] != 0 {
			i += 1;
			c1 = pat[i];
		}
		i += 1;
		if pat[i] == '-' && pat[i + 1] != 0 && pat[i + 1] != ']' {
			i += 1;
			let mut c2 = pat[i];
			if c2 == '\\' && (flags & fnm.NOESCAPE) == 0 && pat[i + 1] != 0 {
				i += 1;
				c2 = pat[i];
			}
			i += 1;
			if ch >= c1 && ch <= c2 {
				matched = true;
			}
		} else if ch == c1 {
			matched = true;
		}
	}
	-1
}

fn is_period_blocked(str [*]u8, si usize, flags types.int, start bool) bool {
	if (flags & fnm.PERIOD) == 0 || str[si] != '.' {
		return false;
	}
	if start { return true; }
	if (flags & fnm.PATHNAME) != 0 && si > 0 {
		return str[si - 1] == '/';
	}
	false
}

fn fnmatch_rec(pat [*]u8, pi usize, str [*]u8, si usize, flags types.int, start bool) bool {
	let p = pat[pi];
	let s = str[si];
	if p == 0 {
		return s == 0;
	}
	if p == '*' {
		let mut np = pi;
		for pat[np] == '*' { np += 1; }
		if is_period_blocked(str, si, flags, start) {
			return false;
		}
		if pat[np] == 0 {
			if (flags & fnm.PATHNAME) != 0 {
				let mut k = si;
				for str[k] != 0 {
					if str[k] == '/' { return false; }
					k += 1;
				}
			}
			return true;
		}
		let mut k = si;
		for true {
			if fnmatch_rec(pat, np, str, k, flags, false) {
				return true;
			}
			if str[k] == 0 || ((flags & fnm.PATHNAME) != 0 && str[k] == '/') {
				return false;
			}
			k += 1;
		}
		return false;
	}
	if s == 0 {
		return false;
	}
	if is_period_blocked(str, si, flags, start) && p != '.' {
		return false;
	}
	if p == '?' {
		if (flags & fnm.PATHNAME) != 0 && s == '/' { return false; }
		return fnmatch_rec(pat, pi + 1, str, si + 1, flags, false);
	}
	if p == '[' {
		if (flags & fnm.PATHNAME) != 0 && s == '/' { return false; }
		let mut next_pi = pi + 1;
		let res = match_bracket(pat, &next_pi, s, flags);
		if res == 1 {
			return fnmatch_rec(pat, next_pi, str, si + 1, flags, false);
		}
		if res == 0 { return false; }
		if s != '[' { return false; }
		return fnmatch_rec(pat, pi + 1, str, si + 1, flags, false);
	}
	let mut pc = p;
	let mut next_pi = pi + 1;
	if p == '\\' && (flags & fnm.NOESCAPE) == 0 && pat[pi + 1] != 0 {
		pc = pat[pi + 1];
		next_pi = pi + 2;
	}
	if s != pc { return false; }
	fnmatch_rec(pat, next_pi, str, si + 1, flags, false)
}

/// Matches `string` against shell wildcard `pattern`.
$[fn.abi(c), link.name]
export fn fnmatch(pattern ?[*]u8, string ?[*]u8, flags types.int) types.int {
	if pattern == null || string == null { return fnm.NOMATCH; }
	let p = pattern cast [*]u8;
	let s = string cast [*]u8;
	if fnmatch_rec(p, 0, s, 0, flags, true) { 0 } else { fnm.NOMATCH }
}
