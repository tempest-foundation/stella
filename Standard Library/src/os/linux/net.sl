mod std.os.net;
import "./errno.sl";
import "./io.sl";
import "std/err.sl";
import "std/os/sys/syscall.sl";

const let AF_INET u16 = 2;

const let SOCK_CLOEXEC u32 = 0x80000;

const let MSG_NOSIGNAL u32 = 0x4000;

/// Kernel `struct sockaddr_in` layout on Linux (native-endian `sin_family`).
$[mem.repr(c), mem.layout(16, 2)]
pub struct SockAddrIn {
	pub sin_family u16,
	pub sin_port u16,
	pub sin_addr [4]u8,
	pub sin_zero [8]u8
}

fn htons(v u16) u16 {
	((v & 0x00FF) << 8) | ((v >> 8) & 0x00FF)
}

fn init_addr_in(a u8, b u8, c u8, d u8, port u16) SockAddrIn {
	.{
		sin_family = AF_INET,
		sin_port = htons(port),
		sin_addr = [a, b, c, d],
		sin_zero = [0, 0, 0, 0, 0, 0, 0, 0]
	}
}

fn read_addr_in(
	addr *SockAddrIn,
	len u32,
	a ?*mut u8,
	b ?*mut u8,
	c ?*mut u8,
	d ?*mut u8,
	port ?*mut u16
) {
	if len < 8 || addr.sin_family != AF_INET {
		if a != null {
			*a = 0;
		}
		if b != null {
			*b = 0;
		}
		if c != null {
			*c = 0;
		}
		if d != null {
			*d = 0;
		}
		if port != null {
			*port = 0;
		}
		return;
	}
	if a != null {
		*a = addr.sin_addr[0];
	}
	if b != null {
		*b = addr.sin_addr[1];
	}
	if c != null {
		*c = addr.sin_addr[2];
	}
	if d != null {
		*d = addr.sin_addr[3];
	}
	if port != null {
		*port = htons(addr.sin_port);
	}
}

fn normalize_result(raw usize) isize {
	if !std.os.errno.is_err(raw) {
		return raw cast isize;
	}
	-(std.os.errno.decode(raw) cast isize)
}

/// Creates a Linux socket with `SOCK_CLOEXEC` for the given `domain`, `kind`, and `protocol`.
pub export fn socket_raw(
	domain u32,
	kind u32,
	protocol u32
) std.err.Result<isize, std.err.Code> {
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.SOCKET,
		domain cast usize,
		(kind | SOCK_CLOEXEC) cast usize,
		protocol cast usize
	);
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw cast isize)
}

/// Creates a Linux IPv4 socket with `SOCK_CLOEXEC`.
pub export fn socket(kind u32) isize {
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.SOCKET,
		AF_INET cast usize,
		(kind | SOCK_CLOEXEC) cast usize,
		0
	);
	normalize_result(raw)
}

/// Binds a Linux socket to an IPv4 address and port.
pub export fn bind(sock isize, a u8, b u8, c u8, d u8, port u16) isize {
	let addr = init_addr_in(a, b, c, d, port);
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.BIND,
		sock cast usize,
		(&addr) cast usize,
		@of.size(SockAddrIn)
	);
	normalize_result(raw)
}

/// Binds a Linux socket to a raw `sockaddr` pointer of `addr_len` bytes.
pub export fn bind_raw(sock isize, addr *u8, addr_len u32) std.err.Code {
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.BIND,
		sock cast usize,
		addr cast usize,
		addr_len cast usize
	);
	std.os.errno.decode(raw)
}

/// Marks a Linux socket as listening with queue length `backlog`.
pub export fn listen(sock isize, backlog i32) isize {
	let raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.LISTEN,
		sock cast usize,
		(backlog cast isize) cast usize
	);
	normalize_result(raw)
}

/// Accepts a connection with `SOCK_CLOEXEC`, retrying on `EINTR`.
pub export fn accept4_raw(
	sock isize,
	addr ?*mut u8,
	addr_len ?*mut u32,
	flags u32
) std.err.Result<isize, std.err.Code> {
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.ACCEPT4,
		sock cast usize,
		addr cast usize,
		addr_len cast usize,
		(flags | SOCK_CLOEXEC) cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.ACCEPT4,
			sock cast usize,
			addr cast usize,
			addr_len cast usize,
			(flags | SOCK_CLOEXEC) cast usize
		);
	}
	if std.os.errno.is_err(raw) {
		return .Err(std.os.errno.decode(raw));
	}
	.Ok(raw cast isize)
}

