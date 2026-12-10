mod std.tls;
import "std/arch/mem.sl";
import "std/arch/tls.sl";
import "std/err.sl";
import "std/mem/page.sl";
import "std/sync/mutex.sl";

/// Maximum number of dynamic TLS keys supported per process.
pub export const let MAX_KEYS usize = 128;

/// Maximum number of destructor passes performed on thread exit.
pub export const let DESTRUCTOR_ITERATIONS usize = 4;

/// Initializes TLS for the calling thread if not already set.
pub export fn init(argc usize = 0, argv ?**u8 = null) std.err.Code {
	std.arch.tls.init(argc, argv)
}

/// Reports whether the calling thread has an initialized thread pointer.
pub export fn is_initialized() bool {
	std.arch.tls.get() != 0
}

/// Returns the current thread's architecture thread pointer.
pub export fn thread_pointer() usize {
	std.arch.tls.get()
}

/// Allocates and initializes a static TLS block + TCB for a new thread.
pub export fn alloc() std.err.Result<usize, std.err.Code> {
	std.arch.tls.alloc()
}

/// Frees a thread TLS block previously allocated by `std.tls.alloc`.
pub export fn free(tp usize) {
	std.arch.tls.free(tp);
}

/// Handle to a dynamically allocated thread-local storage key.
pub struct Key {
	id u32,
	gen usize
}

struct ThreadSlots {
	tp usize,
	next ?*mut Self,
	values [128]?*mut u8,
	gens [128]usize
}

let mut g_key_lock std.sync.Mutex;
let mut g_key_states [128]usize;
let mut g_key_dtors [128]usize;

let mut g_slots_lock std.sync.Mutex;
let mut g_thread_slots ?*mut ThreadSlots;

fn encode_state(gen usize, in_use bool) usize {
	let flag usize = if in_use { 1 } else { 0 };
	(gen << 1) | flag
}

fn valid_key(key Key) bool {
	if (key.id cast usize) >= MAX_KEYS {
		return false;
	}
	let state = @atomic.load(&g_key_states[key.id], acquire);
	(state & 1) == 1 && (state >> 1) == key.gen
}

mod thread_slots {
	pub fn find(tp usize) ?*mut ThreadSlots {
		let mut cur ?*mut ThreadSlots = g_thread_slots;
		for {
			let node ?*mut ThreadSlots = cur;
			if node != null {
				if node.tp == tp {
					return node;
				}
				cur = node.next;
			} else {
				break;
			}
		}
		null
	}

	pub fn remove(target *mut ThreadSlots) {
		let mut prev ?*mut ThreadSlots = null;
		let mut cur ?*mut ThreadSlots = g_thread_slots;
		for {
			let node ?*mut ThreadSlots = cur;
			if node != null {
				if node == target {
					if prev == null {
						g_thread_slots = node.next;
					} else {
						prev.next = node.next;
					}
					return;
				}
				prev = node;
				cur = node.next;
			} else {
				break;
			}
		}
	}
}

impl Key {
	/// Allocates a new dynamic TLS key with an optional thread-exit destructor.
	pub export fn create(dtor std.err.Option<fn(*mut u8)>) std.err.Result<Key, std.err.Code> {
		let dtor_addr usize = match dtor {
			.Some(f) => (f cast *u8) cast usize,
			.None => 0
		};
		g_key_lock.lock();
		for let mut i usize = 0; i < MAX_KEYS; i += 1 {
			let cur = @atomic.load(&g_key_states[i], relaxed);
			if (cur & 1) == 0 {
				let next_gen = (cur >> 1) + 1;
				g_key_dtors[i] = dtor_addr;
				@atomic.store(&g_key_states[i], encode_state(next_gen, true), release);
				g_key_lock.unlock();
				return .Ok(.{ id = i cast _, gen = next_gen });
			}
		}
		g_key_lock.unlock();
		.Err(.ResourceTemporarilyUnavailable)
	}

