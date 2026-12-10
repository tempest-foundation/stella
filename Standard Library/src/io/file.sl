mod std.io.file;
import "./fs.sl";
import "std/arch/fs.sl";
import "std/arch/io.sl";
import "std/err.sl";
import "std/io/io.sl";

/// An open file and its owned native handle.
$!diag.discard("close or pass owned File handle")
pub struct File {
	/// Native file handle owned by this value; a negative value marks it closed.
	pub handle isize
}

/// Options controlling file access and creation.
pub enum OpenFlags u32 {
	Read = 1,
	Write = 2,
	ReadWrite = 3,
	Create = 4,
	Exclusive = 8,
	Truncate = 16,
	Append = 32,
	NoFollow = 64
}

const let CLOSED_HANDLE isize = -1;

fn valid_file(file *File) bool {
	file.handle >= 0
}

/// Opens or creates a file according to `flags`.
pub export fn open(
	path [*]u8,
	flags OpenFlags,
	permissions u32 = 0o644
) std.err.Result<File, std.err.Code> {
	let raw u32 = flags cast _;
	if (raw & 127) != raw || (raw & 3) == 0 {
		return .Err(.InvalidArgument);
	}
	if ((raw & (OpenFlags.Exclusive cast u32)) != 0
		&& (raw & (OpenFlags.Create cast u32)) == 0) {
		return .Err(.InvalidArgument);
	}
	if ((raw & (OpenFlags.Truncate cast u32)) != 0
		&& (raw & (OpenFlags.Write cast u32)) == 0) {
		return .Err(.InvalidArgument);
	}
	if ((raw & (OpenFlags.Append cast u32)) != 0
		&& (raw & (OpenFlags.Write cast u32)) == 0) {
		return .Err(.InvalidArgument);
	}
	let handle = std.err.try!(std.arch.fs.open(path, raw, permissions));
	.Ok(.{ handle = handle })
}

impl std.io.Reader for File {
	/// Reads up to `buffer.len` bytes and returns the byte count or an error.
	pub export fn read(self *mut Self, buffer []mut u8) std.err.Result<usize, std.err.Code> {
		if !valid_file(self) {
			return .Err(.BadFileDescriptor);
		}
		if buffer.len == 0 {
			return .Ok(0);
		}
		let count = std.err.try!(std.arch.io.read(self.handle, buffer.ptr, buffer.len));
		if count > buffer.len {
			return .Err(.InputOutputError);
		}
		.Ok(count)
	}
}

impl std.io.Writer for File {
	/// Writes up to `buffer.len` bytes and returns the byte count or an error.
	pub export fn write(self *mut Self, buffer []u8) std.err.Result<usize, std.err.Code> {
		if !valid_file(self) {
			return .Err(.BadFileDescriptor);
		}
		if buffer.len == 0 {
			return .Ok(0);
		}
		let count = std.err.try!(std.arch.io.write(self.handle, buffer.ptr, buffer.len));
		if count > buffer.len {
			return .Err(.InputOutputError);
		}
		.Ok(count)
	}
}

impl std.io.Seeker for File {
	/// Moves the file position and returns the resulting position or an error.
	pub export fn seek(
		self *Self,
		offset i64,
		whence std.io.SeekWhence
	) std.err.Result<u64, std.err.Code> {
		if !valid_file(self) {
			return .Err(.BadFileDescriptor);
		}
		if whence cast u8 > std.io.SeekWhence.End cast u8 {
			return .Err(.InvalidArgument);
		}
		std.arch.fs.seek(self.handle, offset, whence cast _)
	}
}

impl std.io.Sync for File {
	/// Flushes pending file data to the underlying filesystem.
	pub export fn sync(self *Self) std.err.Code {
		if !valid_file(self) {
			return .BadFileDescriptor;
		}
		std.arch.fs.sync(self.handle)
	}
}

impl std.io.Closer for File {
	/// Closes an open file.
	pub export fn close(self *mut Self) std.err.Code {
		if !valid_file(self) {
			return .BadFileDescriptor;
		}
		let code = std.arch.io.close(self.handle);
		if code == .Success || code == .InterruptedSystemCall {
			self.handle = CLOSED_HANDLE;
		}
		code
	}
}

/// Retrieves metadata for an open file.
pub export fn stat(file *File) std.err.Result<std.io.fs.Info, std.err.Code> {
	if !valid_file(file) {
		return .Err(.BadFileDescriptor);
	}
	std.arch.fs.stat(file.handle)
}
