mod bind.sdl.renderer;
import "./sdl.sl";
import "./surface.sl";
import "./window.sl";

$[fn.abi(c), link.name]
extern fn SDL_CreateRenderer(window *opaque, name ?[*]u8) *opaque;

$[fn.abi(c), link.name]
extern fn SDL_DestroyRenderer(renderer *opaque);

$[fn.abi(c), link.name]
extern fn SDL_GetRenderer(window *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn SDL_GetRenderWindow(renderer *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn SDL_GetRendererName(renderer *opaque) [*]u8;

$[fn.abi(c), link.name]
extern fn SDL_CreateTexture(
	renderer *opaque,
	format bind.sdl.PixelFormat,
	access bind.sdl.TextureAccess,
	width i32,
	height i32
) *opaque;

$[fn.abi(c), link.name]
extern fn SDL_CreateTextureFromSurface(renderer *opaque, surface *opaque) *opaque;

$[fn.abi(c), link.name]
extern fn SDL_DestroyTexture(texture *opaque);

$[fn.abi(c), link.name]
extern fn SDL_GetTextureSize(texture *opaque, width *mut f32, height *mut f32) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetTextureColorMod(texture *opaque, r u8, g u8, b u8) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetTextureAlphaMod(texture *opaque, alpha u8) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetTextureBlendMode(texture *opaque, mode bind.sdl.BlendMode) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetTextureScaleMode(texture *opaque, mode bind.sdl.ScaleMode) bool;

$[fn.abi(c), link.name]
extern fn SDL_UpdateTexture(texture *opaque, rect *bind.sdl.Rect, pixels *opaque, pitch i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_LockTexture(texture *opaque, rect *bind.sdl.Rect, pixels **u8, pitch *mut i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_UnlockTexture(texture *opaque);

$[fn.abi(c), link.name]
extern fn SDL_SetRenderTarget(renderer *opaque, texture ?*opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetRenderLogicalPresentation(renderer *opaque, width i32, height i32, mode i32) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetRenderViewport(renderer *opaque, rect *bind.sdl.Rect) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetRenderScale(renderer *opaque, scale_x f32, scale_y f32) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetRenderDrawColor(renderer *opaque, r u8, g u8, b u8, a u8) bool;

$[fn.abi(c), link.name]
extern fn SDL_SetRenderDrawBlendMode(renderer *opaque, mode bind.sdl.BlendMode) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderClear(renderer *opaque) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderPoint(renderer *opaque, x f32, y f32) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderLine(renderer *opaque, x1 f32, y1 f32, x2 f32, y2 f32) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderRect(renderer *opaque, rect *bind.sdl.FRect) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderFillRect(renderer *opaque, rect *bind.sdl.FRect) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderTexture(
	renderer *opaque,
	texture *opaque,
	source *bind.sdl.FRect,
	destination *bind.sdl.FRect
) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderTextureRotated(
	renderer *opaque,
	texture *opaque,
	source *bind.sdl.FRect,
	destination *bind.sdl.FRect,
	angle f64,
	center *bind.sdl.FPoint,
	flip bind.sdl.FlipMode
) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderGeometry(
	renderer *opaque,
	texture ?*opaque,
	vertices *bind.sdl.Vertex,
	vertex_count i32,
	indices *i32,
	index_count i32
) bool;

$[fn.abi(c), link.name]
extern fn SDL_RenderPresent(renderer *opaque) bool;

/// Managed handle wrapping an SDL_Renderer pointer.
pub struct Renderer {
	pub handle *opaque
}

/// Managed handle wrapping an SDL_Texture pointer.
pub struct Texture {
	pub handle *opaque
}

impl bind.sdl.Disposable for Renderer {
	fn destroy(self *Self) {
		SDL_DestroyRenderer(self.handle);
	}
}

impl bind.sdl.Disposable for Texture {
	fn destroy(self *Self) {
		SDL_DestroyTexture(self.handle);
	}
}

/// Creates the default renderer for a window.
$!diag.discard("destroy or use created Renderer")
pub fn create(win *bind.sdl.window.Window) Renderer {
	.{ handle = SDL_CreateRenderer(win.handle, null) }
}

/// Renderer and texture creation helpers.
pub mod create {
	/// Creates a renderer for a window using a named backend.
	$!diag.discard("destroy or use created Renderer")
	pub fn named(win *bind.sdl.window.Window, name [*]u8) Renderer {
		.{ handle = SDL_CreateRenderer(win.handle, name) }
	}

	/// Creates a texture with the requested format, access mode, and dimensions.
	$!diag.discard("destroy or use created Texture")
	pub fn texture(
		ren *Renderer,
		format bind.sdl.PixelFormat,
		access bind.sdl.TextureAccess,
		width i32,
		height i32
	) Texture {
		wrap_texture(SDL_CreateTexture(ren.handle, format, access, width, height))
	}
}

/// Wraps a raw SDL_Renderer pointer in a Renderer handle.
pub fn wrap(raw *opaque) Renderer {
	.{ handle = raw }
}

/// Wraps a raw SDL_Texture pointer in a Texture handle.
pub fn wrap_texture(raw *opaque) Texture {
	.{ handle = raw }
}

/// Returns the renderer associated with a window.
pub fn get(win *bind.sdl.window.Window) Renderer {
	wrap(SDL_GetRenderer(win.handle))
}

/// Returns the window associated with a renderer.
pub fn window(ren *Renderer) bind.sdl.window.Window {
	bind.sdl.window.wrap(SDL_GetRenderWindow(ren.handle))
}

/// Returns the backend name of a renderer.
pub fn name(ren *Renderer) [*]u8 {
	SDL_GetRendererName(ren.handle)
}

/// Texture rendering and creation helpers.
pub mod texture {
	/// Creates a texture from a surface.
	$!diag.discard("destroy or use created Texture")
	pub fn from_surface(ren *Renderer, surf *bind.sdl.surface.Surface) Texture {
		wrap_texture(SDL_CreateTextureFromSurface(ren.handle, surf.handle))
	}

	/// Draws a texture with rotation and optional flipping.
	pub fn rotated(
		ren *Renderer,
		tex *Texture,
		source *bind.sdl.FRect,
		destination *bind.sdl.FRect,
		angle f64,
		center *bind.sdl.FPoint,
		flip bind.sdl.FlipMode
	) bool {
		SDL_RenderTextureRotated(ren.handle, tex.handle, source, destination, angle, center, flip)
	}
}

/// Renderer property setters.
pub mod set {
	/// Sets the texture used as the renderer's target.
	pub fn target(ren *Renderer, tex ?*Texture) bool {
		SDL_SetRenderTarget(ren.handle, if tex == null { null } else { tex.handle })
	}

	/// Configures logical presentation dimensions and scaling mode.
	pub fn logical_presentation(ren *Renderer, width i32, height i32, mode i32) bool {
		SDL_SetRenderLogicalPresentation(ren.handle, width, height, mode)
	}

	/// Sets the renderer's viewport rectangle.
	pub fn viewport(ren *Renderer, rect *bind.sdl.Rect) bool {
		SDL_SetRenderViewport(ren.handle, rect)
	}

	/// Sets horizontal and vertical renderer scaling.
	pub fn scale(ren *Renderer, scale_x f32, scale_y f32) bool {
		SDL_SetRenderScale(ren.handle, scale_x, scale_y)
	}
}

/// Draw state configuration helpers.
pub mod draw {
	/// Sets the renderer's draw color.
	pub fn color(ren *Renderer, r u8, g u8, b u8, a u8) bool {
		SDL_SetRenderDrawColor(ren.handle, r, g, b, a)
	}

	/// Sets the renderer's draw blend mode.
	pub fn blend(ren *Renderer, mode bind.sdl.BlendMode) bool {
		SDL_SetRenderDrawBlendMode(ren.handle, mode)
	}
}

/// Clears the current render target.
pub fn clear(ren *Renderer) bool {
	SDL_RenderClear(ren.handle)
}

/// Draws a point.
pub fn point(ren *Renderer, x f32, y f32) bool {
	SDL_RenderPoint(ren.handle, x, y)
}

/// Draws a line segment.
pub fn line(ren *Renderer, x1 f32, y1 f32, x2 f32, y2 f32) bool {
	SDL_RenderLine(ren.handle, x1, y1, x2, y2)
}

/// Draws the outline of a rectangle.
pub fn rect(ren *Renderer, area *bind.sdl.FRect) bool {
	SDL_RenderRect(ren.handle, area)
}

/// Draws a filled rectangle.
pub fn fill_rect(ren *Renderer, area *bind.sdl.FRect) bool {
	SDL_RenderFillRect(ren.handle, area)
}

/// Draws a texture in the destination rectangle.
pub fn texture(
	ren *Renderer,
	tex *Texture,
	source *bind.sdl.FRect,
	destination *bind.sdl.FRect
) bool {
	SDL_RenderTexture(ren.handle, tex.handle, source, destination)
}

/// Draws indexed or non-indexed vertex geometry.
pub fn geometry(
	ren *Renderer,
	tex ?*Texture,
	vertices *bind.sdl.Vertex,
	vertex_count i32,
	indices *i32,
	index_count i32
) bool {
	SDL_RenderGeometry(
		ren.handle,
		if tex == null { null } else { tex.handle },
		vertices,
		vertex_count,
		indices,
		index_count
	)
}

/// Presents the rendered backbuffer.
pub fn present(ren *Renderer) bool {
	SDL_RenderPresent(ren.handle)
}

// --- Texture methods ---

/// Retrieves a texture's dimensions.
pub fn size(tex *Texture, width *mut f32, height *mut f32) bool {
	SDL_GetTextureSize(tex.handle, width, height)
}

/// Texture property setters.
pub mod tex_set {
	/// Sets a texture's RGB color modulation.
	pub fn color(tex *Texture, r u8, g u8, b u8) bool {
		SDL_SetTextureColorMod(tex.handle, r, g, b)
	}

	/// Sets a texture's alpha modulation.
	pub fn alpha(tex *Texture, alpha u8) bool {
		SDL_SetTextureAlphaMod(tex.handle, alpha)
	}

	/// Sets a texture's blend mode.
	pub fn blend(tex *Texture, mode bind.sdl.BlendMode) bool {
		SDL_SetTextureBlendMode(tex.handle, mode)
	}

	/// Sets a texture's scale mode.
	pub fn scale(tex *Texture, mode bind.sdl.ScaleMode) bool {
		SDL_SetTextureScaleMode(tex.handle, mode)
	}
}

/// Updates a texture with pixel data.
pub fn update(tex *Texture, rect *bind.sdl.Rect, pixels *opaque, pitch i32) bool {
	SDL_UpdateTexture(tex.handle, rect, pixels, pitch)
}

/// Locks a texture for direct pixel access.
pub fn lock(tex *Texture, rect *bind.sdl.Rect, pixels **u8, pitch *mut i32) bool {
	SDL_LockTexture(tex.handle, rect, pixels, pitch)
}

/// Unlocks a previously locked texture.
pub fn unlock(tex *Texture) {
	SDL_UnlockTexture(tex.handle);
}
