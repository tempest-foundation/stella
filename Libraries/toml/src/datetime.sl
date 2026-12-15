mod toml.datetime;
import "./types.sl";

/// Date and digit predicates.
pub mod is {
	/// Returns true for ASCII decimal digits.
	pub export fn digit(b u8) bool {
		b >= '0' && b <= '9'
	}

	/// Returns true when `y` is a Gregorian leap year.
	pub export fn leap_year(y u16) bool {
		(y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)
	}

	/// Returns true when `s` is a `YYYY-MM-DD` date prefix.
	pub export fn date_prefix(s []u8) bool {
		s.len == 10 && digit(s[0]) && digit(s[1]) && digit(s[2]) && digit(s[3])
			&& s[4] == '-' && digit(s[5]) && digit(s[6]) && s[7] == '-'
			&& digit(s[8]) && digit(s[9])
	}
}

fn days_in_month(y u16, m u8) u8 {
	if m == 2 {
		return if is.leap_year(y) { 29 } else { 28 };
	}
	if m == 4 || m == 6 || m == 9 || m == 11 {
		return 30;
	}
	31
}

fn read_digits(s []u8, pos usize, count usize, out *mut u32) bool {
	if pos + count > s.len {
		return false;
	}
	let mut v u32 = 0;
	for let mut i usize = 0; i < count; i += 1 {
		let b = s[pos + i];
		if !is.digit(b) {
			return false;
		}
		v = v * 10 + ((b - '0') cast u32);
	}
	*out = v;
	true
}

/// Returns true when `s` begins with a date or time pattern.
pub export fn looks_like(s []u8) bool {
	if s.len >= 5 && is.digit(s[0]) && is.digit(s[1]) && s[2] == ':' {
		return true;
	}
	if s.len >= 10 && is.digit(s[0]) && is.digit(s[1]) && is.digit(s[2]) && is.digit(s[3])
		&& s[4] == '-' {
		return true;
	}
	false
}

/// Parses an RFC 3339 / TOML 1.0 date, time, local date-time, or offset date-time.
pub export fn parse(s []u8, dt *mut toml.DateTime) bool {
	let mut pos usize = 0;
	if s.len >= 10 && s[4] == '-' {
		let mut y u32 = 0;
		let mut m u32 = 0;
		let mut d u32 = 0;
		if !read_digits(s, 0, 4, &y) || s[4] != '-' || !read_digits(s, 5, 2, &m)
			|| s[7] != '-' || !read_digits(s, 8, 2, &d) {
			return false;
		}
		if m < 1 || m > 12 {
			return false;
		}
		let max_d = days_in_month(y cast u16, m cast u8) cast u32;
		if d < 1 || d > max_d {
			return false;
		}
		dt.has_date = true;
		dt.year = y cast _;
		dt.month = m cast _;
		dt.day = d cast _;
		pos = 10;
		if pos == s.len {
			return true;
		}
		let sep = s[pos];
		if sep != 'T' && sep != 't' && sep != ' ' {
			return false;
		}
		pos += 1;
	}
	if pos + 8 > s.len {
		return false;
	}
	let mut hr u32 = 0;
	let mut mn u32 = 0;
	let mut sc u32 = 0;
	if !read_digits(s, pos, 2, &hr) || s[pos + 2] != ':'
		|| !read_digits(s, pos + 3, 2, &mn) || s[pos + 5] != ':'
		|| !read_digits(s, pos + 6, 2, &sc) {
		return false;
	}
	if hr > 23 || mn > 59 || sc > 60 {
		return false;
	}
	dt.has_time = true;
	dt.hour = hr cast _;
	dt.minute = mn cast _;
	dt.second = sc cast _;
	pos += 8;
	if pos < s.len && s[pos] == '.' {
		pos += 1;
		let frac_start = pos;
		let mut ns u32 = 0;
		let mut digits usize = 0;
		for pos < s.len && is.digit(s[pos]) {
			if digits < 9 {
				ns = ns * 10 + ((s[pos] - '0') cast u32);
			}
			digits += 1;
			pos += 1;
		}
		if pos == frac_start {
			return false;
		}
		for digits < 9 {
			ns *= 10;
			digits += 1;
		}
		dt.nanosecond = ns;
	}
	if pos == s.len {
		return true;
	}
	if !dt.has_date {
		return false;
	}
	if s[pos] == 'Z' || s[pos] == 'z' {
		dt.has_offset = true;
		dt.offset_minutes = 0;
		return pos + 1 == s.len;
	}
	if s[pos] == '+' || s[pos] == '-' {
		let sign i16 = if s[pos] == '-' { -1 } else { 1 };
		pos += 1;
		if pos + 5 != s.len || s[pos + 2] != ':' {
			return false;
		}
		let mut oh u32 = 0;
		let mut om u32 = 0;
		if !read_digits(s, pos, 2, &oh) || !read_digits(s, pos + 3, 2, &om) {
			return false;
		}
		if oh > 23 || om > 59 {
			return false;
		}
		dt.has_offset = true;
		dt.offset_minutes = sign * (((oh * 60 + om) cast i16));
		return true;
	}
	false
}
