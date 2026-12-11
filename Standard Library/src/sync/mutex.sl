mod std.sync;
import "std/arch/sync.sl";
import "std/os/sync.sl";

mod lock_state {
	pub export const let UNLOCKED u32 = 0;
	pub export const let LOCKED u32 = 1;
	pub export const let CONTENDED u32 = 2;
}

/// Futex-backed mutual exclusion lock.
pub struct Mutex {
	state u32
}

impl Mutex {
	/// Creates a new unlocked `Mutex`.
	pub export fn init() Mutex {
		.{ state = std.sync.lock_state.UNLOCKED }
	}

	/// Acquires the mutex, blocking until it becomes available.
	pub export fn lock(self *mut Self) {
		if @atomic.cas(
			&self.state,
			std.sync.lock_state.UNLOCKED,
			std.sync.lock_state.LOCKED,
			acquire,
			relaxed
		) {
			return;
		}
		for let mut i usize = 0; i < 64; i += 1 {
			if @atomic.load(&self.state, relaxed) == std.sync.lock_state.UNLOCKED {
				if @atomic.cas(
					&self.state,
					std.sync.lock_state.UNLOCKED,
					std.sync.lock_state.LOCKED,
					acquire,
					relaxed
				) {
					return;
				}
			}
			std.arch.sync.relax();
		}
		for @atomic.swap(&self.state, std.sync.lock_state.CONTENDED, acquire)
			!= std.sync.lock_state.UNLOCKED {
			let _ = std.os.sync.futex.wait(&self.state, std.sync.lock_state.CONTENDED);
		}
	}

	/// Attempts to acquire the mutex without blocking.
	pub export fn try_lock(self *mut Self) bool {
		@atomic.cas(
			&self.state,
			std.sync.lock_state.UNLOCKED,
			std.sync.lock_state.LOCKED,
			acquire,
			relaxed
		)
	}

	/// Releases the mutex and wakes a waiting thread if contended.
	pub export fn unlock(self *mut Self) {
		if @atomic.fetch_sub(&self.state, 1, release) != std.sync.lock_state.LOCKED {
			@atomic.store(&self.state, std.sync.lock_state.UNLOCKED, release);
			let _ = std.os.sync.futex.wake(&self.state, 1);
		}
	}
}
