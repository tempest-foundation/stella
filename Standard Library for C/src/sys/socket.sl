mod sys.socket;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let SOCKET u64 = 41;
	pub const let CONNECT u64 = 42;
	pub const let ACCEPT u64 = 43;
	pub const let SENDTO u64 = 44;
	pub const let RECVFROM u64 = 45;
	pub const let SENDMSG u64 = 46;
	pub const let RECVMSG u64 = 47;
	pub const let SHUTDOWN u64 = 48;
	pub const let BIND u64 = 49;
	pub const let LISTEN u64 = 50;
	pub const let GETSOCKNAME u64 = 51;
	pub const let GETPEERNAME u64 = 52;
	pub const let SOCKETPAIR u64 = 53;
	pub const let SETSOCKOPT u64 = 54;
	pub const let GETSOCKOPT u64 = 55;
	pub const let ACCEPT4 u64 = 288;
}

const let EFAULT types.int = 14;

/// Creates an endpoint for communication and returns its file descriptor.
$[fn.abi(c), link.name]
export fn socket(domain types.int, sock_type types.int, protocol types.int) types.int {
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.SOCKET, domain cast u64, sock_type cast u64, protocol cast u64)
	)
}

/// Creates an unnamed pair of connected sockets in `sv`.
$[fn.abi(c), link.name]
export fn socketpair(
	domain types.int,
	sock_type types.int,
	protocol types.int,
	sv ?[*]mut types.int
) types.int {
	if sv == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall4(
			nr.SOCKETPAIR,
			domain cast u64,
			sock_type cast u64,
			protocol cast u64,
			(sv cast [*]mut types.int) cast u64
		)
	)
}

/// Assigns the address specified by `addr` to the socket `sockfd`.
$[fn.abi(c), link.name]
export fn bind(sockfd types.int, addr ?*opaque, addrlen types.uint) types.int {
	let ap = if addr == null { 0 } else { (addr cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.BIND, sockfd cast u64, ap, addrlen cast u64))
}

/// Connects the socket `sockfd` to the address specified by `addr`.
$[fn.abi(c), link.name]
export fn connect(sockfd types.int, addr ?*opaque, addrlen types.uint) types.int {
	let ap = if addr == null { 0 } else { (addr cast *opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.CONNECT, sockfd cast u64, ap, addrlen cast u64))
}

/// Marks the socket `sockfd` as a passive socket with queue limit `backlog`.
$[fn.abi(c), link.name]
export fn listen(sockfd types.int, backlog types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall2(nr.LISTEN, sockfd cast u64, backlog cast u64))
}

/// Accepts a connection on socket `sockfd` with optional `flags`.
$[fn.abi(c), link.name]
export fn accept4(
	sockfd types.int,
	addr ?*mut opaque,
	addrlen ?*mut types.uint,
	flags types.int
) types.int {
	let ap = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	let lp = if addrlen == null { 0 } else { (addrlen cast *mut types.uint) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall4(nr.ACCEPT4, sockfd cast u64, ap, lp, flags cast u64)
	)
}

/// Accepts a connection on socket `sockfd`.
$[fn.abi(c), link.name]
export fn accept(sockfd types.int, addr ?*mut opaque, addrlen ?*mut types.uint) types.int {
	let ap = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	let lp = if addrlen == null { 0 } else { (addrlen cast *mut types.uint) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.ACCEPT, sockfd cast u64, ap, lp))
}

/// Shuts down part or all of a full-duplex connection on `sockfd`.
$[fn.abi(c), link.name]
export fn shutdown(sockfd types.int, how types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall2(nr.SHUTDOWN, sockfd cast u64, how cast u64))
}

/// Returns the current address to which socket `sockfd` is bound.
$[fn.abi(c), link.name]
export fn getsockname(
	sockfd types.int,
	addr ?*mut opaque,
	addrlen ?*mut types.uint
) types.int {
	let ap = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	let lp = if addrlen == null { 0 } else { (addrlen cast *mut types.uint) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.GETSOCKNAME, sockfd cast u64, ap, lp))
}

/// Returns the address of the peer connected to socket `sockfd`.
$[fn.abi(c), link.name]
export fn getpeername(
	sockfd types.int,
	addr ?*mut opaque,
	addrlen ?*mut types.uint
) types.int {
	let ap = if addr == null { 0 } else { (addr cast *mut opaque) cast u64 };
	let lp = if addrlen == null { 0 } else { (addrlen cast *mut types.uint) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.GETPEERNAME, sockfd cast u64, ap, lp))
}

