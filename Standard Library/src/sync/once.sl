mod std.sync;
import "std/arch/sync.sl";

mod once_state {
	pub export const let INCOMPLETE u32 = 0;
	pub export const let RUNNING u32 = 1;
	pub export const let COMPLETE u32 = 2;
}

const let FUTEX_WAKE_ALL u32 = 0x7fffffff;

/// Synchronization primitive for thread-safe one-time initialization.
pub struct Once {
	state u32
}

impl Once {
	/// Creates a new uninitialized `Once`.
	pub export fn init() Once {
		.{ state = std.sync.once_state.INCOMPLETE }
	}

	/// Executes `func` exactly once across all threads calling `call` on this `Once`.
	pub export fn call(self *mut Self, func fn()) {
		if @atomic.load(&self.state, acquire) == std.sync.once_state.COMPLETE {
			return;
		}
		if @atomic.cas(
			&self.state,
			std.sync.once_state.INCOMPLETE,
			std.sync.once_state.RUNNING,
			acquire,
			relaxed
		) {
			func();
			@atomic.store(&self.state, std.sync.once_state.COMPLETE, release);
			let _ = std.arch.sync.futex.wake(&self.state, FUTEX_WAKE_ALL);
			return;
		}
		for @atomic.load(&self.state, acquire) != std.sync.once_state.COMPLETE {
			let _ = std.arch.sync.futex.wait(&self.state, std.sync.once_state.RUNNING);
		}
	}
}
