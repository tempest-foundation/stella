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
