mod loader.arch.start;
import "../../main.sl";

/// Freestanding AArch64 loader entry point.
/// Preserves the initial kernel stack pointer in `x19`, calls `rt_load`,
/// restores `sp`, clears `x0` (`rtld_fini`), and jumps to `AT_ENTRY`.
$fn.naked
$link.name
pub export fn _start() {
	asm volatile {
		"mov x19, sp
mov x0, sp
and x1, x19, #-16
mov sp, x1
bl rt_load
mov sp, x19
mov x1, x0
mov x0, #0
br x1"
	};
}
