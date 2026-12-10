mod front.aosoa;
import "front/log.sl";
import "front/token.sl";
import "std/io.sl";
import "std/mem.sl";
import "std/proc.sl";

/// Arena allocation helpers.
pub mod arena_mem {
	/// Allocates 16-byte-aligned storage or aborts if the arena cannot grow.
	pub fn alloc(arena *mut NodeArena, size usize) *mut u8 {
		let raw ?*mut u8 = try_alloc(arena, size);
		if raw != null {
			return raw;
		}
		std.proc.abort();
		unreachable;
	}

	/// Attempts to allocate 16-byte-aligned storage from the arena.
	pub fn try_alloc(arena *mut NodeArena, size usize) ?*mut u8 {
		arena.alloc(size, 16)
	}
}
