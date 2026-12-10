mod std.env;
import "std/err.sl";
import "std/io/file.sl";

mod state {
	pub export const let MATCH_KEY u8 = 0;
	pub export const let IN_VALUE u8 = 1;
	pub export const let SKIP_ENTRY u8 = 2;
}

fn scan_environ(name []u8, out []mut u8, has_out bool, out_len *mut usize) bool {
	if name.len == 0 {
		return false;
	}
	let mut file std.io.file.File;
	match std.io.file.open(c"/proc/self/environ", .Read, 0) {
		.Ok(opened) => file = opened,
		.Err(_) => return false
	}
	let mut buf [4096]u8;
	let mut scan_state = std.env.state.MATCH_KEY;
	let mut key_pos usize = 0;
	*out_len = 0;
	for {
		let mut n usize = 0;
		match file.read(buf[..]) {
			.Ok(cnt) => n = cnt,
			.Err(e) => {
				if e == .InterruptedSystemCall {
					continue;
				}
				let _ = file.close();
				return false;
			}
		}
		if n == 0 {
			break;
		}
		for let mut i usize = 0; i < n; i += 1 {
			let b = buf[i];
			if b == 0 {
				if scan_state == std.env.state.IN_VALUE {
					let _ = file.close();
					return true;
				}
				scan_state = std.env.state.MATCH_KEY;
				key_pos = 0;
			} else if scan_state == std.env.state.MATCH_KEY {
				if key_pos == name.len {
					if b == ('=' cast u8) {
						scan_state = std.env.state.IN_VALUE;
						*out_len = 0;
					} else {
						scan_state = std.env.state.SKIP_ENTRY;
					}
				} else if b == name[key_pos] {
					key_pos += 1;
				} else {
					scan_state = std.env.state.SKIP_ENTRY;
				}
			} else if scan_state == std.env.state.IN_VALUE {
				if has_out && *out_len < out.len {
					out[*out_len] = b;
					*out_len += 1;
				}
			}
		}
	}
	let _ = file.close();
	scan_state == std.env.state.IN_VALUE
}

/// Reports whether the environment variable `name` is set.
pub export fn has(name []u8) bool {
	let mut dummy [1]u8;
	let mut val_len usize = 0;
	scan_environ(name, dummy[0..0], false, &val_len)
}

/// Looks up the environment variable `name`, copying its value into `out`.
pub export fn get(name []u8, out []mut u8) std.err.Option<[]u8> {
	let mut val_len usize = 0;
	if !scan_environ(name, out, true, &val_len) {
		return .None;
	}
	.Some(out[0..val_len])
}
