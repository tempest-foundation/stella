mod std.io.scan;
import "./io.sl";
import "std/char/ascii/is.sl";
import "std/err.sl";
import "std/err/option.sl";

/// Single-byte lookahead scanner over any `Reader`.
pub struct Scanner<R Reader> {
	source *mut R,
	has_peek bool,
	peek_val u8
}

impl<R Reader> Scanner<R> {
	/// Initializes a scanner around `source`.
	pub fn init(sc *mut Self, source *mut R) {
		sc.source = source;
		sc.has_peek = false;
		sc.peek_val = 0;
	}

	/// Reads the next byte, returning `.None` on EOF.
	pub fn next_byte(self *mut Self) std.err.Result<std.err.Option<u8>, std.err.Code> {
		if self.has_peek {
			self.has_peek = false;
			return .Ok(.Some(self.peek_val));
		}
		let mut buf [1]u8;
		for {
			let mut count usize = 0;
			let mut read_err std.err.Code = .Success;
			match self.source.read(buf[..]) {
				.Ok(n) => count = n,
				.Err(e) => read_err = e
			}
			if read_err == .InterruptedSystemCall {
				continue;
			}
			if read_err != .Success {
				return .Err(read_err);
			}
			if count == 0 {
				return .Ok(.None);
			}
			return .Ok(.Some(buf[0]));
		}
	}

	/// Pushes back one byte so the next `next_byte` call returns it.
	pub fn unread_byte(self *mut Self, b u8) {
		self.has_peek = true;
		self.peek_val = b;
	}

	/// Consumes zero or more ASCII whitespace bytes.
	pub fn skip_whitespace(self *mut Self) std.err.Code {
		for {
			let mut next std.err.Option<u8> = .None;
			let mut err std.err.Code = .Success;
			match self.next_byte() {
				.Ok(v) => next = v,
				.Err(e) => err = e
			}
			if err != .Success {
				return err;
			}
			match next {
				.None => return .Success,
				.Some(b) => {
					if !std.char.ascii.is.space(b) {
						self.unread_byte(b);
						return .Success;
					}
				}
			}
		}
	}

	/// Matches literal bytes in `expected`, treating ASCII whitespace as 0+ whitespace.
	pub fn expect_bytes(self *mut Self, expected []u8) std.err.Code {
		for let mut i usize = 0; i < expected.len; i += 1 {
			let want = expected[i];
			if std.char.ascii.is.space(want) {
				let err = self.skip_whitespace();
				if err != .Success {
					return err;
				}
				continue;
			}
			let mut next std.err.Option<u8> = .None;
			let mut err std.err.Code = .Success;
			match self.next_byte() {
				.Ok(v) => next = v,
				.Err(e) => err = e
			}
			if err != .Success {
				return err;
			}
			match next {
				.None => return .NoDataAvailable,
				.Some(got) => {
					if got != want {
						self.unread_byte(got);
						return .BadMessage;
					}
				}
			}
		}
		.Success
	}
}

/// Value parsing helpers for `Scanner`.
pub mod parse {
	fn digit_value(b u8, base u8) i16 {
		if b >= '0' && b <= '9' {
			let d = (b - '0') cast i16;
			if d < (base cast i16) {
				return d;
			}
			return -1;
		}
		if base > 10 {
			if b >= 'a' && b <= 'f' {
				let d = (b - 'a' + 10) cast i16;
				if d < (base cast i16) {
					return d;
				}
			} else if b >= 'A' && b <= 'F' {
				let d = (b - 'A' + 10) cast i16;
				if d < (base cast i16) {
					return d;
				}
			}
		}
		-1
	}

	/// Bounded integer parsers.
	pub mod bounded {
		/// Parses an unsigned integer bounded by `max_val`.
		pub fn uint<R Reader>(
			sc *mut std.io.scan.Scanner<R>,
			base u8,
			max_val u64,
			skip_ws bool
		) std.err.Result<u64, std.err.Code> {
			if skip_ws {
				let ws_err = sc.skip_whitespace();
				if ws_err != .Success {
					return .Err(ws_err);
				}
			}
			let mut acc u64 = 0;
			let mut digits usize = 0;
			let base64 u64 = base cast _;
			for {
				let next = std.err.try!(sc.next_byte());
				match next {
					.None => {
						if digits == 0 {
							return .Err(.NoDataAvailable);
						}
						return .Ok(acc);
					}
					.Some(b) => {
						let d = digit_value(b, base);
						if d < 0 {
							sc.unread_byte(b);
							if digits == 0 {
								return .Err(.BadMessage);
							}
							return .Ok(acc);
						}
						let du = d cast u64;
						if acc > (max_val - du) / base64 {
							return .Err(.NumericalResultOutOfRange);
						}
						acc = acc * base64 + du;
						digits += 1;
					}
				}
			}
		}

