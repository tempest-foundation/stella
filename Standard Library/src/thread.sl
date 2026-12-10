mod std.thread;
import "std/arch/mem.sl";
import "std/arch/sync.sl";
import "std/arch/thread.sl";
import "std/err.sl";
import "std/mem/allocator.sl";
import "std/mem/page.sl";
import "std/tls.sl";

/// Default stack size allocated for spawned threads (2 MiB).
pub export const let DEFAULT_STACK_SIZE usize = 2 * 1024 * 1024;

const let CLONE_THREAD_FLAGS usize = 0x003d0f00;

mod lifecycle {
	pub export const let RUNNING u32 = 0;
	pub export const let EXITED u32 = 1;
	pub export const let DETACHED u32 = 2;
	pub export const let CLAIMED u32 = 3;
}

struct State {
	tid_futex u32,
	tls_tp usize,
	stack_base *mut u8,
	stack_size usize,
	lifecycle u32,
	entry fn(*mut u8),
	arg *mut u8
}

/// Handle to a spawned OS thread.
pub struct Thread {
	tid u32,
	state ?*mut State
}

fn trampoline(raw_state *mut u8) {
	let state = raw_state cast *mut State;
	state.entry(state.arg);
	std.tls.run_destructors();

	if !@atomic.cas(
		&state.lifecycle,
		std.thread.lifecycle.RUNNING,
		std.thread.lifecycle.EXITED,
		acq_rel,
		acquire
	) {
		if @atomic.cas(
			&state.lifecycle,
			std.thread.lifecycle.DETACHED,
			std.thread.lifecycle.CLAIMED,
			acq_rel,
			acquire
		) {
			let tp = state.tls_tp;
			let stack_base = state.stack_base cast *u8;
			let stack_size = state.stack_size;
			std.tls.free(tp);
			std.arch.thread.exit_unmap(stack_base, stack_size);
		}
	}
}

/// Spawns a new OS thread running `entry(arg)` with the given `stack_size`.
pub fn spawn<T>(
	entry fn(*mut T),
	arg *mut T,
	stack_size usize = DEFAULT_STACK_SIZE
) std.err.Result<Thread, std.err.Code> {
	let tls_init_err = std.tls.init();
	if tls_init_err != .Success {
		return .Err(tls_init_err);
	}
	let mut aligned_stack usize = 0;
	match std.mem.align.up(stack_size, std.mem.page.SIZE) {
		.Some(v) => aligned_stack = v,
		.None => return .Err(.InvalidArgument)
	}
	if aligned_stack < std.mem.page.SIZE * 4 {
		aligned_stack = std.mem.page.SIZE * 4;
	}
	let raw_stack ?*mut u8 = std.arch.mem.alloc(aligned_stack);
	if raw_stack == null {
		return .Err(.CannotAllocateMemory);
	}

	let mut tls_tp usize = 0;
	match std.tls.alloc() {
		.Ok(tp) => tls_tp = tp,
		.Err(e) => {
			std.arch.mem.free(raw_stack cast _, aligned_stack);
			return .Err(e);
		}
	}

	let state_size = @of.size(State);
	let base_addr = raw_stack cast usize;
	let state_addr usize = (base_addr + aligned_stack - state_size) & ~15;
	let state *mut State = ((raw_stack cast [*]mut u8) + (state_addr - base_addr)) cast _;
	state.tid_futex = 1;
	state.tls_tp = tls_tp;
	state.stack_base = raw_stack;
	state.stack_size = aligned_stack;
	state.lifecycle = std.thread.lifecycle.RUNNING;
	state.entry = (entry cast *u8) cast _;
	state.arg = arg cast _;

	let stack_top *mut u8 = state cast _;
	let tid_res isize = std.arch.thread.clone(
		CLONE_THREAD_FLAGS,
		stack_top,
		&state.tid_futex,
		&state.tid_futex,
		tls_tp,
		trampoline,
		state cast _
	);
	if tid_res < 0 {
		std.tls.free(tls_tp);
		std.arch.mem.free(raw_stack cast _, aligned_stack);
		return .Err(.ResourceTemporarilyUnavailable);
	}
	.Ok(.{ tid = tid_res cast _, state = state })
}

impl Thread {
	/// Returns the kernel thread ID of this thread.
	pub export fn id(self *Self) u32 {
		self.tid
	}

	/// Waits for this thread to finish and releases its stack and TLS resources.
	pub export fn join(self *mut Self) std.err.Code {
		let state ?*mut State = self.state;
		if state == null {
			return .InvalidArgument;
		}
		self.state = null;
		for {
			let cur = @atomic.load(&state.tid_futex, acquire);
			if cur == 0 {
				break;
			}
			let _ = std.arch.sync.futex.wait_shared(&state.tid_futex, cur);
		}
		std.tls.free(state.tls_tp);
		std.arch.mem.free(state.stack_base cast _, state.stack_size);
		.Success
	}

	/// Detaches this thread so its resources are reclaimed automatically on exit.
	pub export fn detach(self *mut Self) std.err.Code {
		let state ?*mut State = self.state;
		if state == null {
			return .InvalidArgument;
		}
		self.state = null;
		if @atomic.cas(
			&state.lifecycle,
			std.thread.lifecycle.RUNNING,
			std.thread.lifecycle.DETACHED,
			acq_rel,
			acquire
		) {
			return .Success;
		}
		if @atomic.cas(
			&state.lifecycle,
			std.thread.lifecycle.EXITED,
			std.thread.lifecycle.CLAIMED,
			acq_rel,
			acquire
		) {
			for @atomic.load(&state.tid_futex, acquire) != 0 {
				std.arch.thread.yield_now();
			}
			std.tls.free(state.tls_tp);
			std.arch.mem.free(state.stack_base cast _, state.stack_size);
		}
		.Success
	}
}

/// Yields the processor to another runnable thread.
pub export fn yield_now() {
	std.arch.thread.yield_now();
}

/// Returns the kernel thread ID (TID) of the calling thread.
pub export fn current_id() usize {
	std.arch.thread.current_id()
}
