mod sys.random;
import "errno.sl";
import "sys/linux.sl";
import "types.sl";

const let GETRANDOM u64 = 318;

const let EIO types.int = 5;

const let EINTR isize = -4;

/// Fills `buffer` with `length` (<= 256) bytes of cryptographic randomness.
$[fn.abi(c), link.name]
export fn getentropy(buffer ?*mut opaque, length types.size_t) types.int {
	if buffer == null || length > 256 {
		*errno.__errno_location() = EIO;
		return -1;
	}
	let mut done types.size_t = 0;
	let out = buffer cast [*]mut u8;
	for done < length {
		let r = sys.linux.syscall3(
			GETRANDOM,
			(out + done) cast u64,
			(length - done) cast u64,
			0
		);
		if r == EINTR {
			continue;
		}
		if r <= 0 {
			return sys.linux.ret.signed(r);
		}
		done += r cast types.size_t;
	}
	0
}
