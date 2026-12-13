mod main;
import "./lib_helper.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/thread.sl";

let thread_local mut tl_init i32 = 17;

fn worker(arg *mut i32) {
	if tl_init != 17 {
		*arg = -1;
		return;
	}
	tl_init += 5;
	*arg = helper.add(*arg, tl_init);
}

/// Verifies dynamic loading, symbol resolution, TLS, and multi-threading under `ld-stella`.
pub fn main(argc usize, argv **u8) u8 {
	let sum = helper.add(19, 23);
	let tag = helper.tag();
	if sum != 42 {
		std.io.eprint!("FAIL: helper.add returned unexpected value\n");
		return 1;
	}
	if tl_init != 17 {
		std.io.eprint!("FAIL: main thread TLS initializer wrong: {}\n", tl_init);
		return 5;
	}
	tl_init = 99;

	let mut val i32 = 20;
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
	if val != 42 || tl_init != 99 {
		std.io.eprint!("FAIL: worker thread TLS produced wrong value\n");
		return 4;
	}

	std.io.print!("ld-stella test: sum={} tag={} thread_val={}\n", sum, tag, val);
	let _ = argc;
	let _ = argv;
	0
}
