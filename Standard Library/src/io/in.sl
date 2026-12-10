mod std.io;
import "./fd.sl";
import "./io.sl";
import "./scan.sl";
import "std/err.sl";

/// Reads formatted input from `input`, expanding format placeholders at compile time.
pub macro read_from<R Reader>(input *mut R, s []u8, ...) std.err.Code {
	let mut res std.err.Code = .Success;
	const if @of.len(...) == 0 && s.len == 0 {
		res = .Success;
	} else if s.len == 0 {
		@diag.err("E_FMT_ARGS", "too many formatting arguments");
	} else {
		let mut sc std.io.scan.Scanner<R>;
		sc.init(input);
		const for let mut i usize = 0; let mut start usize = 0; let mut arg_i usize = 0;
			i < s.len; i += 1 {
			const if s[i] == '}' {
				const if i + 1 < s.len && s[i + 1] == '}' {
					const let chunk []u8 = s[start..i + 1];
					if res == .Success {
						res = sc.expect_bytes(chunk);
					}
					const {
						i += 1;
						start = i + 1;
					}
				} else {
					@diag.err("E_FMT_SPEC", "unmatched '}' in format string");
				}
			} else if s[i] == '{' {
				const if i + 1 >= s.len {
					@diag.err("E_FMT_SPEC", "unclosed '{' in format string");
				} else if s[i + 1] == '{' {
					const let chunk []u8 = s[start..i + 1];
					if res == .Success {
						res = sc.expect_bytes(chunk);
					}
					const {
						i += 1;
						start = i + 1;
					}
				} else {
					const if start < i {
						const let chunk []u8 = s[start..i];
						if res == .Success {
							res = sc.expect_bytes(chunk);
						}
					}
					const if s[i + 1] == '}' {
						const if arg_i >= @of.len(...) {
							@diag.err("E_FMT_ARGS", "missing formatting argument");
						} else {
							if res == .Success {
								res = std.io.scan.parse.value(
									&sc,
									...[arg_i],
									0
								);
							}
							const {
								arg_i += 1;
								i += 1;
								start = i + 1;
							}
						}
					} else if i + 2 < s.len && s[i + 2] == '}'
						&& (s[i + 1] == 'x' || s[i + 1] == 'c') {
						const if arg_i >= @of.len(...) {
							@diag.err("E_FMT_ARGS", "missing formatting argument");
						} else {
							const let spec u8 = s[i + 1];
							if res == .Success {
								res = std.io.scan.parse.value(
									&sc,
									...[arg_i],
									spec
								);
							}
							const {
								arg_i += 1;
								i += 2;
								start = i + 1;
							}
						}
					} else {
						@diag.err("E_FMT_SPEC", "invalid format specifier");
					}
				}
			}
			const if i + 1 == s.len {
				const if start < s.len {
					const let tail []u8 = s[start..s.len];
					if res == .Success {
						res = sc.expect_bytes(tail);
					}
				}
				const if arg_i != @of.len(...) {
					@diag.err("E_FMT_ARGS", "too many formatting arguments");
				}
			}
		}
	}
	res
}

/// Reads formatted input from stdin, ignoring any read or parse error.
pub macro read(s []u8, ...) {
	const if @of.len(...) == 0 && s.len == 0 {
		// Nothing to read.
	} else {
		let mut fd = std.io.fd.in();
		let _ = std.io.read_from!(&fd, s, ...);
	}
}
