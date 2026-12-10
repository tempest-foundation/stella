mod std.arch.fs;
import "std/io/fs.sl";

/// Contains portable flags for opening files.
pub mod file {
	/// Mask selecting the access mode bits in a portable open flag value.
	pub export const let ACCESS_MASK u32 = 3;
	/// Portable flag value selecting write-only access.
	pub export const let WRITE u32 = 2;
	/// Portable flag value selecting both read and write access.
	pub export const let READ_WRITE u32 = 3;
	/// Portable flag that creates the file if it does not exist.
	pub export const let CREATE u32 = 4;
	/// Portable flag that fails if creation finds an existing file.
	pub export const let EXCLUSIVE u32 = 8;
	/// Portable flag that truncates an opened file.
	pub export const let TRUNCATE u32 = 16;
	/// Portable flag that appends writes to the end of a file.
	pub export const let APPEND u32 = 32;
	/// Portable flag that prevents following a symbolic link.
	pub export const let NO_FOLLOW u32 = 64;
}

/// Contains constants used by filesystem path operations.
pub mod path {
	/// Flag that makes path metadata calls inspect the link itself.
	pub export const let SYMLINK_NO_FOLLOW u32 = 256;
	/// Capacity reserved for retrieving the current directory path.
	pub export const let CURRENT_DIRECTORY usize = 4096;
}

/// Contains origins used when changing a file position.
pub mod seek_constants {
	/// Seek origin at the start of the file.
	pub export const let SET u32 = 0;
	/// Seek origin at the current file position.
	pub export const let CURRENT u32 = 1;
}

/// Contains byte offsets for fields in the Linux file status record.
pub mod stat_layout {
	/// Byte offset of the link count in the Linux file status record.
	pub export const let LINKS usize = 16;
	/// Byte offset of the file type and permissions in the Linux status record.
	pub export const let MODE usize = 24;
	/// Byte offset of the file size in the Linux status record.
	pub export const let SIZE usize = 48;
	/// Byte offsets of the access time fields in the Linux status record.
	pub mod accessed {
		/// Byte offset of the access time seconds in the Linux status record.
		pub export const let SECONDS usize = 72;
		/// Byte offset of the access time nanoseconds in the Linux status record.
		pub export const let NANOSECONDS usize = 80;
	}
	/// Byte offsets of the modification time fields in the Linux status record.
	pub mod modified {
		/// Byte offset of the modification time seconds in the Linux status record.
		pub export const let SECONDS usize = 88;
		/// Byte offset of the modification time nanoseconds in the Linux status record.
		pub export const let NANOSECONDS usize = 96;
	}
}

/// Contains byte offsets and sizes for Linux directory records.
pub mod directory {
	/// Byte offset of the next directory position in a Linux record.
	pub export const let FILE usize = 8;
	/// Byte offsets and minimum sizes for Linux directory entry records.
	pub mod length {
		/// Byte offset of the record length in a Linux directory entry.
		pub export const let RECORD usize = 16;
		/// Minimum byte size of a Linux directory entry record.
		pub export const let MINIMUM usize = 20;
	}
	/// Byte offset of the entry type in a Linux directory record.
	pub export const let TYPE usize = 18;
	/// Byte offset of the entry name in a Linux directory record.
	pub export const let NAME usize = 19;
	/// Capacity used to read Linux directory entry records.
	pub export const let BUFFER_SIZE usize = 280;
}

/// Contains Linux flags passed to file-opening syscalls.
pub mod native {
	/// Linux flag that opens a file for reading.
	pub export const let READ u32 = 0;
	/// Linux flag that opens a file for writing.
	pub export const let WRITE u32 = 1;
	/// Linux flag that opens a file for reading and writing.
	pub export const let READ_WRITE u32 = 2;
	/// Linux flag that creates a file if it does not exist.
	pub export const let CREATE u32 = 64;
	/// Linux flag that fails if creation finds an existing file.
	pub export const let EXCLUSIVE u32 = 128;
	/// Linux flag that truncates an opened file.
	pub export const let TRUNCATE u32 = 512;
	/// Linux flag that appends writes to the end of a file.
	pub export const let APPEND u32 = 1024;
	/// Linux flag that requires the path to name a directory.
	pub export const let DIRECTORY u32 = 65536;
	/// Linux flag that prevents following a symbolic link.
	pub export const let NO_FOLLOW u32 = 131072;
}

/// Contains flags and error values used when removing filesystem entries.
pub mod unlink {
	/// Flag passed to unlinkat when removing a directory.
	pub export const let DIRECTORY u32 = 512;
	/// Linux error value returned when unlinkat is given a directory without its flag.
	pub export const let IS_DIRECTORY isize = -21;
}

/// Contains Linux file type and permission masks.
pub mod mode {
	/// Masks for file type and permission bits in Linux mode metadata.
	pub mod mask {
		/// Mask for file type bits in Linux mode metadata.
		pub export const let TYPE u32 = 61440;
		/// Mask for permission bits in Linux mode metadata.
		pub export const let PERMISSIONS u32 = 4095;
	}
	/// Linux mode bits identifying a regular file.
	pub export const let REGULAR u32 = 32768;
	/// Linux mode bits identifying a directory.
	pub export const let DIRECTORY u32 = 16384;
	/// Linux mode bits identifying a symbolic link.
	pub export const let SYMBOLIC_LINK u32 = 40960;
	/// Linux mode bits identifying character and block devices.
	pub mod device {
		/// Linux mode bits identifying a character device.
		pub export const let CHARACTER u32 = 8192;
		/// Linux mode bits identifying a block device.
		pub export const let BLOCK u32 = 24576;
	}
	/// Linux mode bits identifying a FIFO.
	pub export const let FIFO u32 = 4096;
	/// Linux mode bits identifying a socket.
	pub export const let SOCKET u32 = 49152;
}

