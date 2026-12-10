mod arpa_inet;
import "./errno.sl";
import "./types.sl";

mod af {
	pub const let INET types.int = 2;
	pub const let INET6 types.int = 10;
}

const let INADDR_NONE u32 = 0xffffffff;

const let EAFNOSUPPORT types.int = 97;

const let ENOSPC types.int = 28;

let mut g_ntoa_buf [16]u8 = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

fn hex_val(c u8) types.int {
	if c >= '0' && c <= '9' { return (c - '0') cast _; }
	if c >= 'a' && c <= 'f' { return (c - 'a' + 10) cast _; }
	if c >= 'A' && c <= 'F' { return (c - 'A' + 10) cast _; }
	-1
}

mod parse {
	pub fn ipv4(src [*]u8, out [*]mut u8) bool {
		let mut i usize = 0;
		let mut part usize = 0;
		for part < 4 {
			let c = src[i];
			if c < '0' || c > '9' {
				return false;
			}
			let mut val u32 = 0;
			let mut digits usize = 0;
			if c == '0' && src[i + 1] >= '0' && src[i + 1] <= '9' {
				return false;
			}
			for src[i] >= '0' && src[i] <= '9' {
				val = val * 10 + ((src[i] - '0') cast u32);
				if val > 255 {
					return false;
				}
				digits += 1;
				i += 1;
			}
			if digits == 0 {
				return false;
			}
			out[part] = val cast _;
			part += 1;
			if part < 4 {
				if src[i] != '.' {
					return false;
				}
				i += 1;
			}
		}
		src[i] == 0
	}
}

fn format_ipv4(src [*]u8, dst [*]mut u8, size usize) bool {
	let mut buf [16]u8 = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
	let mut pos usize = 0;
	let mut p usize = 0;
	for p < 4 {
		if p > 0 {
			buf[pos] = '.';
			pos += 1;
		}
		let v = src[p] cast u32;
		if v >= 100 {
			buf[pos] = ('0' + ((v / 100) cast u8));
			pos += 1;
		}
		if v >= 10 {
			buf[pos] = ('0' + (((v / 10) % 10) cast u8));
			pos += 1;
		}
		buf[pos] = ('0' + ((v % 10) cast u8));
		pos += 1;
		p += 1;
	}
	buf[pos] = 0;
	if pos + 1 > size {
		return false;
	}
	let mut k usize = 0;
	for k <= pos {
		dst[k] = buf[k];
		k += 1;
	}
	true
}

mod parse {
	pub fn ipv6(src [*]u8, out [*]mut u8) bool {
		let mut words [8]u16 = [0, 0, 0, 0, 0, 0, 0, 0];
		let mut nwords usize = 0;
		let mut compress types.int = -1;
		let mut i usize = 0;
		if src[0] == ':' {
			if src[1] != ':' { return false; }
			compress = 0;
			i = 2;
		}
		for src[i] != 0 {
			if nwords >= 8 { return false; }
			if src[i] == ':' {
				if compress >= 0 { return false; }
				compress = nwords cast _;
				i += 1;
				continue;
			}
			let mut val u32 = 0;
			let mut digits usize = 0;
			for digits < 4 {
				let hv = hex_val(src[i]);
				if hv < 0 { break; }
				val = (val << 4) | (hv cast u32);
				digits += 1;
				i += 1;
			}
			if digits == 0 { return false; }
			words[nwords] = val cast _;
			nwords += 1;
			if src[i] == ':' {
				i += 1;
				if src[i] == 0 { return false; }
			} else if src[i] != 0 {
				return false;
			}
		}
		if compress >= 0 {
			let zeros = 8 - nwords;
			let mut j usize = 8;
			let c = compress cast usize;
			for j > c + zeros {
				j -= 1;
				words[j] = words[j - zeros];
			}
			let mut k = c;
			for k < c + zeros {
				words[k] = 0;
				k += 1;
			}
		} else if nwords != 8 {
			return false;
		}
		let mut w usize = 0;
		for w < 8 {
			out[w * 2] = (words[w] >> 8) cast _;
			out[w * 2 + 1] = (words[w] & 0xff) cast _;
			w += 1;
		}
		true
	}
}

