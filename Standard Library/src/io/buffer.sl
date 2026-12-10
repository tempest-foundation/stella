mod std.io.buffer;
import "./io.sl";
import "std/err.sl";
import "std/err/option.sl";

/// Storage capacity used by the buffered writer.
pub export const let CAPACITY usize = 4096;

mod buffered {
	pub fn flush<W std.io.Writer>(
		buf []mut u8,
		length *mut usize,
		destination *mut W,
		error *mut std.err.Code
	) std.err.Code {
		if *error != .Success {
			return *error;
		}
		if *length == 0 {
			return .Success;
		}
		*error = std.io.all.write(destination, buf[0..*length]);
		*length = 0;
		*error
	}

	pub fn write<W std.io.Writer>(
		buf []mut u8,
		length *mut usize,
		destination *mut W,
		error *mut std.err.Code,
		source []u8
	) std.err.Result<usize, std.err.Code> {
		if *error != .Success {
			return .Err(*error);
		}
		let mut offset usize = 0;
		let capacity = buf.len;
		for offset < source.len {
			if *length == capacity {
				let _ = flush(buf, length, destination, error);
				if *error != .Success {
					return .Err(*error);
				}
			}
			// Bypass the array for a large write when there are no pending bytes.
			if *length == 0 && source.len - offset >= capacity {
				for offset < source.len {
					let mut count usize = 0;
					let mut write_err std.err.Code = .Success;
					match destination.write(source[offset..source.len]) {
						.Ok(n) => count = n,
						.Err(e) => write_err = e
					}
					if write_err == .InterruptedSystemCall {
						continue;
					}
					if write_err != .Success {
						*error = write_err;
						return .Err(write_err);
					}
					if count > source.len - offset || count == 0 {
						*error = .InputOutputError;
						return .Err(*error);
					}
					offset += count;
				}
				return .Ok(offset);
			}
			let available = capacity - *length;
			let remaining = source.len - offset;
			let chunk usize = if remaining < available { remaining } else { available };
			for let mut i usize = 0; i < chunk; i += 1 {
				buf[*length + i] = source[offset + i];
			}
			*length += chunk;
			offset += chunk;
		}
		.Ok(offset)
	}
}

/// Caller-owned buffering around a borrowed writer. Error remains sticky until init.
pub struct Writer<W std.io.Writer> {
	data [4096]u8,
	length usize,
	destination *mut W,
	/// Sticky writer error, cleared when the buffer is initialized.
	pub error std.err.Code
}

/// Compact caller-owned stack buffer (256 bytes) for short-lived formatted writes.
pub struct SmallWriter<W std.io.Writer> {
	data [256]u8,
	length usize,
	destination *mut W,
	/// Sticky writer error, cleared when the buffer is initialized.
	pub error std.err.Code
}

impl<W std.io.Writer> Writer<W> {
	/// Initializes the buffered writer and records an invalid destination as an error.
	pub fn init(output *mut Self, destination *mut W) {
		output.length = 0;
		output.destination = destination;
		output.error = .Success;
	}

	/// Flushes pending bytes, preserving the underlying writer's error.
	pub fn flush(output *mut Self) std.err.Code {
		buffered.flush(output.data[..], &output.length, output.destination, &output.error)
	}
}

impl<W std.io.Writer> std.io.Writer for Writer<W> {
	/// Buffers source bytes and returns how many bytes were accepted or an error.
	pub fn write(self *mut Self, source []u8) std.err.Result<usize, std.err.Code> {
		buffered.write(
			self.data[..],
			&self.length,
			self.destination,
			&self.error,
			source
		)
	}
}

impl<W std.io.Writer> SmallWriter<W> {
	/// Initializes the compact buffered writer.
	pub fn init(output *mut Self, destination *mut W) {
		output.length = 0;
		output.destination = destination;
		output.error = .Success;
	}

	/// Flushes pending bytes, preserving the underlying writer's error.
	pub fn flush(output *mut Self) std.err.Code {
		buffered.flush(output.data[..], &output.length, output.destination, &output.error)
	}
}

impl<W std.io.Writer> std.io.Writer for SmallWriter<W> {
	/// Buffers source bytes and returns how many bytes were accepted or an error.
	pub fn write(self *mut Self, source []u8) std.err.Result<usize, std.err.Code> {
		buffered.write(
			self.data[..],
			&self.length,
			self.destination,
			&self.error,
			source
		)
	}
}

