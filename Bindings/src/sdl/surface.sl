mod bind.sdl.surface;
import "./sdl.sl";
import "std/err.sl";

$[fn.abi(c), link.name]
extern fn SDL_CreateSurface(width i32, height i32, format bind.sdl.PixelFormat) ?*opaque;

$[fn.abi(c), link.name]
extern fn SDL_DestroySurface(surface *opaque);

$[fn.abi(c), link.name]
extern fn SDL_LoadBMP(file [*]u8) ?*opaque;

$[fn.abi(c), link.name]
extern fn SDL_SaveBMP(surface *opaque, file [*]u8) bool;

$[fn.abi(c), link.name]
extern fn SDL_LockSurface(surface *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_UnlockSurface(surface *opaque);

$[fn.abi(c), link.name]
extern fn SDL_FillSurfaceRect(surface *opaque, rect *bind.sdl.Rect, color u32) bool;

$[fn.abi(c), link.name]
extern fn SDL_BlitSurface(
	source *opaque,
	source_rect *bind.sdl.Rect,
	destination *opaque,
	destination_rect *bind.sdl.Rect
) bool;

/// Managed handle wrapping an SDL_Surface pointer.
pub struct Surface {
	pub handle *opaque
}

impl bind.sdl.Disposable for Surface {
	fn destroy(self *Self) {
		SDL_DestroySurface(self.handle);
	}
}

/// Creates an SDL surface with the requested dimensions and pixel format.
pub fn create(width i32, height i32, format bind.sdl.PixelFormat) std.err.Option<Surface> {
	let raw = SDL_CreateSurface(width, height, format);
	if raw == null {
		return .None;
	}
	.Some(wrap(raw))
}

/// BMP surface I/O helpers.
pub mod bmp {
	/// Loads a BMP image from a file into a managed Surface.
	pub fn load(file [*]u8) std.err.Option<Surface> {
		let raw = SDL_LoadBMP(file);
		if raw == null {
			return .None;
		}
		.Some(wrap(raw))
	}

	/// Saves a surface as a BMP image.
	pub fn save(surf *Surface, file [*]u8) bool {
		SDL_SaveBMP(surf.handle, file)
	}
}

/// Wraps a raw SDL_Surface pointer in a Surface handle.
pub fn wrap(raw *opaque) Surface {
	.{ handle = raw }
}

/// Locks a surface for direct pixel access.
pub fn lock(surf *Surface) bool {
	SDL_LockSurface(surf.handle)
}

/// Unlocks a previously locked surface.
pub fn unlock(surf *Surface) {
	SDL_UnlockSurface(surf.handle);
}

/// Fills a surface rectangle with a pixel value.
pub fn fill_rect(surf *Surface, rect *bind.sdl.Rect, color u32) bool {
	SDL_FillSurfaceRect(surf.handle, rect, color)
}

/// Copies pixels from one surface to another.
pub fn blit(src *Surface, src_rect *bind.sdl.Rect, dst *Surface, dst_rect *bind.sdl.Rect) bool {
	SDL_BlitSurface(src.handle, src_rect, dst.handle, dst_rect)
}
