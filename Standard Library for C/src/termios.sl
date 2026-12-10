mod termios;
import "./errno.sl";
import "./sys/linux.sl";
import "./types.sl";

mod nr {
	pub const let IOCTL u64 = 16;
}

mod req {
	pub const let TCGETS u64 = 0x5401;
	pub const let TCSETS u64 = 0x5402;
	pub const let TCSBRK u64 = 0x5409;
	pub const let TCXONC u64 = 0x540a;
	pub const let TCFLSH u64 = 0x540b;
	pub const let TIOCGPGRP u64 = 0x540f;
	pub const let TIOCGWINSZ u64 = 0x5413;
	pub const let TIOCSWINSZ u64 = 0x5414;
	pub const let TIOCGSID u64 = 0x5429;
}

const let EFAULT types.int = 14;

const let EINVAL types.int = 22;

const let CBAUD u32 = 0x100f;

$mem.repr(c)
struct Termios {
	c_iflag u32,
	c_oflag u32,
	c_cflag u32,
	c_lflag u32,
	c_line u8,
	c_cc [32]u8,
	c_ispeed u32,
	c_ospeed u32
}

/// Gets terminal attributes for `fd`.
$[fn.abi(c), link.name]
export fn tcgetattr(fd types.int, termios_p ?*mut Termios) types.int {
	if termios_p == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(
			nr.IOCTL, fd cast u64, req.TCGETS, (termios_p cast *mut Termios) cast u64
		)
	)
}

/// Sets terminal attributes for `fd`.
$[fn.abi(c), link.name]
export fn tcsetattr(fd types.int, optional_actions types.int, termios_p ?*Termios) types.int {
	if termios_p == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	if optional_actions < 0 || optional_actions > 2 {
		*errno.__errno_location() = EINVAL;
		return -1;
	}
	let cmd = req.TCSETS + (optional_actions cast u64);
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.IOCTL, fd cast u64, cmd, (termios_p cast *Termios) cast u64)
	)
}

/// Sends a break on serial line `fd`.
$[fn.abi(c), link.name]
export fn tcsendbreak(fd types.int, duration types.int) types.int {
	let d = if duration == 0 { 0 } else { duration cast u64 };
	sys.linux.ret.signed(sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TCSBRK, d))
}

/// Waits until all output written to `fd` has been transmitted.
$[fn.abi(c), link.name]
export fn tcdrain(fd types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TCSBRK, 1))
}

/// Discards data written or received on `fd`.
$[fn.abi(c), link.name]
export fn tcflush(fd types.int, queue_selector types.int) types.int {
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TCFLSH, queue_selector cast u64)
	)
}

/// Suspends or restarts transmission or reception of data on `fd`.
$[fn.abi(c), link.name]
export fn tcflow(fd types.int, action types.int) types.int {
	sys.linux.ret.signed(sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TCXONC, action cast u64))
}

/// Returns the session ID of the controlling terminal `fd`.
$[fn.abi(c), link.name]
export fn tcgetsid(fd types.int) types.int {
	let mut sid types.int = 0;
	let r = sys.linux.ret.signed(
		sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TIOCGSID, (&sid) cast u64)
	);
	if r < 0 { -1 } else { sid }
}

/// Extracts input baud rate from `*termios_p`.
$[fn.abi(c), link.name]
export fn cfgetispeed(termios_p ?*Termios) u32 {
	if termios_p == null { return 0; }
	let t = termios_p cast *Termios;
	if t.c_ispeed != 0 { t.c_ispeed } else { t.c_cflag & CBAUD }
}

/// Extracts output baud rate from `*termios_p`.
$[fn.abi(c), link.name]
export fn cfgetospeed(termios_p ?*Termios) u32 {
	if termios_p == null { return 0; }
	let t = termios_p cast *Termios;
	if t.c_ospeed != 0 { t.c_ospeed } else { t.c_cflag & CBAUD }
}

/// Sets input baud rate in `*termios_p`.
$[fn.abi(c), link.name]
export fn cfsetispeed(termios_p ?*mut Termios, speed u32) types.int {
	if termios_p == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	(termios_p cast *mut Termios).c_ispeed = speed;
	0
}

/// Sets output baud rate in `*termios_p`.
$[fn.abi(c), link.name]
export fn cfsetospeed(termios_p ?*mut Termios, speed u32) types.int {
	if termios_p == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let t = termios_p cast *mut Termios;
	t.c_ospeed = speed;
	t.c_cflag = (t.c_cflag & ~CBAUD) | (speed & CBAUD);
	0
}

/// Gets terminal window size for `fd`.
$[fn.abi(c), link.name]
export fn tcgetwinsize(fd types.int, ws ?*mut opaque) types.int {
	if ws == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TIOCGWINSZ, (ws cast *mut opaque) cast u64)
	)
}

/// Sets terminal window size for `fd`.
$[fn.abi(c), link.name]
export fn tcsetwinsize(fd types.int, ws ?*opaque) types.int {
	if ws == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall3(nr.IOCTL, fd cast u64, req.TIOCSWINSZ, (ws cast *opaque) cast u64)
	)
}
