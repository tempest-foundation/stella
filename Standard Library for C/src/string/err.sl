mod string.err;
import "../types.sl";

/// Returns a pointer to a string describing error code `errnum`.
$[fn.abi(c), link.name]
pub export fn strerror(errnum types.int) [*]mut u8 {
	let msg [*]u8 = match errnum {
		0 => c"Success",
		1 => c"Operation not permitted",
		2 => c"No such file or directory",
		3 => c"No such process",
		4 => c"Interrupted system call",
		5 => c"Input/output error",
		6 => c"No such device or address",
		7 => c"Argument list too long",
		8 => c"Exec format error",
		9 => c"Bad file descriptor",
		10 => c"No child processes",
		11 => c"Resource temporarily unavailable",
		12 => c"Cannot allocate memory",
		13 => c"Permission denied",
		14 => c"Bad address",
		16 => c"Device or resource busy",
		17 => c"File exists",
		19 => c"No such device",
		20 => c"Not a directory",
		21 => c"Is a directory",
		22 => c"Invalid argument",
		23 => c"Too many open files in system",
		24 => c"Too many open files",
		25 => c"Inappropriate ioctl for device",
		28 => c"No space left on device",
		29 => c"Illegal seek",
		30 => c"Read-only file system",
		32 => c"Broken pipe",
		33 => c"Numerical argument out of domain",
		34 => c"Numerical result out of range",
		36 => c"File name too long",
		38 => c"Function not implemented",
		39 => c"Directory not empty",
		_ => c"Unknown error"
	};
	(msg mutcast) cast _
}

/// Returns a pointer to a string describing signal number `sig`.
$[fn.abi(c), link.name]
export fn strsignal(sig types.int) [*]mut u8 {
	let msg [*]u8 = match sig {
		1 => c"Hangup",
		2 => c"Interrupt",
		3 => c"Quit",
		4 => c"Illegal instruction",
		5 => c"Trace/breakpoint trap",
		6 => c"Aborted",
		7 => c"Bus error",
		8 => c"Floating point exception",
		9 => c"Killed",
		10 => c"User defined signal 1",
		11 => c"Segmentation fault",
		12 => c"User defined signal 2",
		13 => c"Broken pipe",
		14 => c"Alarm clock",
		15 => c"Terminated",
		17 => c"Child exited",
		18 => c"Continued",
		19 => c"Stopped (signal)",
		20 => c"Stopped",
		21 => c"Stopped (tty input)",
		22 => c"Stopped (tty output)",
		23 => c"Urgent I/O condition",
		24 => c"CPU time limit exceeded",
		25 => c"File size limit exceeded",
		26 => c"Virtual timer expired",
		27 => c"Profiling timer expired",
		28 => c"Window changed",
		29 => c"I/O possible",
		30 => c"Power failure",
		31 => c"Bad system call",
		_ => c"Unknown signal"
	};
	(msg mutcast) cast _
}
