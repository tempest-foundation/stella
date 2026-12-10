mod sys.utsname;
import "errno.sl";
import "sys/linux.sl";
import "types.sl";

const let UNAME u64 = 63;

const let EFAULT types.int = 14;

/// Retrieves system identification into `*buf`.
$[fn.abi(c), link.name]
export fn uname(buf ?*mut opaque) types.int {
	if buf == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let p = buf cast *mut opaque;
	sys.linux.ret.signed(sys.linux.syscall1(UNAME, p cast u64))
}
