mod time.convert;
import "../errno.sl";
import "../types.sl";

const let EINVAL types.int = 22;

/// Calendar broken-down time representation.
$mem.repr(c)
pub struct Tm {
	pub tm_sec types.int,
	pub tm_min types.int,
	pub tm_hour types.int,
	pub tm_mday types.int,
	pub tm_mon types.int,
	pub tm_year types.int,
	pub tm_wday types.int,
	pub tm_yday types.int,
	pub tm_isdst types.int,
	pub tm_gmtoff types.long,
	pub tm_zone ?[*]u8
}

let mut g_tm Tm = .{
	tm_sec = 0, tm_min = 0, tm_hour = 0, tm_mday = 1, tm_mon = 0,
	tm_year = 70, tm_wday = 4, tm_yday = 0, tm_isdst = 0,
	tm_gmtoff = 0, tm_zone = null
};
let mut g_asctime_buf [32]u8;

fn is_leap(y i64) bool {
	(y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)
}

fn days_in_month(y i64, m usize) i64 {
	let mdays [12]i64 = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
	if m == 1 && is_leap(y) { return 29; }
	mdays[m]
}

/// Converts Epoch timestamp `*timep` to broken-down UTC time in `*result`.
$[fn.abi(c), link.name]
pub export fn gmtime_r(timep ?*types.long, result ?*mut Tm) ?*mut Tm {
	if timep == null || result == null {
		*errno.__errno_location() = EINVAL;
		return null;
	}
	let t = (*(timep cast *types.long)) cast i64;
	let out = result cast *mut Tm;
	let mut days = t / 86400;
	let mut rem = t % 86400;
	if rem < 0 {
		rem += 86400;
		days -= 1;
	}
	out.tm_hour = (rem / 3600) cast _;
	rem %= 3600;
	out.tm_min = (rem / 60) cast _;
	out.tm_sec = (rem % 60) cast _;

	let mut wday = (days + 4) % 7;
	if wday < 0 { wday += 7; }
	out.tm_wday = wday cast _;

	let mut year i64 = 1970;
	if days >= 0 {
		for true {
			let dy i64 = if is_leap(year) { 366 } else { 365 };
			if days < dy { break; }
			days -= dy;
			year += 1;
		}
	} else {
		for days < 0 {
			year -= 1;
			let dy i64 = if is_leap(year) { 366 } else { 365 };
			days += dy;
		}
	}
	out.tm_year = (year - 1900) cast _;
	out.tm_yday = days cast _;

	let mut mon usize = 0;
	for mon < 11 {
		let dm = days_in_month(year, mon);
		if days < dm { break; }
		days -= dm;
		mon += 1;
	}
	out.tm_mon = mon cast _;
	out.tm_mday = (days + 1) cast _;
	out.tm_isdst = 0;
	out.tm_gmtoff = 0;
	out.tm_zone = "UTC".ptr cast ?[*]u8;
	out
}

/// Converts Epoch timestamp `*timep` to broken-down UTC time (static buffer).
$[fn.abi(c), link.name]
export fn gmtime(timep ?*types.long) ?*mut Tm {
	gmtime_r(timep, &g_tm)
}

/// Converts Epoch timestamp `*timep` to broken-down local time in `*result`.
$[fn.abi(c), link.name]
pub export fn localtime_r(timep ?*types.long, result ?*mut Tm) ?*mut Tm {
	gmtime_r(timep, result)
}

/// Converts Epoch timestamp `*timep` to broken-down local time (static buffer).
$[fn.abi(c), link.name]
export fn localtime(timep ?*types.long) ?*mut Tm {
	localtime_r(timep, &g_tm)
}

/// Converts broken-down UTC time `*tm` into an Epoch timestamp.
$[fn.abi(c), link.name]
pub export fn timegm(tm ?*mut Tm) types.long {
	if tm == null { return -1; }
	let t = tm cast *mut Tm;
	let mut year = (t.tm_year cast i64) + 1900;
	let mut mon = t.tm_mon cast i64;
	if mon >= 12 || mon < 0 {
		let yadj = if mon >= 0 { mon / 12 } else { (mon - 11) / 12 };
		year += yadj;
		mon -= yadj * 12;
	}
	let mut days i64 = 0;
	if year >= 1970 {
		let mut y i64 = 1970;
		for y < year {
			days += if is_leap(y) { 366 } else { 365 };
			y += 1;
		}
	} else {
		let mut y = year;
		for y < 1970 {
			days -= if is_leap(y) { 366 } else { 365 };
			y += 1;
		}
	}
	let mut m i64 = 0;
	for m < mon {
		days += days_in_month(year, m cast usize);
		m += 1;
	}
	days += (t.tm_mday cast i64) - 1;
	let secs = days * 86400
		+ (t.tm_hour cast i64) * 3600
		+ (t.tm_min cast i64) * 60
		+ (t.tm_sec cast i64);
	let mut ts = secs cast types.long;
	let _ = gmtime_r(&ts, t);
	ts
}