/// Contains Linux directory entry type codes.
pub mod directory_type {
	/// Linux directory entry code for a regular file.
	pub export const let REGULAR u8 = 8;
	/// Linux directory entry code for a directory.
	pub export const let DIRECTORY u8 = 4;
	/// Linux directory entry code for a symbolic link.
	pub export const let SYMBOLIC_LINK u8 = 10;
	/// Linux directory entry codes for character and block devices.
	pub mod device {
		/// Linux directory entry code for a character device.
		pub export const let CHARACTER u8 = 2;
		/// Linux directory entry code for a block device.
		pub export const let BLOCK u8 = 6;
	}
	/// Linux directory entry code for a FIFO.
	pub export const let FIFO u8 = 1;
	/// Linux directory entry code for a socket.
	pub export const let SOCKET u8 = 12;
}

/// Converts Linux file type codes to portable filesystem kinds.
pub mod kind {
	/// Converts Linux mode bits to a portable filesystem kind.
	pub export fn from_mode(mode u32) std.io.fs.Kind {
		let kind u32 = mode & std.arch.fs.mode.mask.TYPE;
		if kind == std.arch.fs.mode.REGULAR {
			return .Regular;
		}
		if kind == std.arch.fs.mode.DIRECTORY {
			return .Directory;
		}
		if kind == std.arch.fs.mode.SYMBOLIC_LINK {
			return .SymbolicLink;
		}
		if kind == std.arch.fs.mode.device.CHARACTER {
			return .CharacterDevice;
		}
		if kind == std.arch.fs.mode.device.BLOCK {
			return .BlockDevice;
		}
		if kind == std.arch.fs.mode.FIFO {
			return .Fifo;
		}
		if kind == std.arch.fs.mode.SOCKET {
			return .Socket;
		}
		.Unknown
	}

	/// Converts a Linux directory entry code to a portable kind.
	pub export fn from_directory_type(kind u8) std.io.fs.Kind {
		if kind == std.arch.fs.directory_type.REGULAR {
			return .Regular;
		}
		if kind == std.arch.fs.directory_type.DIRECTORY {
			return .Directory;
		}
		if kind == std.arch.fs.directory_type.SYMBOLIC_LINK {
			return .SymbolicLink;
		}
		if kind == std.arch.fs.directory_type.device.CHARACTER {
			return .CharacterDevice;
		}
		if kind == std.arch.fs.directory_type.device.BLOCK {
			return .BlockDevice;
		}
		if kind == std.arch.fs.directory_type.FIFO {
			return .Fifo;
		}
		if kind == std.arch.fs.directory_type.SOCKET {
			return .Socket;
		}
		.Unknown
	}
}

/// Reads an unsigned little-endian integer from a byte record.
pub fn read_integer<T u>(raw [*]u8, offset usize) T {
	let mut value T = 0;
	let width = @of.size(T);
	for let mut i usize = 0; i < width; i += 1 {
		value = value | ((raw[offset + i] cast T) << ((i * 8) cast T));
	}
	value
}

/// Combines a seconds value and nanoseconds into one timestamp.
pub export fn timestamp_nanoseconds(seconds i64, nanoseconds u64) u64 {
	if seconds < 0 {
		return 0;
	}
	let max_value = (0 cast u64) -% 1;
	let billion u64 = 1000000000;
	if (seconds cast u64) > (max_value - nanoseconds) / billion {
		return max_value;
	}
	(seconds cast u64) * billion + nanoseconds
}

/// Populates portable filesystem metadata from a Linux status record.
pub export fn fill_info(raw [*]u8, info *mut std.io.fs.Info) {
	// Linux fstat exposes ctime but not portable creation/birth time here;
	// CreatedNs is therefore zero and omitted from Available.
	let mode = read_integer<u32>(raw, std.arch.fs.stat_layout.MODE);
	let modified_seconds i64 = read_integer<u64>(
		raw,
		std.arch.fs.stat_layout.modified.SECONDS
	) cast i64;
	let accessed_seconds i64 = read_integer<u64>(
		raw,
		std.arch.fs.stat_layout.accessed.SECONDS
	) cast i64;
	let modified_ns u64 = read_integer<u32>(
		raw,
		std.arch.fs.stat_layout.modified.NANOSECONDS
	) cast u64;
	let accessed_ns u64 = read_integer<u32>(
		raw,
		std.arch.fs.stat_layout.accessed.NANOSECONDS
	) cast u64;
	info.kind = std.arch.fs.kind.from_mode(mode);
	info.available = (std.io.fs.InfoFields.Size cast u32)
		| (std.io.fs.InfoFields.Permissions cast u32)
		| (std.io.fs.InfoFields.ModifiedNs cast u32)
		| (std.io.fs.InfoFields.AccessedNs cast u32)
		| (std.io.fs.InfoFields.Links cast u32);
	info.size = read_integer<u64>(raw, std.arch.fs.stat_layout.SIZE);
	info.permissions = mode
		& std.arch.fs.mode.mask.PERMISSIONS;
	info.modified_ns = timestamp_nanoseconds(modified_seconds, modified_ns);
	info.accessed_ns = timestamp_nanoseconds(accessed_seconds, accessed_ns);
	info.created_ns = 0;
	let links = read_integer<u64>(raw, std.arch.fs.stat_layout.LINKS);
	let max_links = (0 cast u32) -% 1;
	info.links = if links > (max_links cast u64) { max_links } else { links cast u32 };
}
