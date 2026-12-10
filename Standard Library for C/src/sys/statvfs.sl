mod sys.statvfs;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let STATFS u64 = 137;
	pub const let FSTATFS u64 = 138;
}

const let EFAULT types.int = 14;

$mem.repr(c)
struct LinuxStatfs {
	f_type i64,
	f_bsize i64,
	f_blocks u64,
	f_bfree u64,
	f_bavail u64,
	f_files u64,
	f_ffree u64,
	f_fsid [2]types.int,
	f_namelen i64,
	f_frsize i64,
	f_flags i64,
	f_spare [4]i64
}

$mem.repr(c)
struct Statvfs {
	f_bsize types.ulong,
	f_frsize types.ulong,
	f_blocks types.ulong,
	f_bfree types.ulong,
	f_bavail types.ulong,
	f_files types.ulong,
	f_ffree types.ulong,
	f_favail types.ulong,
	f_fsid types.ulong,
	f_flag types.ulong,
	f_namemax types.ulong,
	spare [6]types.int
}

fn fill_statvfs(src *LinuxStatfs, dst *mut Statvfs) {
	dst.f_bsize = src.f_bsize cast _;
	dst.f_frsize = if src.f_frsize != 0 { src.f_frsize cast _ } else { src.f_bsize cast _ };
	dst.f_blocks = src.f_blocks cast _;
	dst.f_bfree = src.f_bfree cast _;
	dst.f_bavail = src.f_bavail cast _;
	dst.f_files = src.f_files cast _;
	dst.f_ffree = src.f_ffree cast _;
	dst.f_favail = src.f_ffree cast _;
	dst.f_fsid = (src.f_fsid[0] cast u32) cast _;
	dst.f_flag = src.f_flags cast _;
	dst.f_namemax = src.f_namelen cast _;
}

/// Retrieves filesystem statistics for `path`.
$[fn.abi(c), link.name]
export fn statvfs(path ?[*]u8, buf ?*mut Statvfs) types.int {
	if path == null || buf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut kfs LinuxStatfs = .{
		f_type = 0, f_bsize = 0, f_blocks = 0, f_bfree = 0, f_bavail = 0,
		f_files = 0, f_ffree = 0, f_fsid = [0, 0], f_namelen = 0,
		f_frsize = 0, f_flags = 0, f_spare = [0, 0, 0, 0]
	};
	let r = sys.linux.ret.signed(
		sys.linux.syscall2(nr.STATFS, (path cast [*]u8) cast u64, (&kfs) cast u64)
	);
	if r < 0 { return -1; }
	fill_statvfs(&kfs, buf cast *mut Statvfs);
	0
}

/// Retrieves filesystem statistics for open descriptor `fd`.
$[fn.abi(c), link.name]
export fn fstatvfs(fd types.int, buf ?*mut Statvfs) types.int {
	if buf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut kfs LinuxStatfs = .{
		f_type = 0, f_bsize = 0, f_blocks = 0, f_bfree = 0, f_bavail = 0,
		f_files = 0, f_ffree = 0, f_fsid = [0, 0], f_namelen = 0,
		f_frsize = 0, f_flags = 0, f_spare = [0, 0, 0, 0]
	};
	let r = sys.linux.ret.signed(sys.linux.syscall2(nr.FSTATFS, fd cast u64, (&kfs) cast u64));
	if r < 0 { return -1; }
	fill_statvfs(&kfs, buf cast *mut Statvfs);
	0
}
