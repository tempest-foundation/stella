mod locale;
import "types.sl";

const let LC_ALL types.int = 6;

const let CHAR_MAX_VAL i8 = 127;

/// C locale numeric and monetary formatting conventions (`struct lconv`).
$mem.repr(c)
pub struct Lconv {
	pub decimal_point [*]u8,
	pub thousands_sep [*]u8,
	pub grouping [*]u8,
	pub int_curr_symbol [*]u8,
	pub currency_symbol [*]u8,
	pub mon_decimal_point [*]u8,
	pub mon_thousands_sep [*]u8,
	pub mon_grouping [*]u8,
	pub positive_sign [*]u8,
	pub negative_sign [*]u8,
	pub int_frac_digits i8,
	pub frac_digits i8,
	pub p_cs_precedes i8,
	pub p_sep_by_space i8,
	pub n_cs_precedes i8,
	pub n_sep_by_space i8,
	pub p_sign_posn i8,
	pub n_sign_posn i8,
	pub int_p_cs_precedes i8,
	pub int_p_sep_by_space i8,
	pub int_n_cs_precedes i8,
	pub int_n_sep_by_space i8,
	pub int_p_sign_posn i8,
	pub int_n_sign_posn i8
}

let mut g_c_lconv Lconv;
let mut g_lconv_init bool = false;

fn cstr_eq(a [*]u8, b [*]u8) bool {
	let mut i usize = 0;
	for {
		if a[i] != b[i] {
			return false;
		}
		if a[i] == 0 {
			return true;
		}
		i += 1;
	}
	true
}

/// Sets or queries the program's current locale for `category`.
$[fn.abi(c), link.name]
export fn setlocale(category types.int, locale ?[*]u8) ?[*]u8 {
	if category < 0 || category > LC_ALL {
		return null;
	}
	if locale == null {
		return c"C";
	}
	let lptr = locale cast [*]u8;
	if cstr_eq(lptr, c"") || cstr_eq(lptr, c"C") || cstr_eq(lptr, c"POSIX") {
		return c"C";
	}
	null
}

/// Returns a pointer to the `lconv` structure for the current locale.
$[fn.abi(c), link.name]
export fn localeconv() *mut Lconv {
	if !g_lconv_init {
		g_c_lconv.decimal_point = c".";
		g_c_lconv.thousands_sep = c"";
		g_c_lconv.grouping = c"";
		g_c_lconv.int_curr_symbol = c"";
		g_c_lconv.currency_symbol = c"";
		g_c_lconv.mon_decimal_point = c"";
		g_c_lconv.mon_thousands_sep = c"";
		g_c_lconv.mon_grouping = c"";
		g_c_lconv.positive_sign = c"";
		g_c_lconv.negative_sign = c"";
		g_c_lconv.int_frac_digits = CHAR_MAX_VAL;
		g_c_lconv.frac_digits = CHAR_MAX_VAL;
		g_c_lconv.p_cs_precedes = CHAR_MAX_VAL;
		g_c_lconv.p_sep_by_space = CHAR_MAX_VAL;
		g_c_lconv.n_cs_precedes = CHAR_MAX_VAL;
		g_c_lconv.n_sep_by_space = CHAR_MAX_VAL;
		g_c_lconv.p_sign_posn = CHAR_MAX_VAL;
		g_c_lconv.n_sign_posn = CHAR_MAX_VAL;
		g_c_lconv.int_p_cs_precedes = CHAR_MAX_VAL;
		g_c_lconv.int_p_sep_by_space = CHAR_MAX_VAL;
		g_c_lconv.int_n_cs_precedes = CHAR_MAX_VAL;
		g_c_lconv.int_n_sep_by_space = CHAR_MAX_VAL;
		g_c_lconv.int_p_sign_posn = CHAR_MAX_VAL;
		g_c_lconv.int_n_sign_posn = CHAR_MAX_VAL;
		g_lconv_init = true;
	}
	&g_c_lconv
}
