mod bind.sdl.clipboard;

$[fn.abi(c), link.name]
extern fn SDL_SetClipboardText(text [*]u8) bool;

$[fn.abi(c), link.name]
extern fn SDL_GetClipboardText() [*]u8;

$[fn.abi(c), link.name]
extern fn SDL_HasClipboardText() bool;

/// Clipboard text helpers.
pub mod text {
	/// Replaces the system clipboard text.
	pub fn set(text [*]u8) bool { SDL_SetClipboardText(text) }

	/// Returns a newly allocated copy of the system clipboard text.
	$!diag.discard("free returned string with SDL_free")
	pub fn get() [*]u8 { SDL_GetClipboardText() }

	/// Reports whether the system clipboard contains text.
	pub fn has() bool { SDL_HasClipboardText() }
}
