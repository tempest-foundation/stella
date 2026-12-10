mod sys.uio;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let READV u64 = 19;
	pub const let WRITEV u64 = 20;
}

const let EFAULT types.int = 14;

/// Reads data from `fd` into multiple buffers described by `iov`.
$[fn.abi(c), link.name]
export fn readv(fd types.int, iov ?*opaque, iovcnt types.int) types.ssize_t {
	if iov == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.word(
		sys.linux.syscall3(nr.READV, fd cast u64, (iov cast *opaque) cast u64, iovcnt cast u64)
	) cast _
}

/// Writes data from multiple buffers described by `iov` to `fd`.
$[fn.abi(c), link.name]
export fn writev(fd types.int, iov ?*opaque, iovcnt types.int) types.ssize_t {
	if iov == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.word(
		sys.linux.syscall3(nr.WRITEV, fd cast u64, (iov cast *opaque) cast u64, iovcnt cast u64)
	) cast _
}