/// Converts broken-down local time `*tm` into an Epoch timestamp.
$[fn.abi(c), link.name]
export fn mktime(tm ?*mut Tm) types.long {
	timegm(tm)
}

fn put_2digits(dst [*]mut u8, pos *mut usize, v types.int, pad_space bool) {
	let d1 = v / 10;
	let d0 = v % 10;
	dst[*pos] = if pad_space && d1 == 0 { ' ' } else { '0' + (d1 cast u8) };
	dst[*pos + 1] = '0' + (d0 cast u8);
	*pos += 2;
}

/// Formats broken-down time `*tm` into `"Www Mmm dd hh:mm:ss yyyy\n"` in `buf`.
$[fn.abi(c), link.name]
pub export fn asctime_r(tm ?*Tm, buf ?[*]mut u8) ?[*]mut u8 {
	if tm == null || buf == null { return null; }
	let t = tm cast *Tm;
	let out = buf cast [*]mut u8;
	let wdays = "SunMonTueWedThuFriSat";
	let mons = "JanFebMarAprMayJunJulAugSepOctNovDec";
	let wi = if t.tm_wday >= 0 && t.tm_wday < 7 { (t.tm_wday cast usize) * 3 } else { 0 };
	let mi = if t.tm_mon >= 0 && t.tm_mon < 12 { (t.tm_mon cast usize) * 3 } else { 0 };
	let mut p usize = 0;
	out[p] = wdays[wi]; out[p + 1] = wdays[wi + 1]; out[p + 2] = wdays[wi + 2]; p += 3;
	out[p] = ' '; p += 1;
	out[p] = mons[mi]; out[p + 1] = mons[mi + 1]; out[p + 2] = mons[mi + 2]; p += 3;
	out[p] = ' '; p += 1;
	put_2digits(out, &p, t.tm_mday, true);
	out[p] = ' '; p += 1;
	put_2digits(out, &p, t.tm_hour, false);
	out[p] = ':'; p += 1;
	put_2digits(out, &p, t.tm_min, false);
	out[p] = ':'; p += 1;
	put_2digits(out, &p, t.tm_sec, false);
	out[p] = ' '; p += 1;
	let y = (t.tm_year + 1900) cast u32;
	out[p] = '0' + (((y / 1000) % 10) cast u8);
	out[p + 1] = '0' + (((y / 100) % 10) cast u8);
	out[p + 2] = '0' + (((y / 10) % 10) cast u8);
	out[p + 3] = '0' + ((y % 10) cast u8);
	p += 4;
	out[p] = '\n';
	out[p + 1] = 0;
	buf
}

/// Formats broken-down time `*tm` into a static string.
$[fn.abi(c), link.name]
export fn asctime(tm ?*Tm) ?[*]mut u8 {
	asctime_r(tm, (&g_asctime_buf[0]) cast ?[*]mut u8)
}

/// Converts Epoch timestamp `*timep` to `"Www Mmm dd hh:mm:ss yyyy\n"` in `buf`.
$[fn.abi(c), link.name]
export fn ctime_r(timep ?*types.long, buf ?[*]mut u8) ?[*]mut u8 {
	let mut tmp Tm = .{
		tm_sec = 0, tm_min = 0, tm_hour = 0, tm_mday = 1, tm_mon = 0,
		tm_year = 70, tm_wday = 4, tm_yday = 0, tm_isdst = 0,
		tm_gmtoff = 0, tm_zone = null
	};
	if localtime_r(timep, &tmp) == null { return null; }
	asctime_r(&tmp, buf)
}

/// Converts Epoch timestamp `*timep` to a static date/time string.
$[fn.abi(c), link.name]
export fn ctime(timep ?*types.long) ?[*]mut u8 {
	ctime_r(timep, (&g_asctime_buf[0]) cast ?[*]mut u8)
}
