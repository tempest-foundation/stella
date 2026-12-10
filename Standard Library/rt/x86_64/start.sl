mod std.rt.start;
import "std/arch/proc.sl";
import "std/start.sl";

/// Freestanding x86_64 process entry point.
$[fn.naked, link.name]
pub export fn _start() {
	asm volatile {
		"pop %rdi\nmov %rsp, %rsi\nand $$-16, %rsp\ncall rt_start"
	};
}

/// Dispatches to the entry module's `main` and terminates the process.
$[link.used, link.name]
pub export fn rt_start(argc usize, argv **u8) {
	let code u8 = std.start.dispatch!(argc, argv);
	std.arch.proc.syscall.exit_group(code);
}
