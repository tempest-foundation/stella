mod std.os.io;
import "./errno.sl";
import "std/err.sl";
import "std/os/sys/syscall.sl";

const let O_CLOEXEC u32 = 0x80000;

/// Linux `ioctl` request code for terminal attributes (`TCGETS`).
pub export const let TCGETS usize = 0x5401;

/// Closes a file descriptor.
///
/// On Linux, `close(2)` always releases the descriptor even if it returns `EINTR`,
/// so `EINTR` is treated as `.Success`.
pub export fn close(handle isize) std.err.Code {
	let raw = std.os.sys.syscall.call1(std.os.sys.syscall.nr.CLOSE, handle cast usize);
	if std.os.errno.is_interrupted(raw) {
		return .Success;
	}
	std.os.errno.decode(raw)
}

/// Reads up to `capacity` bytes from `handle` into `buffer`, retrying on `EINTR`.
pub export fn read(
	handle isize,
	buffer [*]mut u8,
	capacity usize
) std.err.Result<usize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.READ,
		handle cast usize,
		buffer cast usize,
		capacity
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.READ,
			handle cast usize,
			buffer cast usize,
			capacity
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw)
}

/// Writes up to `length` bytes from `buffer` to `handle`, retrying on `EINTR`.
pub export fn write(
	handle isize,
	buffer [*]u8,
	length usize
) std.err.Result<usize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.WRITE,
		handle cast usize,
		buffer cast usize,
		length
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.WRITE,
			handle cast usize,
			buffer cast usize,
			length
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw)
}

/// Creates a unidirectional pipe with `O_CLOEXEC` and writes `[read_fd, write_fd]` into `fds`.
pub export fn pipe(fds *mut [2]i32) std.err.Code {
	let raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.PIPE2,
		fds cast usize,
		O_CLOEXEC cast usize
	);
	std.os.errno.decode(raw)
}

/// Performs a device-specific `ioctl` request on `handle`, retrying on `EINTR`.
pub export fn ioctl(
	handle isize,
	request usize,
	arg usize
) std.err.Result<usize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.IOCTL,
		handle cast usize,
		request,
		arg
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.IOCTL,
			handle cast usize,
			request,
			arg
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw)
}

/// Fills `buffer[0..length]` with cryptographically secure OS entropy via `getrandom(2)`.
pub export fn getrandom(
	buffer [*]mut u8,
	length usize,
	flags u32
) std.err.Result<usize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.GETRANDOM,
		buffer cast usize,
		length,
		flags cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.GETRANDOM,
			buffer cast usize,
			length,
			flags cast usize
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw)
}
