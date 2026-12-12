mod std.rt.start;
import "std/os/proc.sl";
import "std/start.sl";

/// Freestanding x86_64 process entry point.
$[fn.naked, link.name]
pub export fn _start() {
	asm volatile {
		"pop %rdi
	mov %rsp, %rsi
	and $$-16, %rsp
	call rt_start
	ud2"
	};
}

/// Captures startup metadata, dispatches to `main`, and exits.
$[link.used, link.name]
pub export fn rt_start(argc usize, argv **u8) never {
	std.start.init(argc, argv);
	let code u8 = std.start.dispatch!(argc, argv);
	std.os.proc.exit(code);
}
