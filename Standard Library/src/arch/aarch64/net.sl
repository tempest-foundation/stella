mod std.arch.net;
import "./code.sl";
import "std/err.sl";

mod address {
	pub fn init(raw [*]mut u8, a u8, b u8, c u8, d u8, port u16) {
		raw[0] = 2;
		raw[1] = 0;
		raw[2] = (port >> 8) cast u8;
		raw[3] = port cast u8;
		raw[4] = a;
		raw[5] = b;
		raw[6] = c;
		raw[7] = d;
		raw[8] = 0;
		raw[9] = 0;
		raw[10] = 0;
		raw[11] = 0;
		raw[12] = 0;
		raw[13] = 0;
		raw[14] = 0;
		raw[15] = 0;
	}

	pub fn read(raw [*]u8, a ?*mut u8, b ?*mut u8, c ?*mut u8, d ?*mut u8, port ?*mut u16) {
		if a != null {
			*a = raw[4];
		}
		if b != null {
			*b = raw[5];
		}
		if c != null {
			*c = raw[6];
		}
		if d != null {
			*d = raw[7];
		}
		if port != null {
			*port = ((raw[2] cast u16) << 8) | (raw[3] cast u16);
		}
	}
}

fn normalize_result(result isize) isize {
	if result >= 0 {
		return result;
	}

	let native_value = -result;
	if native_value > 255 {
		return -(std.err.Code.Unknown cast isize);
	}

	let native_code std.arch.err.Code = (native_value cast u8) cast _;
	let portable_code std.err.Code =
	std.arch.err.to_portable(native_code);
	if portable_code == .Unknown {
		return -(std.err.Code.Unknown cast isize);
	}
	-(portable_code cast isize)
}

/// Creates a Linux IPv4 socket.
pub export fn socket(kind u32) isize {
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (198), "{x0}" (2), "{x1}" (kind cast usize), "{x2}" (0)
		: "memory"
	};
	normalize_result(ret)
}

/// Binds a Linux socket to an IPv4 address and port.
pub export fn bind(socket isize, a u8, b u8, c u8, d u8, port u16) isize {
	let mut raw [16]u8;
	address.init(raw[..].ptr, a, b, c, d, port);
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (200), "{x0}" (socket), "{x1}" (&raw[0]),
		"{x2}" (16)
		: "memory"
	};
	normalize_result(ret)
}

/// Marks a Linux socket as listening.
pub export fn listen(socket isize, backlog i32) isize {
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (201), "{x0}" (socket), "{x1}" (backlog cast usize)
		: "memory"
	};
	normalize_result(ret)
}

/// Accepts a connection on a Linux socket.
pub export fn accept(
	socket isize,
	a ?*mut u8,
	b ?*mut u8,
	c ?*mut u8,
	d ?*mut u8,
	port ?*mut u16
) isize {
	let mut raw [16]u8;
	let mut len u32 = 16;
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (202), "{x0}" (socket), "{x1}" (&raw[0]),
		"{x2}" (&len)
		: "memory"
	};
	if ret >= 0 {
		address.read(raw[..].ptr, a, b, c, d, port);
	}
	normalize_result(ret)
}

/// Connects a Linux socket to an IPv4 endpoint.
pub export fn connect(socket isize, a u8, b u8, c u8, d u8, port u16) isize {
	let mut raw [16]u8;
	address.init(raw[..].ptr, a, b, c, d, port);
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (203), "{x0}" (socket), "{x1}" (&raw[0]),
		"{x2}" (16)
		: "memory"
	};
	normalize_result(ret)
}

/// Sends bytes over a Linux socket.
pub export fn send(socket isize, buffer [*]u8, length usize) isize {
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (206), "{x0}" (socket), "{x1}" (buffer),
		"{x2}" (length), "{x3}" (0), "{x4}" (null), "{x5}" (0)
		: "memory"
	};
	normalize_result(ret)
}

/// Receives bytes from a Linux socket.
pub export fn receive(socket isize, buffer [*]mut u8, length usize) isize {
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (207), "{x0}" (socket), "{x1}" (buffer),
		"{x2}" (length), "{x3}" (0), "{x4}" (null), "{x5}" (null)
		: "memory"
	};
	normalize_result(ret)
}

/// Sends bytes to an IPv4 destination endpoint.
pub export fn send_to(
	socket isize,
	buffer *u8,
	length usize,
	a u8,
	b u8,
	c u8,
	d u8,
	port u16
) isize {
	let mut raw [16]u8;
	address.init(raw[..].ptr, a, b, c, d, port);
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (206), "{x0}" (socket), "{x1}" (buffer),
		"{x2}" (length), "{x3}" (0), "{x4}" (&raw[0]), "{x5}" (16)
		: "memory"
	};
	normalize_result(ret)
}

/// Receives bytes and peer address from a Linux socket.
pub export fn receive_from(
	socket isize,
	buffer *mut u8,
	length usize,
	a ?*mut u8,
	b ?*mut u8,
	c ?*mut u8,
	d ?*mut u8,
	port ?*mut u16
) isize {
	let mut raw [16]u8;
	let mut raw_length u32 = 16;
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (207), "{x0}" (socket), "{x1}" (buffer),
		"{x2}" (length), "{x3}" (0), "{x4}" (&raw[0]),
		"{x5}" (&raw_length)
		: "memory"
	};
	if ret >= 0 {
		address.read(raw[..].ptr, a, b, c, d, port);
	}
	normalize_result(ret)
}

/// Closes a Linux socket.
pub export fn close(socket isize) isize {
	let mut ret isize = 0;
	asm volatile {
		"svc #0"
		: "=x0" (ret)
		: "{w8}" (57), "{x0}" (socket)
		: "memory"
	};
	normalize_result(ret)
}