mod read_buffered {
	pub fn fill<R std.io.Reader>(
		buf []mut u8,
		pos *mut usize,
		length *mut usize,
		source *mut R,
		error *mut std.err.Code
	) std.err.Result<usize, std.err.Code> {
		if *error != .Success {
			return .Err(*error);
		}
		*pos = 0;
		*length = 0;
		for {
			let mut count usize = 0;
			let mut read_err std.err.Code = .Success;
			match source.read(buf) {
				.Ok(n) => count = n,
				.Err(e) => read_err = e
			}
			if read_err == .InterruptedSystemCall {
				continue;
			}
			if read_err != .Success {
				*error = read_err;
				return .Err(read_err);
			}
			if count > buf.len {
				*error = .InputOutputError;
				return .Err(.InputOutputError);
			}
			*length = count;
			return .Ok(count);
		}
	}

	pub fn read<R std.io.Reader>(
		buf []mut u8,
		pos *mut usize,
		length *mut usize,
		source *mut R,
		error *mut std.err.Code,
		dest []mut u8
	) std.err.Result<usize, std.err.Code> {
		if *error != .Success {
			return .Err(*error);
		}
		if dest.len == 0 {
			return .Ok(0);
		}
		if *pos < *length {
			let available = *length - *pos;
			let chunk usize = if dest.len < available { dest.len } else { available };
			for let mut i usize = 0; i < chunk; i += 1 {
				dest[i] = buf[*pos + i];
			}
			*pos += chunk;
			return .Ok(chunk);
		}
		if dest.len >= buf.len {
			for {
				let mut count usize = 0;
				let mut read_err std.err.Code = .Success;
				match source.read(dest) {
					.Ok(n) => count = n,
					.Err(e) => read_err = e
				}
				if read_err == .InterruptedSystemCall {
					continue;
				}
				if read_err != .Success {
					*error = read_err;
					return .Err(read_err);
				}
				if count > dest.len {
					*error = .InputOutputError;
					return .Err(.InputOutputError);
				}
				return .Ok(count);
			}
		}
		let filled = std.err.try!(fill(buf, pos, length, source, error));
		if filled == 0 {
			return .Ok(0);
		}
		let chunk usize = if dest.len < filled { dest.len } else { filled };
		for let mut i usize = 0; i < chunk; i += 1 {
			dest[i] = buf[i];
		}
		*pos = chunk;
		.Ok(chunk)
	}

	pub mod byte {
		pub fn peek<R std.io.Reader>(
			buf []mut u8,
			pos *mut usize,
			length *mut usize,
			source *mut R,
			error *mut std.err.Code
		) std.err.Result<std.err.Option<u8>, std.err.Code> {
			if *pos == *length {
				let filled = std.err.try!(fill(buf, pos, length, source, error));
				if filled == 0 {
					return .Ok(.None);
				}
			}
			.Ok(.Some(buf[*pos]))
		}

		pub fn read<R std.io.Reader>(
			buf []mut u8,
			pos *mut usize,
			length *mut usize,
			source *mut R,
			error *mut std.err.Code
		) std.err.Result<std.err.Option<u8>, std.err.Code> {
			if *pos == *length {
				let filled = std.err.try!(fill(buf, pos, length, source, error));
				if filled == 0 {
					return .Ok(.None);
				}
			}
			let b = buf[*pos];
			*pos += 1;
			.Ok(.Some(b))
		}
	}

	pub mod delimited {
		pub fn until<R std.io.Reader>(
			buf []mut u8,
			pos *mut usize,
			length *mut usize,
			source *mut R,
			error *mut std.err.Code,
			delim u8,
			out []mut u8
		) std.err.Result<std.err.Option<usize>, std.err.Code> {
			let mut written usize = 0;
			let mut any_read bool = false;
			for {
				match std.err.try!(byte.read(buf, pos, length, source, error)) {
					.None => {
						if !any_read {
							return .Ok(.None);
						}
						return .Ok(.Some(written));
					}
					.Some(b) => {
						any_read = true;
						if b == delim {
							return .Ok(.Some(written));
						}
						if written == out.len {
							*error = .BufferTooSmall;
							return .Err(.BufferTooSmall);
						}
						out[written] = b;
						written += 1;
					}
				}
			}
		}

