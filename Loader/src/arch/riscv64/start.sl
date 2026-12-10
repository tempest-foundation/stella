mod loader.arch.start;
import "../../main.sl";

/// Freestanding RISC-V 64 loader entry point.
/// Preserves the initial kernel stack pointer in `s0`, calls `rt_load`,
/// restores `sp`, clears `a0` (`rtld_fini`), and jumps to `AT_ENTRY`.
$fn.naked
$link.name
pub export fn _start() {
	asm volatile {
		"mv s0, sp
mv a0, sp
andi sp, sp, -16
call rt_load
mv sp, s0
mv t0, a0
li a0, 0
jr t0"
	};
}
