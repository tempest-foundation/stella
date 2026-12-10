mod main;
import "./lib_helper.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/thread.sl";

fn worker(arg *mut i32) {
	*arg = helper.add(*arg, 10);
}

/// Verifies dynamic loading, symbol resolution, and multi-threading under `ld-stella`.
pub fn main(argc usize, argv **u8) u8 {
	let sum = helper.add(19, 23);
	let tag = helper.tag();
	if sum != 42 {
		std.io.eprint!("FAIL: helper.add returned unexpected value\n");
		return 1;
	}

	let mut val i32 = 32;
	let mut h std.thread.Thread;
	match std.thread.spawn<i32>(worker, &val) {
		.Ok(t) => h = t,
		.Err(_) => {
			std.io.eprint!("FAIL: thread.spawn failed\n");
			return 2;
		}
	}
	if h.join() != .Success {
		std.io.eprint!("FAIL: thread.join failed\n");
		return 3;
	}
	if val != 42 {
		std.io.eprint!("FAIL: worker thread produced wrong value\n");
		return 4;
	}

	std.io.print!("ld-stella test: sum={} tag={} thread_val={}\n", sum, tag, val);
	let _ = argc;
	let _ = argv;
	0
}
