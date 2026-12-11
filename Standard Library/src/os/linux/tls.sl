mod std.os.tls;
import "std/err.sl";
import "std/os/sys/tls.sl";
import "std/sync/mutex.sl";
import "std/tls/elf.sl";

let mut g_image std.tls.elf.Image;
let mut g_image_lock std.sync.Mutex;
let mut g_image_ready u32;

fn ensure_image(argc usize = 0, argv ?**u8 = null) {
	if @atomic.load(&g_image_ready, acquire) != 0 {
		return;
	}
	g_image_lock.lock();
	if @atomic.load(&g_image_ready, relaxed) == 0 {
		g_image = if argv == null {
			std.tls.elf.find_proc()
		} else {
			std.tls.elf.find(argc, argv)
		};
		@atomic.store(&g_image_ready, 1, release);
	}
	g_image_lock.unlock();
}

/// Returns the current thread pointer for the calling thread.
$opt.inline
pub export fn get() usize {
	std.os.sys.tls.get()
}

/// Sets the current thread pointer for the calling thread.
$opt.inline
pub export fn set(tp usize) bool {
	std.os.sys.tls.set(tp)
}

/// Allocates and initializes a static TLS block + TCB for a new thread.
pub export fn alloc() std.err.Result<usize, std.err.Code> {
	ensure_image();
	std.os.sys.tls.alloc_block(&g_image)
}

/// Releases a TLS block previously allocated by `alloc`.
pub export fn free(tp usize) {
	std.os.sys.tls.free(tp);
}

/// Initializes TLS for the calling thread if not already set.
pub export fn init(argc usize = 0, argv ?**u8 = null) std.err.Code {
	ensure_image(argc, argv);
	if get() != 0 {
		return .Success;
	}
	match std.os.sys.tls.alloc_block(&g_image) {
		.Ok(tp) => {
			if !set(tp) {
				free(tp);
				return .OperationNotPermitted;
			}
			.Success
		}
		.Err(e) => e
	}
}
