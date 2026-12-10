mod time.clock;
import "../errno.sl";
import "../sys/linux.sl";
import "../types.sl";

mod nr {
	pub const let NANOSLEEP u64 = 35;
	pub mod timer {
		pub const let CREATE u64 = 222;
		pub const let SETTIME u64 = 223;
		pub const let GETTIME u64 = 224;
		pub const let GETOVERRUN u64 = 225;
		pub const let DELETE u64 = 226;
	}
	pub mod clock {
		pub const let SETTIME u64 = 227;
		pub const let GETTIME u64 = 228;
		pub const let GETRES u64 = 229;
		pub const let NANOSLEEP u64 = 230;
	}
}

mod clock_id {
	pub const let REALTIME types.int = 0;
	pub const let PROCESS_CPUTIME_ID types.int = 2;
}

const let TIME_UTC types.int = 1;

const let EFAULT types.int = 14;

/// Time specification in seconds and nanoseconds.
$mem.repr(c)
pub struct Timespec {
	pub tv_sec types.long,
	pub tv_nsec types.long
}

/// Retrieves the current value of `clockid`.
$[fn.abi(c), link.name]
pub export fn clock_gettime(clockid types.int, tp ?*mut Timespec) types.int {
	if tp == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.clock.GETTIME, clockid cast u64, (tp cast *mut Timespec) cast u64)
	)
}

/// Sets the value of `clockid`.
$[fn.abi(c), link.name]
export fn clock_settime(clockid types.int, tp ?*Timespec) types.int {
	if tp == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.clock.SETTIME, clockid cast u64, (tp cast *Timespec) cast u64)
	)
}

/// Retrieves the resolution of `clockid`.
$[fn.abi(c), link.name]
export fn clock_getres(clockid types.int, res ?*mut Timespec) types.int {
	let rp = if res == null { 0 } else { (res cast *mut Timespec) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.clock.GETRES, clockid cast u64, rp))
}

/// High-resolution sleep using `clockid`.
$[fn.abi(c), link.name]
export fn clock_nanosleep(
	clockid types.int,
	flags types.int,
	request ?*Timespec,
	remain ?*mut Timespec
) types.int {
	if request == null { return EFAULT; }
	let rp = if remain == null { 0 } else { (remain cast *mut Timespec) cast u64 };
	let r = sys.linux.syscall4(
		nr.clock.NANOSLEEP,
		clockid cast u64,
		flags cast u64,
		(request cast *Timespec) cast u64,
		rp
	);
	if r < 0 { (-r) cast _ } else { 0 }
}

/// Obtains the CPU-time clock ID of process `pid`.
$[fn.abi(c), link.name]
export fn clock_getcpuclockid(pid types.int, clock_id ?*mut types.int) types.int {
	if clock_id == null { return EFAULT; }
	let cid = ((~pid) << 3) | 2;
	*(clock_id cast *mut types.int) = cid;
	0
}

/// Suspends execution for the interval specified by `*req`.
$[fn.abi(c), link.name]
pub export fn nanosleep(req ?*Timespec, rem ?*mut Timespec) types.int {
	if req == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let rp = if rem == null { 0 } else { (rem cast *mut Timespec) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall2(nr.NANOSLEEP, (req cast *Timespec) cast u64, rp)
	)
}

/// Returns approximate processor time used by the program in microseconds.
$[fn.abi(c), link.name]
export fn clock() types.long {
	let mut ts Timespec = .{ tv_sec = 0, tv_nsec = 0 };
	if clock_gettime(clock_id.PROCESS_CPUTIME_ID, &ts) < 0 {
		return -1;
	}
	ts.tv_sec * 1000000 + ts.tv_nsec / 1000
}

/// Returns the current calendar time in seconds since the Epoch.
$[fn.abi(c), link.name]
export fn time(tloc ?*mut types.long) types.long {
	let mut ts Timespec = .{ tv_sec = 0, tv_nsec = 0 };
	if clock_gettime(clock_id.REALTIME, &ts) < 0 {
		return -1;
	}
	if tloc != null {
		*(tloc cast *mut types.long) = ts.tv_sec;
	}
	ts.tv_sec
}

/// Returns the difference in seconds between `time1` and `time0`.
$[fn.abi(c), link.name]
export fn difftime(time1 types.long, time0 types.long) f64 {
	(time1 - time0) cast f64
}

/// Sets `*ts` to the current calendar time based on `base`.
$[fn.abi(c), link.name]
export fn timespec_get(ts ?*mut Timespec, base types.int) types.int {
	if base != TIME_UTC || ts == null { return 0; }
	if clock_gettime(clock_id.REALTIME, ts) < 0 { return 0; }
	base
}

/// Initializes timezone conversion information.
$[fn.abi(c), link.name]
export fn tzset() {}

/// Creates a per-process POSIX timer.
$[fn.abi(c), link.name]
export fn timer_create(clockid types.int, sevp ?*mut opaque, timerid ?*mut usize) types.int {
	if timerid == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let sp = if sevp == null { 0 } else { (sevp cast *mut opaque) cast u64 };
	let mut tid types.int = 0;
	let r = sys.linux.ret.signed(
		sys.linux.syscall3(nr.timer.CREATE, clockid cast u64, sp, (&tid) cast u64)
	);
	if r < 0 { return -1; }
	*(timerid cast *mut usize) = tid cast usize;
	0
}

/// Deletes a POSIX timer.
$[fn.abi(c), link.name]
export fn timer_delete(timerid usize) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.timer.DELETE, timerid cast u64))
}

/// Arms or disarms a POSIX timer.
$[fn.abi(c), link.name]
export fn timer_settime(
	timerid usize,
	flags types.int,
	new_value ?*opaque,
	old_value ?*mut opaque
) types.int {
	let np = if new_value == null { 0 } else { (new_value cast *opaque) cast u64 };
	let op = if old_value == null { 0 } else { (old_value cast *mut opaque) cast u64 };
	sys.linux.ret.signed(
		sys.linux.syscall4(nr.timer.SETTIME, timerid cast u64, flags cast u64, np, op)
	)
}

/// Fetches the time remaining until the next expiration of `timerid`.
$[fn.abi(c), link.name]
export fn timer_gettime(timerid usize, curr_value ?*mut opaque) types.int {
	let cp = if curr_value == null { 0 } else { (curr_value cast *mut opaque) cast u64 };
	sys.linux.ret.signed(sys.linux.syscall2(nr.timer.GETTIME, timerid cast u64, cp))
}

/// Returns the overrun count for `timerid`.
$[fn.abi(c), link.name]
export fn timer_getoverrun(timerid usize) types.int {
	sys.linux.ret.signed(sys.linux.syscall1(nr.timer.GETOVERRUN, timerid cast u64))
}
