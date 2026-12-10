mod sys.ioctl;
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let IOCTL u64 = 16;
}

/// Performs device-specific I/O control operation `request` on file descriptor `fd`.
$[fn.abi(c), link.name]
export fn ioctl(fd types.int, request types.ulong, ...) types.int {
	let mut ap @va.list;
	@va.start(ap);
	let arg = @va.arg(ap, u64);
	@va.end(ap);
	sys.linux.ret.signed(sys.linux.syscall3(nr.IOCTL, fd cast u64, request cast u64, arg))
}
