mod bind.raylib.window;
import "./raylib.sl";
import "./textures.sl";

$[fn.abi(c), link.name]
extern fn InitWindow(width i32, height i32, title [*]u8);

$[fn.abi(c), link.name]
extern fn CloseWindow();

$[fn.abi(c), link.name]
extern fn WindowShouldClose() bool;

$[fn.abi(c), link.name]
extern fn IsWindowReady() bool;

$[fn.abi(c), link.name]
extern fn IsWindowFullscreen() bool;

$[fn.abi(c), link.name]
extern fn IsWindowHidden() bool;

$[fn.abi(c), link.name]
extern fn IsWindowMinimized() bool;

$[fn.abi(c), link.name]
extern fn IsWindowMaximized() bool;

$[fn.abi(c), link.name]
extern fn IsWindowFocused() bool;

$[fn.abi(c), link.name]
extern fn IsWindowResized() bool;

$[fn.abi(c), link.name]
extern fn IsWindowState(flag bind.raylib.ConfigFlags) bool;

$[fn.abi(c), link.name]
extern fn SetWindowState(flags bind.raylib.ConfigFlags);

$[fn.abi(c), link.name]
extern fn ClearWindowState(flags bind.raylib.ConfigFlags);

$[fn.abi(c), link.name]
extern fn ToggleFullscreen();

$[fn.abi(c), link.name]
extern fn ToggleBorderlessWindowed();

$[fn.abi(c), link.name]
extern fn MaximizeWindow();

$[fn.abi(c), link.name]
extern fn MinimizeWindow();

$[fn.abi(c), link.name]
extern fn RestoreWindow();

$[fn.abi(c), link.name]
extern fn SetWindowIcon(image bind.raylib.textures.Image);

$[fn.abi(c), link.name]
extern fn SetWindowIcons(images [*]bind.raylib.textures.Image, count i32);

$[fn.abi(c), link.name]
extern fn SetWindowTitle(title [*]u8);

$[fn.abi(c), link.name]
extern fn SetWindowPosition(x i32, y i32);

$[fn.abi(c), link.name]
extern fn SetWindowMonitor(monitor i32);

$[fn.abi(c), link.name]
extern fn SetWindowMinSize(width i32, height i32);

$[fn.abi(c), link.name]
extern fn SetWindowMaxSize(width i32, height i32);

$[fn.abi(c), link.name]
extern fn SetWindowSize(width i32, height i32);

$[fn.abi(c), link.name]
extern fn SetWindowOpacity(opacity f32);

$[fn.abi(c), link.name]
extern fn SetWindowFocused();

$[fn.abi(c), link.name]
extern fn GetWindowHandle() ?*mut opaque;

$[fn.abi(c), link.name]
extern fn GetScreenWidth() i32;

$[fn.abi(c), link.name]
extern fn GetScreenHeight() i32;

$[fn.abi(c), link.name]
extern fn GetRenderWidth() i32;

$[fn.abi(c), link.name]
extern fn GetRenderHeight() i32;

$[fn.abi(c), link.name]
extern fn GetMonitorCount() i32;

$[fn.abi(c), link.name]
extern fn GetCurrentMonitor() i32;

$[fn.abi(c), link.name]
extern fn GetMonitorPosition(monitor i32) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetMonitorWidth(monitor i32) i32;

$[fn.abi(c), link.name]
extern fn GetMonitorHeight(monitor i32) i32;

$[fn.abi(c), link.name]
extern fn GetMonitorPhysicalWidth(monitor i32) i32;

$[fn.abi(c), link.name]
extern fn GetMonitorPhysicalHeight(monitor i32) i32;

$[fn.abi(c), link.name]
extern fn GetMonitorRefreshRate(monitor i32) i32;

$[fn.abi(c), link.name]
extern fn GetWindowPosition() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetWindowScaleDPI() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetMonitorName(monitor i32) ?[*]u8;

$[fn.abi(c), link.name]
extern fn SetClipboardText(text [*]u8);

$[fn.abi(c), link.name]
extern fn GetClipboardText() ?[*]u8;

$[fn.abi(c), link.name]
extern fn GetClipboardImage() bind.raylib.textures.Image;

$[fn.abi(c), link.name]
extern fn EnableEventWaiting();

$[fn.abi(c), link.name]
extern fn DisableEventWaiting();

/// Initializes the application window and OpenGL context.
pub fn init(width i32, height i32, title [*]u8) {
	InitWindow(width, height, title);
}

/// Closes the window and unloads the OpenGL context.
pub fn close() {
	CloseWindow();
}

/// Reports whether the user requested closing the window or pressed the exit key.
pub fn should_close() bool {
	WindowShouldClose()
}

/// Reports whether the window was initialized successfully.
pub fn is_ready() bool {
	IsWindowReady()
}

/// Reports whether the window is currently in fullscreen mode.
pub fn is_fullscreen() bool {
	IsWindowFullscreen()
}

/// Reports whether the window is currently hidden.
pub fn is_hidden() bool {
	IsWindowHidden()
}

/// Reports whether the window is currently minimized.
pub fn is_minimized() bool {
	IsWindowMinimized()
}

/// Reports whether the window is currently maximized.
pub fn is_maximized() bool {
	IsWindowMaximized()
}

/// Reports whether the window currently has input focus.
pub fn is_focused() bool {
	IsWindowFocused()
}

/// Reports whether the window was resized during the last frame.
pub fn is_resized() bool {
	IsWindowResized()
}

