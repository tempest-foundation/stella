mod std.io;
import "./buffer.sl";
import "./fd.sl";
import "./fmt.sl";
import "./io.sl";
import "std/err.sl";

/// Writes a string slice or formatted output through a writer, expanding at compile time.
pub macro write<W Writer>(output *mut W, s []u8, ...) std.err.Code {
	const if @of.len(...) == 0 && s.len == 0 {
		.Success
	} else if s.len == 0 {
		@diag.err("E_FMT_ARGS", "too many formatting arguments");
		.InvalidArgument
	} else {
		let mut res std.err.Code = .Success;
		const for let mut i usize = 0; let mut start usize = 0;
			let mut arg_i usize = 0; let mut wrote_any usize = 0; i < s.len; i += 1 {
			const if s[i] == '}' {
				const if i + 1 < s.len && s[i + 1] == '}' {
					const let chunk []u8 = s[start..i + 1];
					const if wrote_any == 0 {
						res = std.io.all.write(output, chunk);
						const {
							wrote_any = 1;
						}
					} else {
						if res == .Success {
							res = std.io.all.write(output, chunk);
						}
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
					const if wrote_any == 0 {
						res = std.io.all.write(output, chunk);
						const {
							wrote_any = 1;
						}
					} else {
						if res == .Success {
							res = std.io.all.write(output, chunk);
						}
					}
					const {
						i += 1;
						start = i + 1;
					}
				} else {
					const if start < i {
						const let chunk []u8 = s[start..i];
						const if wrote_any == 0 {
							res = std.io.all.write(output, chunk);
							const {
								wrote_any = 1;
							}
						} else {
							if res == .Success {
								res = std.io.all.write(output, chunk);
							}
						}
					}
					const if s[i + 1] == '}' {
						const if arg_i >= @of.len(...) {
							@diag.err("E_FMT_ARGS", "missing formatting argument");
						} else {
							const if wrote_any == 0 {
								res = std.io.fmt.emit.value(output, ...[arg_i], 0);
								const {
									wrote_any = 1;
								}
							} else {
								if res == .Success {
									res = std.io.fmt.emit.value(output, ...[arg_i], 0);
								}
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
							const if wrote_any == 0 {
								res = std.io.fmt.emit.value(output, ...[arg_i], spec);
								const {
									wrote_any = 1;
								}
							} else {
								if res == .Success {
									res = std.io.fmt.emit.value(output, ...[arg_i], spec);
								}
							}
							const {
								arg_i += 1;
								i += 2;
								start = i + 1;
							}
						}
					} else if i + 3 < s.len && s[i + 1] == 'c' && s[i + 2] == 's'
						&& s[i + 3] == '}' {
						const if arg_i >= @of.len(...) {
							@diag.err("E_FMT_ARGS", "missing formatting argument");
						} else {
							const if wrote_any == 0 {
								res = std.io.fmt.emit.value(output, ...[arg_i], 's');
								const {
									wrote_any = 1;
								}
							} else {
								if res == .Success {
									res = std.io.fmt.emit.value(output, ...[arg_i], 's');
								}
							}
							const {
								arg_i += 1;
								i += 3;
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
					const if wrote_any == 0 {
						res = std.io.all.write(output, tail);
						const {
							wrote_any = 1;
						}
					} else {
						if res == .Success {
							res = std.io.all.write(output, tail);
						}
					}
				}
				const if arg_i != @of.len(...) {
					@diag.err("E_FMT_ARGS", "too many formatting arguments");
				}
			}
		}
		res
	}
}

/// Helpers for emitting formatted output to descriptors.
pub mod emit {
	/// Unescapes `{{` and `}}` in `s` into a fixed-size array for compile-time evaluation.
	pub fn unescape_array<N usize>(s []u8) [N]u8 {
		let mut out [N]u8;
		let mut pos usize = 0;
		let mut i usize = 0;
		for i < s.len {
			if (s[i] == '{' || s[i] == '}') && i + 1 < s.len && s[i + 1] == s[i] {
				out[pos] = s[i];
				pos += 1;
				i += 2;
			} else {
				out[pos] = s[i];
				pos += 1;
				i += 1;
			}
		}
		out
	}

	/// Formats to an open descriptor, buffering with `SmallWriter` only for multi-segment output.
	pub macro buffered(fd *mut std.io.fd.Descriptor, s []u8, ...) {
		const if @of.len(...) == 0 && s.len == 0 {
			// Nothing to emit.
		} else if s.len == 0 {
			@diag.err("E_FMT_ARGS", "too many formatting arguments");
		} else {
			const for let mut i usize = 0; let mut start usize = 0;
				let mut arg_i usize = 0; let mut segments usize = 0;
				let mut lit_end usize = 0; let mut unescaped_len usize = 0;
				let mut single_spec u8 = 0; i < s.len; i += 1 {
				const if s[i] == '}' {
					const if i + 1 < s.len && s[i + 1] == '}' {
						const {
							segments += 1;
							lit_end = i + 1;
							unescaped_len += (i + 1) - start;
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
						const {
							segments += 1;
							lit_end = i + 1;
							unescaped_len += (i + 1) - start;
							i += 1;
							start = i + 1;
						}
					} else {
						const if start < i {
							const {
								segments += 1;
							}
						}
						const if s[i + 1] == '}' {
							const if arg_i >= @of.len(...) {
								@diag.err("E_FMT_ARGS", "missing formatting argument");
							} else {
								const {
									segments += 1;
									single_spec = 0;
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
								const {
									segments += 1;
									single_spec = s[i + 1];
									arg_i += 1;
									i += 2;
									start = i + 1;
								}
							}
						} else if i + 3 < s.len && s[i + 1] == 'c' && s[i + 2] == 's'
							&& s[i + 3] == '}' {
							const if arg_i >= @of.len(...) {
								@diag.err("E_FMT_ARGS", "missing formatting argument");
							} else {
								const {
									segments += 1;
									single_spec = 's';
									arg_i += 1;
									i += 3;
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
						const {
							segments += 1;
							lit_end = s.len;
							unescaped_len += s.len - start;
						}
					}
					const if arg_i != @of.len(...) {
						@diag.err("E_FMT_ARGS", "too many formatting arguments");
					}
					const if @of.len(...) == 0 && unescaped_len == s.len {
						let _ = std.io.all.write(fd, s);
					} else if @of.len(...) == 0 && segments == 1 {
						let _ = std.io.all.write(fd, s[0..lit_end]);
					} else if @of.len(...) == 0 {
						const let buf [s.len]u8 = std.io.emit.unescape_array<s.len>(s);
						let _ = std.io.all.write(fd, buf[0..unescaped_len]);
					} else if segments == 1 && @of.len(...) == 1 {
						let _ = std.io.fmt.emit.value(fd, ...[0], single_spec);
					} else {
						let mut output std.io.buffer.SmallWriter<std.io.fd.Descriptor>;
						output.init(fd);
						let _ = std.io.write!(&output, s, ...);
						let _ = output.flush();
					}
				}
			}
		}
	}

	/// Formats to `stderr` when `is_err` is true, otherwise to `stdout`.
	pub macro fd(is_err bool, s []u8, ...) {
		const if @of.len(...) == 0 && s.len == 0 {
			// Nothing to emit.
		} else if s.len == 0 {
			@diag.err("E_FMT_ARGS", "too many formatting arguments");
		} else {
			let mut fd = if is_err { std.io.fd.err() } else { std.io.fd.out() };
			std.io.emit.buffered!(&fd, s, ...);
		}
	}
}

/// Formats to stdout.
pub macro print(s []u8, ...) {
	std.io.emit.fd!(false, s, ...);
}

/// Formats to stderr.
pub macro eprint(s []u8, ...) {
	std.io.emit.fd!(true, s, ...);
}
