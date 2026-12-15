mod std.io;
import "std/err.sl";

/// Interface for reading bytes into a buffer.
pub trait Reader {
	/// Reads up to `buffer.len` bytes and returns the byte count or an error.
	fn read(self *mut Self, buffer []mut u8) std.err.Result<usize, std.err.Code>;
}

/// Interface for writing bytes from a buffer.
pub trait Writer {
	/// Writes up to `buffer.len` bytes and returns the accepted byte count or an error.
	fn write(self *mut Self, buffer []u8) std.err.Result<usize, std.err.Code>;

	/// Writes a string slice or formatted output through `self`, expanding at compile time.
	pub macro write(self *mut Self, s []u8, ...) std.err.Code {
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
							res = std.io.all.write(self, chunk);
							const {
								wrote_any = 1;
							}
						} else {
							if res == .Success {
								res = std.io.all.write(self, chunk);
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
							res = std.io.all.write(self, chunk);
							const {
								wrote_any = 1;
							}
						} else {
							if res == .Success {
								res = std.io.all.write(self, chunk);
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
								res = std.io.all.write(self, chunk);
								const {
									wrote_any = 1;
								}
							} else {
								if res == .Success {
									res = std.io.all.write(self, chunk);
								}
							}
						}
						const if s[i + 1] == '}' {
							const if arg_i >= @of.len(...) {
								@diag.err("E_FMT_ARGS", "missing formatting argument");
							} else {
								const if wrote_any == 0 {
									res = std.io.fmt.emit.value(self, ...[arg_i], 0);
									const {
										wrote_any = 1;
									}
								} else {
									if res == .Success {
										res = std.io.fmt.emit.value(self, ...[arg_i], 0);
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
									res = std.io.fmt.emit.value(self, ...[arg_i], spec);
									const {
										wrote_any = 1;
									}
								} else {
									if res == .Success {
										res = std.io.fmt.emit.value(self, ...[arg_i], spec);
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
									res = std.io.fmt.emit.value(self, ...[arg_i], 's');
									const {
										wrote_any = 1;
									}
								} else {
									if res == .Success {
										res = std.io.fmt.emit.value(self, ...[arg_i], 's');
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
							res = std.io.all.write(self, tail);
							const {
								wrote_any = 1;
							}
						} else {
							if res == .Success {
								res = std.io.all.write(self, tail);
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
}

/// Origins accepted by `seek`.
pub enum SeekWhence u8 {
	Start,
	Current,
	End
}

/// Interface for seeking within a byte stream.
pub trait Seeker {
	/// Changes the stream position and returns the resulting position or an error.
	fn seek(
		self *Self,
		offset i64,
		whence SeekWhence
	) std.err.Result<u64, std.err.Code>;
}

/// Interface for resources that can be explicitly synchronized to persistent storage.
pub trait Sync {
	/// Flushes buffered data to persistent storage.
	fn sync(self *Self) std.err.Code;
}

/// Interface for resources that must be explicitly closed.
pub trait Closer {
	/// Releases the resource represented by the handle.
	fn close(self *mut Self) std.err.Code;
}

/// Copies all available bytes from any Reader into any Writer using a caller-provided buffer.
pub fn copy<R Reader, W Writer>(
	reader *mut R,
	writer *mut W,
	buffer []mut u8
) std.err.Result<usize, std.err.Code> {
	if buffer.len == 0 {
		return .Err(.InvalidArgument);
	}
	let mut total usize = 0;
	for {
		let mut bytes_read usize = 0;
		let mut read_err std.err.Code = .Success;
		match reader.read(buffer) {
			.Ok(n) => bytes_read = n,
			.Err(e) => read_err = e
		}
		if read_err == .InterruptedSystemCall {
			continue;
		}
		if read_err != .Success {
			return .Err(read_err);
		}
		if bytes_read > buffer.len {
			return .Err(.InputOutputError);
		}
		if bytes_read == 0 {
			return .Ok(total);
		}
		let mut offset usize = 0;
		for offset < bytes_read {
			let mut count usize = 0;
			let mut write_err std.err.Code = .Success;
			match writer.write(buffer[offset..bytes_read]) {
				.Ok(n) => count = n,
				.Err(e) => write_err = e
			}
			if write_err == .InterruptedSystemCall {
				continue;
			}
			if write_err != .Success {
				return .Err(write_err);
			}
			if count > bytes_read - offset || count == 0 {
				return .Err(.InputOutputError);
			}
			offset += count;
			total += count;
		}
	}
}

/// Full-buffer read and write helpers.
pub mod all {
	/// Reads repeatedly from any Reader until the buffer is full or end of file is reached.
	pub fn read<R Reader>(
		reader *mut R,
		buffer []mut u8
	) std.err.Result<usize, std.err.Code> {
		let mut total usize = 0;
		for total < buffer.len {
			let mut count usize = 0;
			let mut read_err std.err.Code = .Success;
			match reader.read(buffer[total..buffer.len]) {
				.Ok(n) => count = n,
				.Err(e) => read_err = e
			}
			if read_err == .InterruptedSystemCall {
				continue;
			}
			if read_err != .Success {
				return .Err(read_err);
			}
			if count > buffer.len - total {
				return .Err(.InputOutputError);
			}
			total += count;
			if count == 0 {
				break;
			}
		}
		.Ok(total)
	}

	/// Writes all requested bytes to any Writer, retrying short writes.
	pub fn write<W Writer>(writer *mut W, buffer []u8) std.err.Code {
		let mut total usize = 0;
		for total < buffer.len {
			let mut count usize = 0;
			let mut write_err std.err.Code = .Success;
			match writer.write(buffer[total..buffer.len]) {
				.Ok(n) => count = n,
				.Err(e) => write_err = e
			}
			if write_err == .InterruptedSystemCall {
				continue;
			}
			if write_err != .Success {
				return write_err;
			}
			if count > buffer.len - total || count == 0 {
				return .InputOutputError;
			}
			total += count;
		}
		.Success
	}
}