/// Reports whether `flag` is enabled in the current window state.
pub fn is_state(flag bind.raylib.ConfigFlags) bool {
	IsWindowState(flag)
}

/// Enables the specified window configuration flags.
pub fn set_state(flags bind.raylib.ConfigFlags) {
	SetWindowState(flags);
}

/// Clears the specified window configuration flags.
pub fn clear_state(flags bind.raylib.ConfigFlags) {
	ClearWindowState(flags);
}

/// Toggles between fullscreen and windowed mode.
pub fn toggle_fullscreen() {
	ToggleFullscreen();
}

/// Toggles between borderless windowed mode and normal windowed mode.
pub fn toggle_borderless_windowed() {
	ToggleBorderlessWindowed();
}

/// Maximizes the window if it is resizable.
pub fn maximize() {
	MaximizeWindow();
}

/// Minimizes (iconifies) the window if it is resizable.
pub fn minimize() {
	MinimizeWindow();
}

/// Restores a minimized or maximized window.
pub fn restore() {
	RestoreWindow();
}

/// Returns the platform-native window handle, or null.
pub fn handle() ?*mut opaque {
	GetWindowHandle()
}

/// Returns the current screen width in screen coordinates.
pub fn screen_width() i32 {
	GetScreenWidth()
}

/// Returns the current screen height in screen coordinates.
pub fn screen_height() i32 {
	GetScreenHeight()
}

/// Returns the current render width in physical pixels (accounting for HiDPI).
pub fn render_width() i32 {
	GetRenderWidth()
}

/// Returns the current render height in physical pixels (accounting for HiDPI).
pub fn render_height() i32 {
	GetRenderHeight()
}

/// Returns the window's top-left position on the monitor.
pub fn position() bind.raylib.Vector2 {
	GetWindowPosition()
}

/// Returns the window's DPI scaling factor along X and Y.
pub fn scale_dpi() bind.raylib.Vector2 {
	GetWindowScaleDPI()
}

/// Enables blocking event waiting on `draw.end`.
pub fn enable_event_waiting() {
	EnableEventWaiting();
}

/// Disables blocking event waiting on `draw.end`.
pub fn disable_event_waiting() {
	DisableEventWaiting();
}

/// Window property setters.
pub mod set {
	/// Sets the window icon from a single RGBA 32-bit image.
	pub fn icon(image bind.raylib.textures.Image) {
		SetWindowIcon(image);
	}

	/// Sets multiple window icon sizes from an array of RGBA 32-bit images.
	pub fn icons(images [*]bind.raylib.textures.Image, count i32) {
		SetWindowIcons(images, count);
	}

	/// Sets the window title bar text.
	pub fn title(title [*]u8) {
		SetWindowTitle(title);
	}

	/// Moves the window to `(x, y)` in screen coordinates.
	pub fn position(x i32, y i32) {
		SetWindowPosition(x, y);
	}

	/// Moves the window to the monitor at index `index`.
	pub fn monitor(index i32) {
		SetWindowMonitor(index);
	}

	/// Sets the minimum resizable window dimensions.
	pub fn min_size(width i32, height i32) {
		SetWindowMinSize(width, height);
	}

	/// Sets the maximum resizable window dimensions.
	pub fn max_size(width i32, height i32) {
		SetWindowMaxSize(width, height);
	}

	/// Resizes the window to `width`x`height`.
	pub fn size(width i32, height i32) {
		SetWindowSize(width, height);
	}

	/// Sets the window opacity (`0.0` transparent to `1.0` opaque).
	pub fn opacity(opacity f32) {
		SetWindowOpacity(opacity);
	}

	/// Requests input focus for the window.
	pub fn focused() {
		SetWindowFocused();
	}
}

/// Connected display monitor query helpers.
pub mod monitor {
	/// Returns the number of connected monitors.
	pub fn count() i32 {
		GetMonitorCount()
	}

	/// Returns the index of the monitor currently containing the window.
	pub fn current() i32 {
		GetCurrentMonitor()
	}

	/// Returns the desktop origin of `index`.
	pub fn position(index i32) bind.raylib.Vector2 {
		GetMonitorPosition(index)
	}

	/// Returns the current video mode width of `index` in pixels.
	pub fn width(index i32) i32 {
		GetMonitorWidth(index)
	}

	/// Returns the current video mode height of `index` in pixels.
	pub fn height(index i32) i32 {
		GetMonitorHeight(index)
	}

	/// Returns the physical width of `index` in millimetres.
	pub fn physical_width(index i32) i32 {
		GetMonitorPhysicalWidth(index)
	}

	/// Returns the physical height of `index` in millimetres.
	pub fn physical_height(index i32) i32 {
		GetMonitorPhysicalHeight(index)
	}

	/// Returns the refresh rate of `index` in Hz.
	pub fn refresh_rate(index i32) i32 {
		GetMonitorRefreshRate(index)
	}

	/// Returns the UTF-8 human-readable name of `index`, or null.
	pub fn name(index i32) ?[*]u8 {
		GetMonitorName(index)
	}
}

/// System clipboard text and image helpers.
pub mod clipboard {
	/// Replaces the system clipboard text content.
	pub fn set_text(content [*]u8) {
		SetClipboardText(content);
	}

	/// Returns the current system clipboard text content, or null.
	pub fn text() ?[*]u8 {
		GetClipboardText()
	}

	/// Returns the current system clipboard image content.
	$!diag.discard("unload clipboard Image")
	pub fn image() bind.raylib.textures.Image {
		GetClipboardImage()
	}
}
