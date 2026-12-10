mod sys.ipc;
import "../errno.sl";
import "../types.sl";
import "./linux.sl";

mod nr {
	pub const let STAT u64 = 4;
}

const let EFAULT types.int = 14;

/// Generates a System V IPC key from `pathname` and `proj_id`.
$[fn.abi(c), link.name]
export fn ftok(pathname ?[*]u8, proj_id types.int) types.int {
	if pathname == null {
		*errno.__errno_location() = EFAULT;
		return -1;
	}
	let mut st [18]u64;
	let r = sys.linux.ret.signed(
		sys.linux.syscall2(nr.STAT, (pathname cast [*]u8) cast u64, (&st[0]) cast u64)
	);
	if r < 0 { return -1; }
	let dev = st[0];
	let ino = st[1];
	let key = (((proj_id cast u32) & 0xff) << 24)
		| (((dev cast u32) & 0xff) << 16)
		| ((ino cast u32) & 0xffff);
	key cast _
}
