mod bind.raylib.input;
import "./raylib.sl";

$[fn.abi(c), link.name]
extern fn ShowCursor();

$[fn.abi(c), link.name]
extern fn HideCursor();

$[fn.abi(c), link.name]
extern fn IsCursorHidden() bool;

$[fn.abi(c), link.name]
extern fn EnableCursor();

$[fn.abi(c), link.name]
extern fn DisableCursor();

$[fn.abi(c), link.name]
extern fn IsCursorOnScreen() bool;

$[fn.abi(c), link.name]
extern fn IsKeyPressed(key bind.raylib.KeyboardKey) bool;

$[fn.abi(c), link.name]
extern fn IsKeyPressedRepeat(key bind.raylib.KeyboardKey) bool;

$[fn.abi(c), link.name]
extern fn IsKeyDown(key bind.raylib.KeyboardKey) bool;

$[fn.abi(c), link.name]
extern fn IsKeyReleased(key bind.raylib.KeyboardKey) bool;

$[fn.abi(c), link.name]
extern fn IsKeyUp(key bind.raylib.KeyboardKey) bool;

$[fn.abi(c), link.name]
extern fn GetKeyPressed() bind.raylib.KeyboardKey;

$[fn.abi(c), link.name]
extern fn GetCharPressed() i32;

$[fn.abi(c), link.name]
extern fn GetKeyName(key bind.raylib.KeyboardKey) ?[*]u8;

$[fn.abi(c), link.name]
extern fn SetExitKey(key bind.raylib.KeyboardKey);

$[fn.abi(c), link.name]
extern fn IsGamepadAvailable(gamepad i32) bool;

$[fn.abi(c), link.name]
extern fn GetGamepadName(gamepad i32) ?[*]u8;

$[fn.abi(c), link.name]
extern fn IsGamepadButtonPressed(gamepad i32, button bind.raylib.GamepadButton) bool;

$[fn.abi(c), link.name]
extern fn IsGamepadButtonDown(gamepad i32, button bind.raylib.GamepadButton) bool;

$[fn.abi(c), link.name]
extern fn IsGamepadButtonReleased(gamepad i32, button bind.raylib.GamepadButton) bool;

$[fn.abi(c), link.name]
extern fn IsGamepadButtonUp(gamepad i32, button bind.raylib.GamepadButton) bool;

$[fn.abi(c), link.name]
extern fn GetGamepadButtonPressed() bind.raylib.GamepadButton;

$[fn.abi(c), link.name]
extern fn GetGamepadAxisCount(gamepad i32) i32;

$[fn.abi(c), link.name]
extern fn GetGamepadAxisMovement(gamepad i32, axis bind.raylib.GamepadAxis) f32;

$[fn.abi(c), link.name]
extern fn SetGamepadMappings(mappings [*]u8) i32;

$[fn.abi(c), link.name]
extern fn SetGamepadVibration(gamepad i32, left_motor f32, right_motor f32, duration f32);

$[fn.abi(c), link.name]
extern fn IsMouseButtonPressed(button bind.raylib.MouseButton) bool;

$[fn.abi(c), link.name]
extern fn IsMouseButtonDown(button bind.raylib.MouseButton) bool;

$[fn.abi(c), link.name]
extern fn IsMouseButtonReleased(button bind.raylib.MouseButton) bool;

$[fn.abi(c), link.name]
extern fn IsMouseButtonUp(button bind.raylib.MouseButton) bool;

$[fn.abi(c), link.name]
extern fn GetMouseX() i32;

$[fn.abi(c), link.name]
extern fn GetMouseY() i32;

$[fn.abi(c), link.name]
extern fn GetMousePosition() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetMouseDelta() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn SetMousePosition(x i32, y i32);

$[fn.abi(c), link.name]
extern fn SetMouseOffset(offset_x i32, offset_y i32);

$[fn.abi(c), link.name]
extern fn SetMouseScale(scale_x f32, scale_y f32);

$[fn.abi(c), link.name]
extern fn GetMouseWheelMove() f32;

$[fn.abi(c), link.name]
extern fn GetMouseWheelMoveV() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn SetMouseCursor(cursor bind.raylib.MouseCursor);

$[fn.abi(c), link.name]
extern fn GetTouchX() i32;

$[fn.abi(c), link.name]
extern fn GetTouchY() i32;

$[fn.abi(c), link.name]
extern fn GetTouchPosition(index i32) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetTouchPointId(index i32) i32;

$[fn.abi(c), link.name]
extern fn GetTouchPointCount() i32;

$[fn.abi(c), link.name]
extern fn SetGesturesEnabled(flags bind.raylib.Gesture);

