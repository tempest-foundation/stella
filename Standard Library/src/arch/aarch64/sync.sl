mod std.arch.sync;

/// Signals to the CPU that the current thread is in a spin-wait loop.
$opt.inline
pub export fn relax() {
	asm volatile {
		"yield"
		:
		:
		: "memory"
	};
}