		/// Parses a signed decimal integer bounded by `[min_val, max_val]`.
		pub fn sint<R Reader>(
			sc *mut std.io.scan.Scanner<R>,
			min_val i64,
			max_val i64
		) std.err.Result<i64, std.err.Code> {
			let ws_err = sc.skip_whitespace();
			if ws_err != .Success {
				return .Err(ws_err);
			}
			let first = std.err.try!(sc.next_byte());
			let mut negative = false;
			match first {
				.None => return .Err(.NoDataAvailable),
				.Some(b) => {
					if b == '-' {
						negative = true;
					} else if b != '+' {
						sc.unread_byte(b);
					}
				}
			}
			let limit u64 = if negative {
				(0 cast u64) -% (min_val cast u64)
			} else {
				max_val cast u64
			};
			let mag = std.err.try!(bounded.uint(sc, 10, limit, false));
			if negative {
				return .Ok(((0 cast u64) -% mag) cast i64);
			}
			.Ok(mag cast i64)
		}
	}

	/// Parses an `f64` value in decimal or scientific notation.
	pub fn float_f64<R Reader>(sc *mut std.io.scan.Scanner<R>) std.err.Result<f64, std.err.Code> {
		let ws_err = sc.skip_whitespace();
		if ws_err != .Success {
			return .Err(ws_err);
		}
		let first = std.err.try!(sc.next_byte());
		let mut negative = false;
		match first {
			.None => return .Err(.NoDataAvailable),
			.Some(b) => {
				if b == '-' {
					negative = true;
				} else if b != '+' {
					sc.unread_byte(b);
				}
			}
		}
		let mut value f64 = 0.0;
		let mut digits usize = 0;
		let mut seen_dot = false;
		let mut frac_scale f64 = 1.0;
		for {
			let next = std.err.try!(sc.next_byte());
			match next {
				.None => break,
				.Some(b) => {
					if b >= '0' && b <= '9' {
						let d = ((b - '0') cast u64) cast f64;
						if seen_dot {
							frac_scale *= 10.0;
							value += d / frac_scale;
						} else {
							value = value * 10.0 + d;
						}
						digits += 1;
					} else if b == '.' && !seen_dot {
						seen_dot = true;
					} else if (b == 'e' || b == 'E') && digits > 0 {
						let mut exp_neg = false;
						let exp_first = std.err.try!(sc.next_byte());
						match exp_first {
							.None => return .Err(.BadMessage),
							.Some(eb) => {
								if eb == '-' {
									exp_neg = true;
								} else if eb != '+' {
									sc.unread_byte(eb);
								}
							}
						}
						let exp_mag = std.err.try!(bounded.uint(sc, 10, 308, false));
						let mut step usize = 0;
						for step < (exp_mag cast usize) {
							if exp_neg {
								value /= 10.0;
							} else {
								value *= 10.0;
							}
							step += 1;
						}
						break;
					} else {
						sc.unread_byte(b);
						break;
					}
				}
			}
		}
		if digits == 0 {
			return .Err(.BadMessage);
		}
		if negative {
			value = -value;
		}
		.Ok(value)
	}

	/// Parses a boolean (`"true"` or `"false"`).
	pub fn bool_val<R Reader>(sc *mut std.io.scan.Scanner<R>) std.err.Result<bool, std.err.Code> {
		let ws_err = sc.skip_whitespace();
		if ws_err != .Success {
			return .Err(ws_err);
		}
		let first = std.err.try!(sc.next_byte());
		match first {
			.None => .Err(.NoDataAvailable),
			.Some(b) => {
				if b == 't' {
					let err = sc.expect_bytes("rue");
					if err != .Success {
						return .Err(err);
					}
					return .Ok(true);
				}
				if b == 'f' {
					let err = sc.expect_bytes("alse");
					if err != .Success {
						return .Err(err);
					}
					return .Ok(false);
				}
				sc.unread_byte(b);
				.Err(.BadMessage)
			}
		}
	}

