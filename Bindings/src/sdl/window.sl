mod bind.sdl.window;
import "./sdl.sl";
import "std/err.sl";

$[fn.abi(c), link.name]
extern fn SDL_CreateWindow(title [*]u8, width i32, height i32, flags bind.sdl.WindowFlags) ?*opaque;

$[fn.abi(c), link.name]
extern fn SDL_DestroyWindow(window *opaque);

$[fn.abi(c), link.name]
extern fn SDL_GetWindowID(window *opaque) u32;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowFromID(id u32) ?*opaque;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowFlags(window *opaque) bind.sdl.WindowFlags;

$[fn.abi(c), link.name]
extern fn SDL_SetWindowTitle(window *opaque, title [*]u8) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowTitle(window *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn SDL_SetWindowPosition(window *opaque, x i32, y i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowPosition(window *opaque, x *mut i32, y *mut i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetWindowSize(window *opaque, width i32, height i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowSize(window *opaque, width *mut i32, height *mut i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowSizeInPixels(window *opaque, width *mut i32, height *mut i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetWindowResizable(window *opaque, resizable bool) bool;

$[fn.abi(c), link.name]
extern fn SDL_ShowWindow(window *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_HideWindow(window *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetWindowFullscreen(window *opaque, fullscreen bool) bool;

/// Managed handle wrapping an SDL_Window pointer.
pub struct Window {
	pub handle *opaque
}

impl bind.sdl.Disposable for Window {
	fn destroy(self *Self) {
		SDL_DestroyWindow(self.handle);
	}
}

/// Creates a window with the requested title, size, and flags.
pub fn create(
	title [*]u8,
	width i32,
	height i32,
	flags bind.sdl.WindowFlags
) std.err.Option<Window> {
	let raw = SDL_CreateWindow(title, width, height, flags);
	if raw == null {
		return .None;
	}
	.Some(wrap(raw))
}

/// Wraps a raw SDL_Window pointer in a Window handle.
pub fn wrap(raw *opaque) Window {
	.{ handle = raw }
}

/// Returns a window's SDL identifier.
pub fn id(win *Window) u32 { SDL_GetWindowID(win.handle) }

/// Looks up a window by its SDL identifier.
pub fn from_id(id u32) std.err.Option<Window> {
	let raw = SDL_GetWindowFromID(id);
	if raw == null {
		return .None;
	}
	.Some(wrap(raw))
}

/// Returns a window's current flags.
pub fn flags(win *Window) bind.sdl.WindowFlags { SDL_GetWindowFlags(win.handle) }

/// Window property setters.
pub mod set {
	/// Sets a window's title.
	pub fn title(win *Window, title [*]u8) bool { SDL_SetWindowTitle(win.handle, title) }

	/// Sets a window's position.
	pub fn position(win *Window, x i32, y i32) bool { SDL_SetWindowPosition(win.handle, x, y) }

	/// Sets a window's size.
	pub fn size(win *Window, width i32, height i32) bool {
		SDL_SetWindowSize(win.handle, width, height)
	}

	/// Enables or disables window resizing.
	pub fn resizable(win *Window, resizable bool) bool {
		SDL_SetWindowResizable(win.handle, resizable)
	}

	/// Enables or disables fullscreen mode.
	pub fn fullscreen(win *Window, fullscreen bool) bool {
		SDL_SetWindowFullscreen(win.handle, fullscreen)
	}
}

/// Returns a window's title.
pub fn title(win *Window) [*]u8 { SDL_GetWindowTitle(win.handle) }

/// Retrieves a window's position.
pub fn position(win *Window, x *mut i32, y *mut i32) bool {
	SDL_GetWindowPosition(win.handle, x, y)
}

/// Retrieves a window's size in screen coordinates.
pub fn size(win *Window, width *mut i32, height *mut i32) bool {
	SDL_GetWindowSize(win.handle, width, height)
}

/// Retrieves a window's drawable size in pixels.
pub fn size_in_pixels(win *Window, width *mut i32, height *mut i32) bool {
	SDL_GetWindowSizeInPixels(win.handle, width, height)
}

/// Shows a window.
pub fn show(win *Window) bool { SDL_ShowWindow(win.handle) }

/// Hides a window.
pub fn hide(win *Window) bool { SDL_HideWindow(win.handle) }