/// Gets option `optname` at protocol level `level` on socket `sockfd`.
$[fn.abi(c), link.name]
export fn getsockopt(
	sockfd types.int,
	level types.int,
	optname types.int,
	optval ?*mut opaque,
	optlen ?*mut types.uint
) types.int {
	let vp = if optval == null { 0 } else { (optval cast *mut opaque) cast u64 };
	let lp = if optlen == null { 0 } else { (optlen cast *mut types.uint) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall5(
			nr.GETSOCKOPT,
			sockfd cast u64,
			level cast u64,
			optname cast u64,
			vp,
			lp
		)
	)
}

/// Sets option `optname` at protocol level `level` on socket `sockfd`.
$[fn.abi(c), link.name]
export fn setsockopt(
	sockfd types.int,
	level types.int,
	optname types.int,
	optval ?*opaque,
	optlen types.uint
) types.int {
	let vp = if optval == null { 0 } else { (optval cast *opaque) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall5(
			nr.SETSOCKOPT,
			sockfd cast u64,
			level cast u64,
			optname cast u64,
			vp,
			optlen cast u64
		)
	)
}

/// Transmits a message on socket `sockfd` to `dest_addr`.
$[fn.abi(c), link.name]
export fn sendto(
	sockfd types.int,
	buf ?*opaque,
	len types.size_t,
	flags types.int,
	dest_addr ?*opaque,
	addrlen types.uint
) types.ssize_t {
	let bp = if buf == null { 0 } else { (buf cast *opaque) cast u64 };
	let dp = if dest_addr == null { 0 } else { (dest_addr cast *opaque) cast u64 };
	sys.linux.ret.word(
		sys.linux.syscall6(
			nr.SENDTO,
			sockfd cast u64,
			bp,
			len cast u64,
			flags cast u64,
			dp,
			addrlen cast u64
		)
	) cast _
}

/// Transmits a message on connected socket `sockfd`.
$[fn.abi(c), link.name]
export fn send(
	sockfd types.int,
	buf ?*opaque,
	len types.size_t,
	flags types.int
) types.ssize_t {
	sendto(sockfd, buf, len, flags, null, 0)
}

/// Transmits a message on socket `sockfd` using `msghdr`.
$[fn.abi(c), link.name]
export fn sendmsg(sockfd types.int, msg ?*opaque, flags types.int) types.ssize_t {
	if msg == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.word(
		sys.linux.syscall3(nr.SENDMSG, sockfd cast u64, (msg cast *opaque) cast u64, flags cast u64)
	) cast _
}

/// Receives a message from socket `sockfd` and optionally stores source address.
$[fn.abi(c), link.name]
export fn recvfrom(
	sockfd types.int,
	buf ?*mut opaque,
	len types.size_t,
	flags types.int,
	src_addr ?*mut opaque,
	addrlen ?*mut types.uint
) types.ssize_t {
	let bp = if buf == null { 0 } else { (buf cast *mut opaque) cast u64 };
	let sp = if src_addr == null { 0 } else { (src_addr cast *mut opaque) cast u64 };
	let lp = if addrlen == null { 0 } else { (addrlen cast *mut types.uint) cast u64 };
	sys.linux.ret.word(
		sys.linux.syscall6(
			nr.RECVFROM,
			sockfd cast u64,
			bp,
			len cast u64,
			flags cast u64,
			sp,
			lp
		)
	) cast _
}

/// Receives a message from connected socket `sockfd`.
$[fn.abi(c), link.name]
export fn recv(
	sockfd types.int,
	buf ?*mut opaque,
	len types.size_t,
	flags types.int
) types.ssize_t {
	recvfrom(sockfd, buf, len, flags, null, null)
}

/// Receives a message from socket `sockfd` into `msghdr`.
$[fn.abi(c), link.name]
export fn recvmsg(sockfd types.int, msg ?*mut opaque, flags types.int) types.ssize_t {
	if msg == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.word(
		sys.linux.syscall3(
			nr.RECVMSG,
			sockfd cast u64,
			(msg cast *mut opaque) cast u64,
			flags cast u64
		)
	) cast _
}
