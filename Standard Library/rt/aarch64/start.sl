mod std.rt.start;
import "std/os/proc.sl";
import "std/start.sl";

/// Freestanding aarch64 process entry point.
$[fn.naked, link.name]
pub export fn _start() {
	asm volatile {
		"ldr x0, [sp]
	add x1, sp, #8
	mov x2, sp
	and x2, x2, #-16
	mov sp, x2
	bl rt_start
	brk #0"
	};
}

/// Captures startup metadata, dispatches to `main`, and exits.
$[link.used, link.name]
pub export fn rt_start(argc usize, argv **u8) never {
	std.start.init(argc, argv);
	let code u8 = std.start.dispatch!(argc, argv);
	std.os.proc.exit(code);
}
