mod toml.utf8;

/// Validates that `src` is well-formed UTF-8, setting `err_line` and `err_col` on failure.
pub export fn validate(src []u8, err_line *mut usize, err_col *mut usize) bool {
	let mut i usize = 0;
	let mut line usize = 1;
	let mut col usize = 1;
	for i < src.len {
		let b0 = src[i];
		if b0 < 0x80 {
			if b0 == '\n' {
				line += 1;
				col = 1;
			} else {
				col += 1;
			}
			i += 1;
			continue;
		}
		if b0 >= 0xC2 && b0 <= 0xDF {
			if i + 1 >= src.len || (src[i + 1] & 0xC0) != 0x80 {
				*err_line = line;
				*err_col = col;
				return false;
			}
			i += 2;
			col += 1;
		} else if b0 >= 0xE0 && b0 <= 0xEF {
			if i + 2 >= src.len {
				*err_line = line;
				*err_col = col;
				return false;
			}
			let b1 = src[i + 1];
			let b2 = src[i + 2];
			if (b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80 {
				*err_line = line;
				*err_col = col;
				return false;
			}
			if (b0 == 0xE0 && b1 < 0xA0) || (b0 == 0xED && b1 >= 0xA0) {
				*err_line = line;
				*err_col = col;
				return false;
			}
			i += 3;
			col += 1;
		} else if b0 >= 0xF0 && b0 <= 0xF4 {
			if i + 3 >= src.len {
				*err_line = line;
				*err_col = col;
				return false;
			}
			let b1 = src[i + 1];
			let b2 = src[i + 2];
			let b3 = src[i + 3];
			if (b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80 || (b3 & 0xC0) != 0x80 {
				*err_line = line;
				*err_col = col;
				return false;
			}
			if (b0 == 0xF0 && b1 < 0x90) || (b0 == 0xF4 && b1 > 0x8F) {
				*err_line = line;
				*err_col = col;
				return false;
			}
			i += 4;
			col += 1;
		} else {
			*err_line = line;
			*err_col = col;
			return false;
		}
	}
	true
}

/// Parses a single hexadecimal digit into `out`.
pub export fn hex_digit(b u8, out *mut u32) bool {
	if b >= '0' && b <= '9' {
		*out = (b - '0') cast _;
		return true;
	}
	if b >= 'a' && b <= 'f' {
		*out = ((b - 'a') + 10) cast _;
		return true;
	}
	if b >= 'A' && b <= 'F' {
		*out = ((b - 'A') + 10) cast _;
		return true;
	}
	false
}
