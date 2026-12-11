mod bind.sdl.key;
import "./sdl.sl";

$[fn.abi(c), link.name]
extern fn SDL_GetKeyboardState(numkeys *mut i32) ?[*]bool;

$[fn.abi(c), link.name]
extern fn SDL_GetModState() bind.sdl.Keymod;

$[fn.abi(c), link.name]
extern fn SDL_SetModState(modstate bind.sdl.Keymod);

$[fn.abi(c), link.name]
extern fn SDL_GetKeyFromScancode(
	scancode bind.sdl.Scancode,
	modstate bind.sdl.Keymod,
	key_event bool
) u32;

$[fn.abi(c), link.name]
extern fn SDL_GetScancodeFromKey(key u32, modstate *mut bind.sdl.Keymod) bind.sdl.Scancode;

$[fn.abi(c), link.name]
extern fn SDL_GetScancodeFromName(name [*]u8) bind.sdl.Scancode;

$[fn.abi(c), link.name]
extern fn SDL_GetScancodeName(scancode bind.sdl.Scancode) [*]u8;

$[fn.abi(c), link.name]
extern fn SDL_GetKeyName(key u32) [*]u8;

$[fn.abi(c), link.name]
extern fn SDL_GetKeyFromName(name [*]u8) u32;

$[fn.abi(c), link.name]
extern fn SDL_StartTextInput(window *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_StopTextInput(window *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_TextInputActive(window *opaque) bool;

/// Reports whether a physical key is currently held down.
pub fn down(scancode bind.sdl.Scancode) bool {
	let mut numkeys i32;
	let state = SDL_GetKeyboardState(&numkeys);
	let code = scancode cast i32;
	if state == null || numkeys <= 0 || code < 0 || code >= numkeys { return false; }
	state[code cast u32]
}

/// Reports whether the key identified by name is currently held down.
pub fn down_name(name [*]u8) bool {
	let resolved = SDL_GetScancodeFromName(name);
	if resolved cast i32 <= 0 { return false; }
	down(resolved)
}

/// Scancode lookup helpers.
pub mod from {
	/// Converts a key name to an SDL scancode.
	pub fn name(name [*]u8) bind.sdl.Scancode { SDL_GetScancodeFromName(name) }

	/// Converts a keycode and modifiers to an SDL scancode.
	pub fn key(key u32, modstate *mut bind.sdl.Keymod) bind.sdl.Scancode {
		SDL_GetScancodeFromKey(key, modstate)
	}
}

/// Returns the name associated with an SDL scancode.
pub fn name(scancode bind.sdl.Scancode) [*]u8 { SDL_GetScancodeName(scancode) }

/// Keycode lookup and naming helpers.
pub mod keycode {
	/// Keycode lookup helpers.
	pub mod from {
		/// Converts a scancode and modifiers to a keycode.
		pub fn scancode(
			scancode bind.sdl.Scancode,
			modstate bind.sdl.Keymod,
			key_event bool
		) u32 {
			SDL_GetKeyFromScancode(scancode, modstate, key_event)
		}

		/// Converts a key name to a keycode.
		pub fn name(name [*]u8) u32 { SDL_GetKeyFromName(name) }
	}

	/// Returns the name associated with a keycode.
	pub fn name(key u32) [*]u8 { SDL_GetKeyName(key) }
}

/// Returns the current keyboard modifier state.
pub fn modifiers() bind.sdl.Keymod { SDL_GetModState() }

/// Sets the current keyboard modifier state.
pub fn set_modifiers(modstate bind.sdl.Keymod) { SDL_SetModState(modstate); }

/// Text input helpers.
pub mod text_input {
	/// Begins text input for a window.
	pub fn start(window *opaque) bool { SDL_StartTextInput(window) }

	/// Stops text input for a window.
	pub fn stop(window *opaque) bool { SDL_StopTextInput(window) }

	/// Reports whether text input is active for a window.
	pub fn active(window *opaque) bool { SDL_TextInputActive(window) }
}
