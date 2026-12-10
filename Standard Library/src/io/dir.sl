mod std.io.dir;
import "./fs.sl";
import "std/arch/fs.sl";
import "std/arch/io.sl";
import "std/err.sl";
import "std/io/io.sl";

/// An open directory and its owned native handle.
$!diag.discard("close or pass owned Directory handle")
pub struct Directory {
	/// Native directory handle owned by this value; a negative value marks it closed.
	pub handle isize
}

/// A directory entry returned by `next`.
pub struct Entry {
	/// Kind of the directory entry returned by `next`.
	pub kind std.io.fs.Kind,
	/// Length excluding NUL on success, or required capacity including NUL on retry.
	pub name_length usize
}

const let CLOSED_HANDLE isize = -1;

fn valid_directory(directory *Directory) bool {
	directory.handle >= 0
}

/// Opens a directory at `path` and returns its handle or an error.
pub export fn open(path [*]u8) std.err.Result<Directory, std.err.Code> {
	let handle = std.err.try!(std.arch.fs.dir.open(path));
	.Ok(.{ handle = handle })
}

/// Reads the next directory entry into the caller-provided buffers.
pub export fn next(
	directory *Directory,
	name_buffer [*]mut u8,
	name_capacity usize,
	entry_out *mut Entry
) std.err.Code {
	if !valid_directory(directory) {
		return .BadFileDescriptor;
	}
	std.arch.fs.dir.next(
		directory.handle,
		name_buffer,
		name_capacity,
		&entry_out.kind,
		&entry_out.name_length
	)
}

impl std.io.Closer for Directory {
	/// Closes an open directory.
	pub export fn close(self *mut Self) std.err.Code {
		if !valid_directory(self) {
			return .BadFileDescriptor;
		}
		let code = std.arch.io.close(self.handle);
		if code == .Success || code == .InterruptedSystemCall {
			self.handle = CLOSED_HANDLE;
		}
		code
	}
}

/// Creates a directory with the requested permissions.
pub export fn create(path [*]u8, permissions u32) std.err.Code {
	std.arch.fs.dir.create(path, permissions)
}

/// Removes a file or directory at `path`.
pub export fn remove(path [*]u8) std.err.Code {
	std.arch.fs.remove(path)
}

/// Retrieves metadata for a path, optionally following symbolic links.
pub export fn stat(path [*]u8, follow_links bool) std.err.Result<std.io.fs.Info, std.err.Code> {
	std.arch.fs.stat_path(path, follow_links)
}

/// Renames a filesystem entry.
pub export fn rename(old_path [*]u8, new_path [*]u8) std.err.Code {
	std.arch.fs.rename(old_path, new_path)
}