	/// Reads a whitespace-delimited token into `out`.
	pub fn token<R Reader>(sc *mut Scanner<R>, out []mut u8) std.err.Code {
		let ws_err = sc.skip_whitespace();
		if ws_err != .Success {
			return ws_err;
		}
		let mut written usize = 0;
		for {
			let mut next std.err.Option<u8> = .None;
			let mut err std.err.Code = .Success;
			match sc.next_byte() {
				.Ok(v) => next = v,
				.Err(e) => err = e
			}
			if err != .Success {
				return err;
			}
			match next {
				.None => {
					if written == 0 {
						return .NoDataAvailable;
					}
					return .Success;
				}
				.Some(b) => {
					if std.char.ascii.is.space(b) {
						sc.unread_byte(b);
						if written == 0 {
							return .NoDataAvailable;
						}
						return .Success;
					}
					if written == out.len {
						sc.unread_byte(b);
						return .BufferTooSmall;
					}
					out[written] = b;
					written += 1;
				}
			}
		}
	}

	fn read_raw_byte<R Reader>(sc *mut std.io.scan.Scanner<R>) std.err.Result<u8, std.err.Code> {
		match std.err.try!(sc.next_byte()) {
			.None => .Err(.NoDataAvailable),
			.Some(b) => .Ok(b)
		}
	}

	/// Parses a signed integer into `target` according to format specifier `spec`.
	$!opt.inline
	pub fn value<R Reader, T i>(
		sc *mut std.io.scan.Scanner<R>,
		target *mut T,
		spec u8
	) std.err.Code {
		let bits = @of.size(T) * 8;
		if spec == 'c' {
			match read_raw_byte(sc) {
				.Ok(b) => {
					*target = (b cast i8) cast _;
					return .Success;
				}
				.Err(e) => return e
			}
		}
		if spec == 'x' {
			let max_u u64 = if bits == 64 {
				~(0 cast u64)
			} else {
				((1 cast u64) << bits) - 1
			};
			match bounded.uint(sc, 16, max_u, true) {
				.Ok(v) => {
					*target = v cast _;
					return .Success;
				}
				.Err(e) => return e
			}
		}
		if spec == 0 {
			let max_i i64 = if bits == 64 {
				9223372036854775807
			} else {
				(((1 cast u64) << (bits - 1)) - 1) cast i64
			};
			let min_i i64 = (-max_i) - 1;
			match bounded.sint(sc, min_i, max_i) {
				.Ok(v) => {
					*target = v cast _;
					return .Success;
				}
				.Err(e) => return e
			}
		}
		.InvalidArgument
	}

	/// Parses an unsigned integer into `target` according to format specifier `spec`.
	$!opt.inline
	pub fn value<R Reader, T u>(
		sc *mut std.io.scan.Scanner<R>,
		target *mut T,
		spec u8
	) std.err.Code {
		let bits = @of.size(T) * 8;
		if spec == 'c' {
			match read_raw_byte(sc) {
				.Ok(b) => {
					*target = b cast _;
					return .Success;
				}
				.Err(e) => return e
			}
		}
		if spec == 0 || spec == 'x' {
			let base u8 = if spec == 'x' { 16 } else { 10 };
			let max_u u64 = if bits == 64 {
				~(0 cast u64)
			} else {
				((1 cast u64) << bits) - 1
			};
			match bounded.uint(sc, base, max_u, true) {
				.Ok(v) => {
					*target = v cast _;
					return .Success;
				}
				.Err(e) => return e
			}
		}
		.InvalidArgument
	}

	/// Parses a floating-point value into `target` according to format specifier `spec`.
	$!opt.inline
	pub fn value<R Reader, T f>(
		sc *mut std.io.scan.Scanner<R>,
		target *mut T,
		spec u8
	) std.err.Code {
		if spec != 0 {
			return .InvalidArgument;
		}
		match float_f64(sc) {
			.Ok(v) => {
				*target = v cast _;
				.Success
			}
			.Err(e) => e
		}
	}

	/// Parses a boolean value into `target` according to format specifier `spec`.
	$!opt.inline
	pub fn value<R Reader>(
		sc *mut std.io.scan.Scanner<R>,
		target *mut bool,
		spec u8
	) std.err.Code {
		if spec != 0 {
			return .InvalidArgument;
		}
		match bool_val(sc) {
			.Ok(v) => {
				*target = v;
				.Success
			}
			.Err(e) => e
		}
	}

	/// Reads a whitespace-delimited token into `target` according to format specifier `spec`.
	$!opt.inline
	pub fn value<R Reader>(
		sc *mut std.io.scan.Scanner<R>,
		target []mut u8,
		spec u8
	) std.err.Code {
		if spec != 0 {
			return .InvalidArgument;
		}
		token(sc, target)
	}
}
