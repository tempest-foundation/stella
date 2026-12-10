mod std.rt.start;
import "std/arch/proc.sl";
import "std/start.sl";

/// Freestanding aarch64 process entry point.
$[fn.naked, link.name]
pub export fn _start() {
	asm volatile {
		"ldr x0, [sp]\nadd x1, sp, #8\nmov x2, sp\nand x2, x2, #-16\nmov sp, x2\nbl rt_start"
	};
}

/// Dispatches to the entry module's `main` and terminates the process.
$[link.used, link.name]
pub export fn rt_start(argc usize, argv **u8) {
	let code u8 = std.start.dispatch!(argc, argv);
	std.arch.proc.syscall.exit_group(code);
}