/// Converts IPv4 dotted-decimal string `cp` to network-byte-order `u32`.
$[fn.abi(c), link.name]
export fn inet_addr(cp ?[*]u8) u32 {
	if cp == null { return INADDR_NONE; }
	let s = cp cast [*]u8;
	let mut b [4]u8 = [0, 0, 0, 0];
	if !parse.ipv4(s, (&b[0]) cast [*]mut u8) {
		return INADDR_NONE;
	}
	(b[0] cast u32) | ((b[1] cast u32) << 8) | ((b[2] cast u32) << 16) | ((b[3] cast u32) << 24)
}

/// Converts network-byte-order IPv4 address `in_addr` to a static dotted-decimal string.
$[fn.abi(c), link.name]
export fn inet_ntoa(in_addr u32) ?[*]mut u8 {
	let bytes [4]u8 = [
		(in_addr & 0xff) cast _,
		((in_addr >> 8) & 0xff) cast _,
		((in_addr >> 16) & 0xff) cast _,
		((in_addr >> 24) & 0xff) cast _
	];
	let _ = format_ipv4((&bytes[0]) cast [*]u8, (&g_ntoa_buf[0]) cast [*]mut u8, 16);
	(&g_ntoa_buf[0]) cast ?[*]mut u8
}

/// Parses presentation-format address `src` into network-byte-order `dst`.
$[fn.abi(c), link.name]
export fn inet_pton(family types.int, src ?[*]u8, dst ?*mut opaque) types.int {
	if src == null || dst == null { return 0; }
	let s = src cast [*]u8;
	let out = dst cast [*]mut u8;
	if family == af.INET {
		let mut b [4]u8 = [0, 0, 0, 0];
		if !parse.ipv4(s, (&b[0]) cast [*]mut u8) { return 0; }
		let mut i usize = 0;
		for i < 4 {
			out[i] = b[i];
			i += 1;
		}
		return 1;
	}
	if family == af.INET6 {
		if !parse.ipv6(s, out) { return 0; }
		return 1;
	}
	*errno.__errno_location() = EAFNOSUPPORT;
	-1
}

/// Formats network-byte-order address `src` into presentation string `dst`.
$[fn.abi(c), link.name]
export fn inet_ntop(family types.int, src ?*opaque, dst ?[*]mut u8, size u32) ?[*]mut u8 {
	if src == null || dst == null { return null; }
	let bytes = src cast [*]u8;
	let d = dst cast [*]mut u8;
	if family == af.INET {
		if !format_ipv4(bytes, d, size cast usize) {
			*errno.__errno_location() = ENOSPC;
			return null;
		}
		return d;
	}
	if family == af.INET6 {
		let mut buf [46]u8 = [
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
			0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
		];
		let mut pos usize = 0;
		let hex = "0123456789abcdef";
		let mut w usize = 0;
		for w < 8 {
			if w > 0 {
				buf[pos] = ':';
				pos += 1;
			}
			let val = ((bytes[w * 2] cast u32) << 8) | (bytes[w * 2 + 1] cast u32);
			let mut started = false;
			let mut shift u32 = 12;
			for true {
				let nib = ((val >> shift) & 0xf) cast usize;
				if nib != 0 || started || shift == 0 {
					buf[pos] = hex[nib];
					pos += 1;
					started = true;
				}
				if shift == 0 { break; }
				shift -= 4;
			}
			w += 1;
		}
		buf[pos] = 0;
		if pos + 1 > (size cast usize) {
			*errno.__errno_location() = ENOSPC;
			return null;
		}
		let mut i usize = 0;
		for i <= pos {
			d[i] = buf[i];
			i += 1;
		}
		return d;
	}
	*errno.__errno_location() = EAFNOSUPPORT;
	null
}