		pub fn line<R std.io.Reader>(
			buf []mut u8,
			pos *mut usize,
			length *mut usize,
			source *mut R,
			error *mut std.err.Code,
			out []mut u8
		) std.err.Result<std.err.Option<usize>, std.err.Code> {
			match std.err.try!(until(buf, pos, length, source, error, '\n', out)) {
				.None => .Ok(.None),
				.Some(mut n) => {
					if n > 0 && out[n - 1] == '\r' {
						n -= 1;
					}
					.Ok(.Some(n))
				}
			}
		}
	}
}

/// Caller-owned 4096-byte buffered reader around a borrowed `Reader`.
pub struct Reader<R std.io.Reader> {
	data [4096]u8,
	pos usize,
	length usize,
	source *mut R,
	/// Sticky reader error, cleared when the buffer is initialized.
	pub error std.err.Code
}

/// Compact caller-owned 256-byte buffered reader around a borrowed `Reader`.
pub struct SmallReader<R std.io.Reader> {
	data [256]u8,
	pos usize,
	length usize,
	source *mut R,
	/// Sticky reader error, cleared when the buffer is initialized.
	pub error std.err.Code
}

impl<R std.io.Reader> Reader<R> {
	/// Initializes the buffered reader with `source`.
	pub fn init(input *mut Self, source *mut R) {
		input.pos = 0;
		input.length = 0;
		input.source = source;
		input.error = .Success;
	}

	/// Returns the next byte without consuming it, or `.None` on EOF.
	pub fn peek_byte(self *mut Self) std.err.Result<std.err.Option<u8>, std.err.Code> {
		read_buffered.byte.peek(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error
		)
	}

	/// Reads and consumes a single byte, or returns `.None` on EOF.
	pub fn read_byte(self *mut Self) std.err.Result<std.err.Option<u8>, std.err.Code> {
		read_buffered.byte.read(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error
		)
	}

	/// Reads bytes up to `delim` (consuming `delim`) into `out`, or `.None` at EOF.
	pub fn read_until(
		self *mut Self,
		delim u8,
		out []mut u8
	) std.err.Result<std.err.Option<usize>, std.err.Code> {
		read_buffered.delimited.until(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error,
			delim,
			out
		)
	}

	/// Reads a line (stripping trailing `\n` or `\r\n`) into `out`, or `.None` at EOF.
	pub fn read_line(
		self *mut Self,
		out []mut u8
	) std.err.Result<std.err.Option<usize>, std.err.Code> {
		read_buffered.delimited.line(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error,
			out
		)
	}
}

impl<R std.io.Reader> std.io.Reader for Reader<R> {
	/// Reads buffered or underlying bytes into `buffer`.
	pub fn read(self *mut Self, buffer []mut u8) std.err.Result<usize, std.err.Code> {
		read_buffered.read(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error,
			buffer
		)
	}
}

impl<R std.io.Reader> SmallReader<R> {
	/// Initializes the compact buffered reader with `source`.
	pub fn init(input *mut Self, source *mut R) {
		input.pos = 0;
		input.length = 0;
		input.source = source;
		input.error = .Success;
	}

	/// Returns the next byte without consuming it, or `.None` on EOF.
	pub fn peek_byte(self *mut Self) std.err.Result<std.err.Option<u8>, std.err.Code> {
		read_buffered.byte.peek(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error
		)
	}

	/// Reads and consumes a single byte, or returns `.None` on EOF.
	pub fn read_byte(self *mut Self) std.err.Result<std.err.Option<u8>, std.err.Code> {
		read_buffered.byte.read(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error
		)
	}

	/// Reads bytes up to `delim` (consuming `delim`) into `out`, or `.None` at EOF.
	pub fn read_until(
		self *mut Self,
		delim u8,
		out []mut u8
	) std.err.Result<std.err.Option<usize>, std.err.Code> {
		read_buffered.delimited.until(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error,
			delim,
			out
		)
	}

	/// Reads a line (stripping trailing `\n` or `\r\n`) into `out`, or `.None` at EOF.
	pub fn read_line(
		self *mut Self,
		out []mut u8
	) std.err.Result<std.err.Option<usize>, std.err.Code> {
		read_buffered.delimited.line(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error,
			out
		)
	}
}

impl<R std.io.Reader> std.io.Reader for SmallReader<R> {
	/// Reads buffered or underlying bytes into `buffer`.
	pub fn read(self *mut Self, buffer []mut u8) std.err.Result<usize, std.err.Code> {
		read_buffered.read(
			self.data[..],
			&self.pos,
			&self.length,
			self.source,
			&self.error,
			buffer
		)
	}
}