/// Accepts an IPv4 connection with `SOCK_CLOEXEC`, retrying on `EINTR`.
pub export fn accept(
	sock isize,
	a ?*mut u8,
	b ?*mut u8,
	c ?*mut u8,
	d ?*mut u8,
	port ?*mut u16
) isize {
	let want_peer = a != null || b != null || c != null || d != null || port != null;
	if !want_peer {
		let mut raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.ACCEPT4,
			sock cast usize,
			0,
			0,
			SOCK_CLOEXEC cast usize
		);
		for std.os.errno.is_interrupted(raw) {
			raw = std.os.sys.syscall.call4(
				std.os.sys.syscall.nr.ACCEPT4,
				sock cast usize,
				0,
				0,
				SOCK_CLOEXEC cast usize
			);
		}
		return normalize_result(raw);
	}
	let mut addr = init_addr_in(0, 0, 0, 0, 0);
	addr.sin_family = 0;
	let mut len u32 = @of.size(SockAddrIn) cast u32;
	let mut raw = std.os.sys.syscall.call4(
		std.os.sys.syscall.nr.ACCEPT4,
		sock cast usize,
		(&addr) cast usize,
		(&len) cast usize,
		SOCK_CLOEXEC cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		len = @of.size(SockAddrIn) cast u32;
		raw = std.os.sys.syscall.call4(
			std.os.sys.syscall.nr.ACCEPT4,
			sock cast usize,
			(&addr) cast usize,
			(&len) cast usize,
			SOCK_CLOEXEC cast usize
		);
	}
	if !std.os.errno.is_err(raw) {
		read_addr_in(&addr, len, a, b, c, d, port);
	}
	normalize_result(raw)
}

/// Connects a Linux socket to an IPv4 address and port, retrying on `EINTR`.
pub export fn connect(sock isize, a u8, b u8, c u8, d u8, port u16) isize {
	let addr = init_addr_in(a, b, c, d, port);
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.CONNECT,
		sock cast usize,
		(&addr) cast usize,
		@of.size(SockAddrIn)
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.CONNECT,
			sock cast usize,
			(&addr) cast usize,
			@of.size(SockAddrIn)
		);
	}
	normalize_result(raw)
}

/// Connects a Linux socket to a raw `sockaddr` pointer of `addr_len` bytes, retrying on `EINTR`.
pub export fn connect_raw(sock isize, addr *u8, addr_len u32) std.err.Code {
	let mut raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.CONNECT,
		sock cast usize,
		addr cast usize,
		addr_len cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call3(
			std.os.sys.syscall.nr.CONNECT,
			sock cast usize,
			addr cast usize,
			addr_len cast usize
		);
	}
	std.os.errno.decode(raw)
}

/// Sends bytes on a connected socket with `MSG_NOSIGNAL`, retrying on `EINTR`.
pub export fn send(sock isize, buffer [*]u8, length usize) isize {
	let mut raw = std.os.sys.syscall.call6(
		std.os.sys.syscall.nr.SENDTO,
		sock cast usize,
		buffer cast usize,
		length,
		MSG_NOSIGNAL cast usize,
		0,
		0
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.SENDTO,
			sock cast usize,
			buffer cast usize,
			length,
			MSG_NOSIGNAL cast usize,
			0,
			0
		);
	}
	normalize_result(raw)
}

/// Receives bytes from a connected socket, retrying on `EINTR`.
pub export fn receive(sock isize, buffer [*]mut u8, capacity usize) isize {
	let mut raw = std.os.sys.syscall.call6(
		std.os.sys.syscall.nr.RECVFROM,
		sock cast usize,
		buffer cast usize,
		capacity,
		0,
		0,
		0
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.RECVFROM,
			sock cast usize,
			buffer cast usize,
			capacity,
			0,
			0,
			0
		);
	}
	normalize_result(raw)
}