$[fn.abi(c), link.name]
extern fn IsGestureDetected(gesture bind.raylib.Gesture) bool;

$[fn.abi(c), link.name]
extern fn GetGestureDetected() bind.raylib.Gesture;

$[fn.abi(c), link.name]
extern fn GetGestureHoldDuration() f32;

$[fn.abi(c), link.name]
extern fn GetGestureDragVector() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetGestureDragAngle() f32;

$[fn.abi(c), link.name]
extern fn GetGesturePinchVector() bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetGesturePinchAngle() f32;

/// Cursor visibility and lock helpers.
pub mod cursor {
	/// Shows the mouse cursor.
	pub fn show() {
		ShowCursor();
	}

	/// Hides the mouse cursor.
	pub fn hide() {
		HideCursor();
	}

	/// Reports whether the mouse cursor is currently hidden.
	pub fn is_hidden() bool {
		IsCursorHidden()
	}

	/// Enables (unlocks) the mouse cursor.
	pub fn enable() {
		EnableCursor();
	}

	/// Disables (locks) the mouse cursor.
	pub fn disable() {
		DisableCursor();
	}

	/// Reports whether the mouse cursor is inside the window bounds.
	pub fn is_on_screen() bool {
		IsCursorOnScreen()
	}
}

/// Keyboard input helpers.
pub mod key {
	/// Reports whether `k` was pressed once this frame.
	pub fn is_pressed(k bind.raylib.KeyboardKey) bool {
		IsKeyPressed(k)
	}

	/// Reports whether `k` triggered a repeat press event.
	pub fn is_pressed_repeat(k bind.raylib.KeyboardKey) bool {
		IsKeyPressedRepeat(k)
	}

	/// Reports whether `k` is currently held down.
	pub fn is_down(k bind.raylib.KeyboardKey) bool {
		IsKeyDown(k)
	}

	/// Reports whether `k` was released once this frame.
	pub fn is_released(k bind.raylib.KeyboardKey) bool {
		IsKeyReleased(k)
	}

	/// Reports whether `k` is currently not pressed.
	pub fn is_up(k bind.raylib.KeyboardKey) bool {
		IsKeyUp(k)
	}

	/// Pops the next queued keycode, or returns `.Null` when the queue is empty.
	pub fn pressed() bind.raylib.KeyboardKey {
		GetKeyPressed()
	}

	/// Pops the next queued Unicode character codepoint, or returns 0 when empty.
	pub fn char_pressed() i32 {
		GetCharPressed()
	}

	/// Returns the layout-specific name of `k`, or null if unavailable.
	pub fn name(k bind.raylib.KeyboardKey) ?[*]u8 {
		GetKeyName(k)
	}

	/// Sets the key that triggers `window.should_close` (default is `.Escape`).
	pub fn set_exit(k bind.raylib.KeyboardKey) {
		SetExitKey(k);
	}
}

/// Gamepad input helpers.
pub mod gamepad {
	/// Reports whether the gamepad at `index` is connected.
	pub fn is_available(index i32) bool {
		IsGamepadAvailable(index)
	}

	/// Returns the internal name of the gamepad at `index`, or null.
	pub fn name(index i32) ?[*]u8 {
		GetGamepadName(index)
	}

	/// Reports whether `button` on gamepad `index` was pressed once this frame.
	pub fn is_button_pressed(index i32, button bind.raylib.GamepadButton) bool {
		IsGamepadButtonPressed(index, button)
	}

	/// Reports whether `button` on gamepad `index` is currently held down.
	pub fn is_button_down(index i32, button bind.raylib.GamepadButton) bool {
		IsGamepadButtonDown(index, button)
	}

	/// Reports whether `button` on gamepad `index` was released once this frame.
	pub fn is_button_released(index i32, button bind.raylib.GamepadButton) bool {
		IsGamepadButtonReleased(index, button)
	}

	/// Reports whether `button` on gamepad `index` is not pressed.
	pub fn is_button_up(index i32, button bind.raylib.GamepadButton) bool {
		IsGamepadButtonUp(index, button)
	}

	/// Returns the last gamepad button pressed across connected controllers.
	pub fn button_pressed() bind.raylib.GamepadButton {
		GetGamepadButtonPressed()
	}

	/// Returns the number of analog axes on gamepad `index`.
	pub fn axis_count(index i32) i32 {
		GetGamepadAxisCount(index)
	}

	/// Returns the normalized movement value of `axis` on gamepad `index`.
	pub fn axis_movement(index i32, axis bind.raylib.GamepadAxis) f32 {
		GetGamepadAxisMovement(index, axis)
	}