	/// Destroys a dynamic TLS key, invalidating it for future accesses.
	pub export fn destroy(self Key) std.err.Code {
		if (self.id cast usize) >= MAX_KEYS {
			return .InvalidArgument;
		}
		g_key_lock.lock();
		let cur = @atomic.load(&g_key_states[self.id], relaxed);
		if (cur & 1) == 0 || (cur >> 1) != self.gen {
			g_key_lock.unlock();
			return .InvalidArgument;
		}
		g_key_dtors[self.id] = 0;
		@atomic.store(&g_key_states[self.id], encode_state(self.gen, false), release);
		g_key_lock.unlock();
		.Success
	}

	/// Returns the calling thread's value for this key, or `null` if unset or invalid.
	pub export fn get(self Key) ?*mut u8 {
		if !valid_key(self) {
			return null;
		}
		let tp = thread_pointer();
		if tp == 0 {
			return null;
		}
		g_slots_lock.lock();
		let slots ?*mut ThreadSlots = thread_slots.find(tp);
		if slots == null {
			g_slots_lock.unlock();
			return null;
		}
		let slot_gen = slots.gens[self.id];
		let val ?*mut u8 = slots.values[self.id];
		g_slots_lock.unlock();
		if slot_gen != self.gen {
			return null;
		}
		val
	}

	/// Sets the calling thread's value for this key.
	pub export fn set(self Key, value ?*mut u8) std.err.Code {
		if !valid_key(self) {
			return .InvalidArgument;
		}
		let tp = thread_pointer();
		if tp == 0 {
			return .InvalidArgument;
		}
		g_slots_lock.lock();
		let found_slots ?*mut ThreadSlots = thread_slots.find(tp);
		let target_slots *mut ThreadSlots = if found_slots != null {
			found_slots
		} else {
			let raw ?*mut u8 = std.arch.mem.alloc(std.mem.page.SIZE);
			if raw == null {
				g_slots_lock.unlock();
				return .CannotAllocateMemory;
			}
			let new_slots *mut ThreadSlots = raw cast *mut ThreadSlots;
			new_slots.tp = tp;
			new_slots.next = g_thread_slots;
			g_thread_slots = new_slots;
			new_slots
		};
		target_slots.gens[self.id] = self.gen;
		target_slots.values[self.id] = value;
		g_slots_lock.unlock();
		.Success
	}
}

/// Runs active TLS key destructors for the calling thread on thread exit.
pub export fn run_destructors() {
	let tp = thread_pointer();
	if tp == 0 {
		return;
	}
	g_slots_lock.lock();
	let slots ?*mut ThreadSlots = thread_slots.find(tp);
	g_slots_lock.unlock();
	if slots == null {
		return;
	}

	for let mut pass usize = 0; pass < DESTRUCTOR_ITERATIONS; pass += 1 {
		let mut ran_any = false;
		for let mut i usize = 0; i < MAX_KEYS; i += 1 {
			let val ?*mut u8 = slots.values[i];
			let slot_gen = slots.gens[i];
			if val != null && slot_gen != 0 {
				g_key_lock.lock();
				let state = @atomic.load(&g_key_states[i], acquire);
				let dtor_addr = g_key_dtors[i];
				g_key_lock.unlock();

				if (state & 1) == 1 && (state >> 1) == slot_gen {
					slots.values[i] = null;
					if dtor_addr != 0 {
						let dtor_ptr ?*u8 = dtor_addr cast ?*u8;
						if dtor_ptr != null {
							let dtor fn(*mut u8) = dtor_ptr cast _;
							dtor(val);
							ran_any = true;
						}
					}
				} else {
					slots.values[i] = null;
					slots.gens[i] = 0;
				}
			}
		}
		if !ran_any {
			break;
		}
	}

	g_slots_lock.lock();
	thread_slots.remove(slots);
	g_slots_lock.unlock();
	std.arch.mem.free(slots cast *u8, std.mem.page.SIZE);
}