/// Sends a datagram to an IPv4 address with `MSG_NOSIGNAL`, retrying on `EINTR`.
pub export fn send_to(
	sock isize,
	buffer [*]u8,
	length usize,
	a u8,
	b u8,
	c u8,
	d u8,
	port u16
) isize {
	let addr = init_addr_in(a, b, c, d, port);
	let mut raw = std.os.sys.syscall.call6(
		std.os.sys.syscall.nr.SENDTO,
		sock cast usize,
		buffer cast usize,
		length,
		MSG_NOSIGNAL cast usize,
		(&addr) cast usize,
		@of.size(SockAddrIn)
	);
	for std.os.errno.is_interrupted(raw) {
		raw = std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.SENDTO,
			sock cast usize,
			buffer cast usize,
			length,
			MSG_NOSIGNAL cast usize,
			(&addr) cast usize,
			@of.size(SockAddrIn)
		);
	}
	normalize_result(raw)
}

/// Receives a datagram and optionally extracts the sender IPv4 address, retrying on `EINTR`.
pub export fn receive_from(
	sock isize,
	buffer [*]mut u8,
	capacity usize,
	a ?*mut u8,
	b ?*mut u8,
	c ?*mut u8,
	d ?*mut u8,
	port ?*mut u16
) isize {
	let mut addr = init_addr_in(0, 0, 0, 0, 0);
	addr.sin_family = 0;
	let mut len u32 = @of.size(SockAddrIn) cast u32;
	let mut raw = std.os.sys.syscall.call6(
		std.os.sys.syscall.nr.RECVFROM,
		sock cast usize,
		buffer cast usize,
		capacity,
		0,
		(&addr) cast usize,
		(&len) cast usize
	);
	for std.os.errno.is_interrupted(raw) {
		len = @of.size(SockAddrIn) cast u32;
		raw = std.os.sys.syscall.call6(
			std.os.sys.syscall.nr.RECVFROM,
			sock cast usize,
			buffer cast usize,
			capacity,
			0,
			(&addr) cast usize,
			(&len) cast usize
		);
	}
	if !std.os.errno.is_err(raw) {
		read_addr_in(&addr, len, a, b, c, d, port);
	}
	normalize_result(raw)
}

/// Sets a socket option via Linux `setsockopt`.
pub export fn setsockopt(
	sock isize,
	level i32,
	optname i32,
	optval *u8,
	optlen u32
) std.err.Code {
	let raw = std.os.sys.syscall.call5(
		std.os.sys.syscall.nr.SETSOCKOPT,
		sock cast usize,
		(level cast isize) cast usize,
		(optname cast isize) cast usize,
		optval cast usize,
		optlen cast usize
	);
	std.os.errno.decode(raw)
}

/// Reads a socket option via Linux `getsockopt`.
pub export fn getsockopt(
	sock isize,
	level i32,
	optname i32,
	optval *mut u8,
	optlen *mut u32
) std.err.Code {
	let raw = std.os.sys.syscall.call5(
		std.os.sys.syscall.nr.GETSOCKOPT,
		sock cast usize,
		(level cast isize) cast usize,
		(optname cast isize) cast usize,
		optval cast usize,
		optlen cast usize
	);
	std.os.errno.decode(raw)
}

/// Shuts down part or all of a full-duplex socket connection via Linux `shutdown`.
pub export fn shutdown(sock isize, how i32) std.err.Code {
	let raw = std.os.sys.syscall.call2(
		std.os.sys.syscall.nr.SHUTDOWN,
		sock cast usize,
		(how cast isize) cast usize
	);
	std.os.errno.decode(raw)
}

/// Retrieves the local bound address of `sock` via Linux `getsockname`.
pub export fn getsockname(sock isize, addr *mut u8, addr_len *mut u32) std.err.Code {
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.GETSOCKNAME,
		sock cast usize,
		addr cast usize,
		addr_len cast usize
	);
	std.os.errno.decode(raw)
}

/// Retrieves the remote peer address of `sock` via Linux `getpeername`.
pub export fn getpeername(sock isize, addr *mut u8, addr_len *mut u32) std.err.Code {
	let raw = std.os.sys.syscall.call3(
		std.os.sys.syscall.nr.GETPEERNAME,
		sock cast usize,
		addr cast usize,
		addr_len cast usize
	);
	std.os.errno.decode(raw)
}

/// Closes a socket descriptor.
pub export fn close(sock isize) isize {
	let code = std.os.io.close(sock);
	if code == .Success {
		return 0;
	}
	-(code cast isize)
}