	/// Loads SDL_GameControllerDB mappings from `mappings`.
	pub fn set_mappings(mappings [*]u8) i32 {
		SetGamepadMappings(mappings)
	}

	/// Sets left and right vibration motor intensities for `duration` seconds.
	pub fn set_vibration(index i32, left_motor f32, right_motor f32, duration f32) {
		SetGamepadVibration(index, left_motor, right_motor, duration);
	}
}

/// Mouse input helpers.
pub mod mouse {
	/// Reports whether `button` was pressed once this frame.
	pub fn is_pressed(button bind.raylib.MouseButton) bool {
		IsMouseButtonPressed(button)
	}

	/// Reports whether `button` is currently held down.
	pub fn is_down(button bind.raylib.MouseButton) bool {
		IsMouseButtonDown(button)
	}

	/// Reports whether `button` was released once this frame.
	pub fn is_released(button bind.raylib.MouseButton) bool {
		IsMouseButtonReleased(button)
	}

	/// Reports whether `button` is currently not pressed.
	pub fn is_up(button bind.raylib.MouseButton) bool {
		IsMouseButtonUp(button)
	}

	/// Returns the mouse X coordinate in screen space.
	pub fn x() i32 {
		GetMouseX()
	}

	/// Returns the mouse Y coordinate in screen space.
	pub fn y() i32 {
		GetMouseY()
	}

	/// Returns the mouse position vector in screen space.
	pub fn position() bind.raylib.Vector2 {
		GetMousePosition()
	}

	/// Returns mouse movement delta since the previous frame.
	pub fn delta() bind.raylib.Vector2 {
		GetMouseDelta()
	}

	/// Moves the mouse cursor to `(pos_x, pos_y)`.
	pub fn set_position(pos_x i32, pos_y i32) {
		SetMousePosition(pos_x, pos_y);
	}

	/// Sets a coordinate offset applied to mouse queries.
	pub fn set_offset(offset_x i32, offset_y i32) {
		SetMouseOffset(offset_x, offset_y);
	}

	/// Sets scaling factors applied to mouse queries.
	pub fn set_scale(scale_x f32, scale_y f32) {
		SetMouseScale(scale_x, scale_y);
	}

	/// Returns the larger of horizontal or vertical mouse wheel movement.
	pub fn wheel_move() f32 {
		GetMouseWheelMove()
	}

	/// Returns both horizontal and vertical mouse wheel movement.
	pub fn wheel_move_v() bind.raylib.Vector2 {
		GetMouseWheelMoveV()
	}

	/// Changes the active system mouse cursor shape.
	pub fn set_cursor(cursor_shape bind.raylib.MouseCursor) {
		SetMouseCursor(cursor_shape);
	}
}

/// Touch input helpers.
pub mod touch {
	/// Returns touch position X for touch point 0.
	pub fn x() i32 {
		GetTouchX()
	}

	/// Returns touch position Y for touch point 0.
	pub fn y() i32 {
		GetTouchY()
	}

	/// Returns touch position for touch point `index`.
	pub fn position(index i32) bind.raylib.Vector2 {
		GetTouchPosition(index)
	}

	/// Returns the platform touch identifier for touch point `index`.
	pub fn point_id(index i32) i32 {
		GetTouchPointId(index)
	}

	/// Returns the number of active touch points.
	pub fn point_count() i32 {
		GetTouchPointCount()
	}
}

/// Touch gesture detection helpers.
pub mod gesture {
	/// Enables recognition for the specified gesture bitmask.
	pub fn set_enabled(flags bind.raylib.Gesture) {
		SetGesturesEnabled(flags);
	}

	/// Reports whether `g` was detected.
	pub fn is_detected(g bind.raylib.Gesture) bool {
		IsGestureDetected(g)
	}

	/// Returns the latest detected gesture flag.
	pub fn detected() bind.raylib.Gesture {
		GetGestureDetected()
	}

	/// Returns the current hold gesture duration in seconds.
	pub fn hold_duration() f32 {
		GetGestureHoldDuration()
	}

	/// Returns the current drag gesture vector.
	pub fn drag_vector() bind.raylib.Vector2 {
		GetGestureDragVector()
	}

	/// Returns the current drag gesture angle in degrees.
	pub fn drag_angle() f32 {
		GetGestureDragAngle()
	}

	/// Returns the current pinch gesture delta vector.
	pub fn pinch_vector() bind.raylib.Vector2 {
		GetGesturePinchVector()
	}

	/// Returns the current pinch gesture angle in degrees.
	pub fn pinch_angle() f32 {
		GetGesturePinchAngle()
	}
}
