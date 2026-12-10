mod loader.arch.start;
import "../../main.sl";

/// Freestanding x86_64 loader entry point.
/// Preserves the initial kernel stack pointer in `%r12`, calls `rt_load`,
/// restores `%rsp`, clears `%rdx` (`rtld_fini`), and jumps to `AT_ENTRY`.
$fn.naked
$link.name
pub export fn _start() {
	asm volatile {
		"mov %rsp, %r12
mov %rsp, %rdi
and $$-16, %rsp
call rt_load
mov %r12, %rsp
xor %rdx, %rdx
jmp *%rax"
	};
}
