mod bind.sdl.mouse;
import "./sdl.sl";
import "./window.sl";

$[fn.abi(c), link.name]
extern fn SDL_GetMouseState(x *mut f32, y *mut f32) bind.sdl.MouseButtonMask;

$[fn.abi(c), link.name]
extern fn SDL_GetGlobalMouseState(x *mut f32, y *mut f32) bind.sdl.MouseButtonMask;

$[fn.abi(c), link.name]
extern fn SDL_GetRelativeMouseState(x *mut f32, y *mut f32) bind.sdl.MouseButtonMask;

$[fn.abi(c), link.name]
extern fn SDL_WarpMouseInWindow(window *opaque, x f32, y f32);

$[fn.abi(c), link.name]
extern fn SDL_SetWindowRelativeMouseMode(window *opaque, enabled bool) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetWindowRelativeMouseMode(window *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_CaptureMouse(enabled bool) bool;

$[fn.abi(c), link.name]
extern fn SDL_ShowCursor() bool;

$[fn.abi(c), link.name]
extern fn SDL_HideCursor() bool;

$[fn.abi(c), link.name]
extern fn SDL_CursorVisible() bool;

/// Returns mouse coordinates relative to the focused window and button state.
pub fn state(x *mut f32, y *mut f32) bind.sdl.MouseButtonMask { SDL_GetMouseState(x, y) }

/// Returns global mouse coordinates and button state.
pub fn global_state(x *mut f32, y *mut f32) bind.sdl.MouseButtonMask {
	SDL_GetGlobalMouseState(x, y)
}

/// Relative mouse helpers.
pub mod relative {
	/// Returns relative mouse movement and button state since the previous query.
	pub fn state(x *mut f32, y *mut f32) bind.sdl.MouseButtonMask {
		SDL_GetRelativeMouseState(x, y)
	}

	/// Reports whether relative mouse mode is enabled for a window.
	pub fn mode(win *bind.sdl.window.Window) bool {
		SDL_GetWindowRelativeMouseMode(win.handle)
	}
}

/// Moves the mouse pointer within a window.
pub fn warp(win *bind.sdl.window.Window, x f32, y f32) { SDL_WarpMouseInWindow(win.handle, x, y); }

/// Enables or disables relative mouse mode for a window.
pub fn set_relative_mode(win *bind.sdl.window.Window, enabled bool) bool {
	SDL_SetWindowRelativeMouseMode(win.handle, enabled)
}

/// Enables or disables mouse capture.
pub fn capture(enabled bool) bool { SDL_CaptureMouse(enabled) }

/// Cursor visibility helpers.
pub mod cursor {
	/// Shows the mouse cursor.
	pub fn show() bool { SDL_ShowCursor() }

	/// Hides the mouse cursor.
	pub fn hide() bool { SDL_HideCursor() }
}

/// Reports whether the mouse cursor is visible.
pub fn cursor_visible() bool { SDL_CursorVisible() }
