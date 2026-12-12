mod std.rt.start;
import "std/os/proc.sl";
import "std/start.sl";

/// Freestanding riscv64 process entry point.
$[fn.naked, link.name]
pub export fn _start() {
	asm volatile {
		"ld a0, 0(sp)
	addi a1, sp, 8
	andi sp, sp, -16
	call rt_start
	unimp"
	};
}

/// Captures startup metadata, dispatches to `main`, and exits.
$[link.used, link.name]
pub export fn rt_start(argc usize, argv **u8) never {
	std.start.init(argc, argv);
	let code u8 = std.start.dispatch!(argc, argv);
	std.os.proc.exit(code);
}
