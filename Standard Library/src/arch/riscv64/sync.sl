mod std.arch.sync;

/// Signals to the CPU that the current thread is in a spin-wait loop.
$opt.inline
pub export fn relax() {
	// RISC-V Zihintpause `pause` HINT (encodes as a benign fence/NOP without Zihintpause).
	asm volatile {
		".insn 0x0100000f"
		:
		:
		: "memory"
	};
}
