mod bind.sdl.filesystem;

$[fn.abi(c), link.name]
extern fn SDL_GetBasePath() [*]u8;

$[fn.abi(c), link.name]
extern fn SDL_GetPrefPath(organization [*]u8, application [*]u8) [*]u8;

/// Filesystem path helpers.
pub mod path {
	/// Returns the directory containing the application executable.
	pub fn base() [*]u8 { SDL_GetBasePath() }

	/// Returns the per-user preference directory for an application.
	$!diag.discard("free returned path with SDL_free")
	pub fn pref(organization [*]u8, application [*]u8) [*]u8 {
		SDL_GetPrefPath(organization, application)
	}
}
