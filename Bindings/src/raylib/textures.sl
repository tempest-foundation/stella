mod bind.raylib.textures;
import "./raylib.sl";

/// Pixel image stored in CPU memory (RAM).
$mem.repr(c)
pub struct Image {
	pub data ?*mut opaque,
	pub width i32,
	pub height i32,
	pub mipmaps i32,
	pub format bind.raylib.PixelFormat
}

/// Texture stored in GPU memory (VRAM).
$mem.repr(c)
pub struct Texture {
	pub id u32,
	pub width i32,
	pub height i32,
	pub mipmaps i32,
	pub format bind.raylib.PixelFormat
}

/// 2D texture type alias referring to `Texture`.
pub const let Texture2D type = Texture;

/// Cubemap texture type alias referring to `Texture`.
pub const let TextureCubemap type = Texture;

/// Offscreen framebuffer object for texture rendering.
$mem.repr(c)
pub struct RenderTexture {
	pub id u32,
	pub texture Texture,
	pub depth Texture
}

/// 2D render texture type alias referring to `RenderTexture`.
pub const let RenderTexture2D type = RenderTexture;

/// N-patch texture stretch borders and layout specification.
$mem.repr(c)
pub struct NPatchInfo {
	pub source bind.raylib.Rectangle,
	pub left i32,
	pub top i32,
	pub right i32,
	pub bottom i32,
	pub layout bind.raylib.NPatchLayout
}

$[fn.abi(c), link.name]
extern fn LoadImage(file_name [*]u8) Image;

$[fn.abi(c), link.name]
extern fn LoadImageRaw(
	file_name [*]u8,
	width i32,
	height i32,
	format bind.raylib.PixelFormat,
	header_size i32
) Image;

$[fn.abi(c), link.name]
extern fn LoadImageAnim(file_name [*]u8, frames *mut i32) Image;

$[fn.abi(c), link.name]
extern fn LoadImageAnimFromMemory(
	file_type [*]u8,
	file_data [*]u8,
	data_size i32,
	frames *mut i32
) Image;

$[fn.abi(c), link.name]
extern fn LoadImageFromMemory(file_type [*]u8, file_data [*]u8, data_size i32) Image;

$[fn.abi(c), link.name]
extern fn LoadImageFromTexture(tex Texture) Image;

$[fn.abi(c), link.name]
extern fn LoadImageFromScreen() Image;

$[fn.abi(c), link.name]
extern fn IsImageValid(img Image) bool;

$[fn.abi(c), link.name]
extern fn UnloadImage(img Image);

$[fn.abi(c), link.name]
extern fn ExportImage(img Image, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn ExportImageToMemory(img Image, file_type [*]u8, file_size *mut i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn ExportImageAsCode(img Image, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn GenImageColor(width i32, height i32, color bind.raylib.Color) Image;

$[fn.abi(c), link.name]
extern fn GenImageGradientLinear(
	width i32,
	height i32,
	direction i32,
	start bind.raylib.Color,
	end bind.raylib.Color
) Image;

$[fn.abi(c), link.name]
extern fn GenImageGradientRadial(
	width i32,
	height i32,
	density f32,
	inner bind.raylib.Color,
	outer bind.raylib.Color
) Image;

$[fn.abi(c), link.name]
extern fn GenImageGradientSquare(
	width i32,
	height i32,
	density f32,
	inner bind.raylib.Color,
	outer bind.raylib.Color
) Image;

$[fn.abi(c), link.name]
extern fn GenImageChecked(
	width i32,
	height i32,
	checks_x i32,
	checks_y i32,
	col1 bind.raylib.Color,
	col2 bind.raylib.Color
) Image;

$[fn.abi(c), link.name]
extern fn GenImageWhiteNoise(width i32, height i32, factor f32) Image;

$[fn.abi(c), link.name]
extern fn GenImagePerlinNoise(
	width i32,
	height i32,
	offset_x i32,
	offset_y i32,
	scale f32
) Image;

$[fn.abi(c), link.name]
extern fn GenImageCellular(width i32, height i32, tile_size i32) Image;

$[fn.abi(c), link.name]
extern fn GenImageText(width i32, height i32, text [*]u8) Image;

$[fn.abi(c), link.name]
extern fn ImageCopy(img Image) Image;

$[fn.abi(c), link.name]
extern fn ImageFromImage(img Image, rec bind.raylib.Rectangle) Image;

$[fn.abi(c), link.name]
extern fn ImageFromChannel(img Image, selected_channel i32) Image;

$[fn.abi(c), link.name]
extern fn ImageText(text [*]u8, font_size i32, color bind.raylib.Color) Image;

$[fn.abi(c), link.name]
extern fn ImageFormat(img *mut Image, new_format bind.raylib.PixelFormat);

$[fn.abi(c), link.name]
extern fn ImageToPOT(img *mut Image, fill bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn ImageCrop(img *mut Image, crop bind.raylib.Rectangle);

$[fn.abi(c), link.name]
extern fn ImageAlphaCrop(img *mut Image, threshold f32);

$[fn.abi(c), link.name]
extern fn ImageAlphaClear(img *mut Image, color bind.raylib.Color, threshold f32);

$[fn.abi(c), link.name]
extern fn ImageAlphaMask(img *mut Image, alpha_mask Image);

$[fn.abi(c), link.name]
extern fn ImageAlphaPremultiply(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageBlurGaussian(img *mut Image, blur_size i32);

$[fn.abi(c), link.name]
extern fn ImageKernelConvolution(img *mut Image, kernel [*]f32, kernel_size i32);

$[fn.abi(c), link.name]
extern fn ImageResize(img *mut Image, new_width i32, new_height i32);

$[fn.abi(c), link.name]
extern fn ImageResizeNN(img *mut Image, new_width i32, new_height i32);

$[fn.abi(c), link.name]
extern fn ImageResizeCanvas(
	img *mut Image,
	new_width i32,
	new_height i32,
	offset_x i32,
	offset_y i32,
	fill bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageMipmaps(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageDither(img *mut Image, r_bpp i32, g_bpp i32, b_bpp i32, a_bpp i32);

$[fn.abi(c), link.name]
extern fn ImageFlipVertical(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageFlipHorizontal(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageRotate(img *mut Image, degrees i32);

$[fn.abi(c), link.name]
extern fn ImageRotateCW(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageRotateCCW(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageColorTint(img *mut Image, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn ImageColorInvert(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageColorGrayscale(img *mut Image);

$[fn.abi(c), link.name]
extern fn ImageColorContrast(img *mut Image, contrast f32);

$[fn.abi(c), link.name]
extern fn ImageColorBrightness(img *mut Image, brightness i32);

$[fn.abi(c), link.name]
extern fn ImageColorReplace(
	img *mut Image,
	color bind.raylib.Color,
	replace bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn LoadImageColors(img Image) ?[*]mut bind.raylib.Color;

$[fn.abi(c), link.name]
extern fn LoadImagePalette(
	img Image,
	max_palette_size i32,
	color_count *mut i32
) ?[*]mut bind.raylib.Color;

$[fn.abi(c), link.name]
extern fn UnloadImageColors(colors ?[*]mut bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn UnloadImagePalette(colors ?[*]mut bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn GetImageAlphaBorder(img Image, threshold f32) bind.raylib.Rectangle;

$[fn.abi(c), link.name]
extern fn GetImageColor(img Image, x i32, y i32) bind.raylib.Color;

$[fn.abi(c), link.name]
extern fn ImageClearBackground(dst *mut Image, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn ImageDrawPixel(dst *mut Image, pos_x i32, pos_y i32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn ImageDrawPixelV(dst *mut Image, position bind.raylib.Vector2, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn ImageDrawLine(
	dst *mut Image,
	start_pos_x i32,
	start_pos_y i32,
	end_pos_x i32,
	end_pos_y i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawLineV(
	dst *mut Image,
	start bind.raylib.Vector2,
	end bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawLineEx(
	dst *mut Image,
	start bind.raylib.Vector2,
	end bind.raylib.Vector2,
	thick i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawLineStrip(
	dst *mut Image,
	points [*]bind.raylib.Vector2,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawTriangle(
	dst *mut Image,
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawTriangleGradient(
	dst *mut Image,
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	c1 bind.raylib.Color,
	c2 bind.raylib.Color,
	c3 bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawTriangleLines(
	dst *mut Image,
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawTriangleFan(
	dst *mut Image,
	points [*]bind.raylib.Vector2,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawTriangleStrip(
	dst *mut Image,
	points [*]bind.raylib.Vector2,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectangle(
	dst *mut Image,
	pos_x i32,
	pos_y i32,
	width i32,
	height i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectangleV(
	dst *mut Image,
	position bind.raylib.Vector2,
	size bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectangleRec(
	dst *mut Image,
	rec bind.raylib.Rectangle,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectanglePro(
	dst *mut Image,
	rec bind.raylib.Rectangle,
	origin bind.raylib.Vector2,
	rotation f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectangleLines(
	dst *mut Image,
	pos_x i32,
	pos_y i32,
	width i32,
	height i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectangleLinesEx(
	dst *mut Image,
	rec bind.raylib.Rectangle,
	thick i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawRectangleGradientEx(
	dst *mut Image,
	rec bind.raylib.Rectangle,
	col1 bind.raylib.Color,
	col2 bind.raylib.Color,
	col3 bind.raylib.Color,
	col4 bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawCircle(
	dst *mut Image,
	center_x i32,
	center_y i32,
	radius i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawCircleV(
	dst *mut Image,
	center bind.raylib.Vector2,
	radius i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawCircleLines(
	dst *mut Image,
	center_x i32,
	center_y i32,
	radius i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawCircleLinesV(
	dst *mut Image,
	center bind.raylib.Vector2,
	radius i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawCircleGradient(
	dst *mut Image,
	center bind.raylib.Vector2,
	radius f32,
	inner bind.raylib.Color,
	outer bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawImage(
	dst *mut Image,
	src Image,
	pos_x i32,
	pos_y i32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawImageEx(
	dst *mut Image,
	src Image,
	position bind.raylib.Vector2,
	rotation f32,
	scale f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawImageRec(
	dst *mut Image,
	src Image,
	src_rec bind.raylib.Rectangle,
	position bind.raylib.Vector2,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawImagePro(
	dst *mut Image,
	src Image,
	src_rec bind.raylib.Rectangle,
	dst_rec bind.raylib.Rectangle,
	origin bind.raylib.Vector2,
	rotation f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawText(
	dst *mut Image,
	text [*]u8,
	pos_x i32,
	pos_y i32,
	font_size i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn LoadTexture(file_name [*]u8) Texture;

$[fn.abi(c), link.name]
extern fn LoadTextureFromImage(img Image) Texture;

$[fn.abi(c), link.name]
extern fn LoadTextureCubemap(img Image, layout bind.raylib.CubemapLayout) TextureCubemap;

$[fn.abi(c), link.name]
extern fn LoadRenderTexture(width i32, height i32) RenderTexture;

$[fn.abi(c), link.name]
extern fn LoadRenderTextureEx(
	width i32,
	height i32,
	format bind.raylib.PixelFormat
) RenderTexture;

$[fn.abi(c), link.name]
extern fn IsTextureValid(tex Texture) bool;

$[fn.abi(c), link.name]
extern fn UnloadTexture(tex Texture);

$[fn.abi(c), link.name]
extern fn IsRenderTextureValid(target RenderTexture) bool;

$[fn.abi(c), link.name]
extern fn UnloadRenderTexture(target RenderTexture);

$[fn.abi(c), link.name]
extern fn UpdateTexture(tex Texture, pixels *opaque);

$[fn.abi(c), link.name]
extern fn UpdateTextureRec(tex Texture, rec bind.raylib.Rectangle, pixels *opaque);

$[fn.abi(c), link.name]
extern fn GenTextureMipmaps(tex *mut Texture);

$[fn.abi(c), link.name]
extern fn SetTextureFilter(tex Texture, filter bind.raylib.TextureFilter);

$[fn.abi(c), link.name]
extern fn SetTextureWrap(tex Texture, wrap bind.raylib.TextureWrap);

$[fn.abi(c), link.name]
extern fn DrawTexture(tex Texture, pos_x i32, pos_y i32, tint bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawTextureV(tex Texture, position bind.raylib.Vector2, tint bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawTextureEx(
	tex Texture,
	position bind.raylib.Vector2,
	rotation f32,
	scale f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTextureRec(
	tex Texture,
	rec bind.raylib.Rectangle,
	position bind.raylib.Vector2,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTexturePro(
	tex Texture,
	src_rec bind.raylib.Rectangle,
	dst_rec bind.raylib.Rectangle,
	origin bind.raylib.Vector2,
	rotation f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTextureNPatch(
	tex Texture,
	npatch_info NPatchInfo,
	dst_rec bind.raylib.Rectangle,
	origin bind.raylib.Vector2,
	rotation f32,
	tint bind.raylib.Color
);

impl bind.raylib.Disposable for Image {
	fn destroy(self *Self) {
		UnloadImage(*self);
	}
}

impl bind.raylib.Disposable for Texture {
	fn destroy(self *Self) {
		UnloadTexture(*self);
	}
}

impl bind.raylib.Disposable for RenderTexture {
	fn destroy(self *Self) {
		UnloadRenderTexture(*self);
	}
}

impl Image {
	/// Reports whether the image data and dimensions are valid.
	pub fn is_valid(self Self) bool {
		IsImageValid(self)
	}

	/// Unloads the image from CPU memory.
	pub fn unload(self Self) {
		UnloadImage(self);
	}

	/// Exports the image to `file_name` (format inferred from extension).
	pub fn export_file(self Self, file_name [*]u8) bool {
		ExportImage(self, file_name)
	}

	/// Encodes the image into a newly allocated buffer; free with `bind.raylib.mem.free`.
	$!diag.discard("free exported image buffer with bind.raylib.mem.free")
	pub fn export_to_memory(self Self, file_type [*]u8, file_size *mut i32) ?[*]mut u8 {
		ExportImageToMemory(self, file_type, file_size)
	}

	/// Exports the image pixel data as a C source header file.
	pub fn export_as_code(self Self, file_name [*]u8) bool {
		ExportImageAsCode(self, file_name)
	}

	/// Creates a deep copy of `self`.
	$!diag.discard("unload copied Image")
	pub fn copy(self Self) Image {
		ImageCopy(self)
	}

	/// Extracts a sub-image defined by `rec`.
	$!diag.discard("unload cropped Image")
	pub fn subimage(self Self, rec bind.raylib.Rectangle) Image {
		ImageFromImage(self, rec)
	}

	/// Extracts a single color channel as a grayscale image.
	$!diag.discard("unload channel Image")
	pub fn channel(self Self, selected_channel i32) Image {
		ImageFromChannel(self, selected_channel)
	}

	/// Uploads `self` to GPU memory as a `Texture`.
	$!diag.discard("unload created Texture")
	pub fn to_texture(self Self) Texture {
		LoadTextureFromImage(self)
	}

	/// Uploads `self` to GPU memory as a `TextureCubemap` using `layout`.
	$!diag.discard("unload created TextureCubemap")
	pub fn to_cubemap(self Self, layout bind.raylib.CubemapLayout) TextureCubemap {
		LoadTextureCubemap(self, layout)
	}

	/// Converts the image in-place to `new_format`.
	pub fn convert_format(self *mut Self, new_format bind.raylib.PixelFormat) {
		ImageFormat(self, new_format);
	}

	/// Expands image dimensions to the next power of two, filling extra space with `fill`.
	pub fn to_pot(self *mut Self, fill bind.raylib.Color) {
		ImageToPOT(self, fill);
	}

	/// Crops the image in-place to `rec`.
	pub fn crop(self *mut Self, rec bind.raylib.Rectangle) {
		ImageCrop(self, rec);
	}

	/// Crops transparent borders whose alpha is below `threshold`.
	pub fn alpha_crop(self *mut Self, threshold f32) {
		ImageAlphaCrop(self, threshold);
	}

	/// Replaces pixels with alpha below `threshold` with `color`.
	pub fn alpha_clear(self *mut Self, color bind.raylib.Color, threshold f32) {
		ImageAlphaClear(self, color, threshold);
	}

	/// Applies `alpha_mask` as the alpha channel of `self`.
	pub fn alpha_mask(self *mut Self, alpha_mask Image) {
		ImageAlphaMask(self, alpha_mask);
	}

	/// Premultiplies RGB channels by the alpha channel in-place.
	pub fn alpha_premultiply(self *mut Self) {
		ImageAlphaPremultiply(self);
	}

	/// Applies an approximate Gaussian blur with kernel radius `blur_size`.
	pub fn blur_gaussian(self *mut Self, blur_size i32) {
		ImageBlurGaussian(self, blur_size);
	}

	/// Convolves the image with a square `kernel` of length `kernel_size`.
	pub fn kernel_convolution(self *mut Self, kernel [*]f32, kernel_size i32) {
		ImageKernelConvolution(self, kernel, kernel_size);
	}

	/// Resizes the image using bicubic filtering.
	pub fn resize(self *mut Self, new_width i32, new_height i32) {
		ImageResize(self, new_width, new_height);
	}

	/// Resizes the image using nearest-neighbor filtering.
	pub fn resize_nn(self *mut Self, new_width i32, new_height i32) {
		ImageResizeNN(self, new_width, new_height);
	}

	/// Resizes the canvas to `new_width`x`new_height` at `(offset_x, offset_y)`.
	pub fn resize_canvas(
		self *mut Self,
		new_width i32,
		new_height i32,
		offset_x i32,
		offset_y i32,
		fill bind.raylib.Color
	) {
		ImageResizeCanvas(self, new_width, new_height, offset_x, offset_y, fill);
	}

	/// Generates mipmap levels in CPU memory.
	pub fn gen_mipmaps(self *mut Self) {
		ImageMipmaps(self);
	}

	/// Dithers the image to the specified per-channel bit depths.
	pub fn dither(self *mut Self, r_bpp i32, g_bpp i32, b_bpp i32, a_bpp i32) {
		ImageDither(self, r_bpp, g_bpp, b_bpp, a_bpp);
	}

	/// Flips the image vertically in-place.
	pub fn flip_vertical(self *mut Self) {
		ImageFlipVertical(self);
	}

	/// Flips the image horizontally in-place.
	pub fn flip_horizontal(self *mut Self) {
		ImageFlipHorizontal(self);
	}

	/// Rotates the image by `degrees` (`-359..=359`).
	pub fn rotate(self *mut Self, degrees i32) {
		ImageRotate(self, degrees);
	}

	/// Rotates the image 90 degrees clockwise.
	pub fn rotate_cw(self *mut Self) {
		ImageRotateCW(self);
	}

	/// Rotates the image 90 degrees counter-clockwise.
	pub fn rotate_ccw(self *mut Self) {
		ImageRotateCCW(self);
	}

	/// Multiplies all pixels by `color`.
	pub fn color_tint(self *mut Self, color bind.raylib.Color) {
		ImageColorTint(self, color);
	}

	/// Inverts RGB channels of all pixels.
	pub fn color_invert(self *mut Self) {
		ImageColorInvert(self);
	}

	/// Converts the image to grayscale in-place.
	pub fn color_grayscale(self *mut Self) {
		ImageColorGrayscale(self);
	}

	/// Adjusts image contrast (`-100.0..=100.0`).
	pub fn color_contrast(self *mut Self, contrast f32) {
		ImageColorContrast(self, contrast);
	}

	/// Adjusts image brightness (`-255..=255`).
	pub fn color_brightness(self *mut Self, brightness i32) {
		ImageColorBrightness(self, brightness);
	}

	/// Replaces pixels matching `color` with `replace`.
	pub fn color_replace(
		self *mut Self,
		color bind.raylib.Color,
		replace bind.raylib.Color
	) {
		ImageColorReplace(self, color, replace);
	}

	/// Extracts all pixels as a newly allocated `Color` array; free with `image.unload_colors`.
	$!diag.discard("unload colors with image.unload_colors")
	pub fn load_colors(self Self) ?[*]mut bind.raylib.Color {
		LoadImageColors(self)
	}

	/// Extracts up to `max_palette_size` distinct colors; free with `image.unload_palette`.
	$!diag.discard("unload palette with image.unload_palette")
	pub fn load_palette(
		self Self,
		max_palette_size i32,
		color_count *mut i32
	) ?[*]mut bind.raylib.Color {
		LoadImagePalette(self, max_palette_size, color_count)
	}

	/// Returns the bounding rectangle of pixels with alpha above `threshold`.
	pub fn alpha_border(self Self, threshold f32) bind.raylib.Rectangle {
		GetImageAlphaBorder(self, threshold)
	}

	/// Returns the pixel color at `(x, y)`.
	pub fn color_at(self Self, x i32, y i32) bind.raylib.Color {
		GetImageColor(self, x, y)
	}

	/// Fills the entire image with `color`.
	pub fn clear_background(self *mut Self, color bind.raylib.Color) {
		ImageClearBackground(self, color);
	}

	/// Draws a single pixel at `(pos_x, pos_y)`.
	pub fn draw_pixel(self *mut Self, pos_x i32, pos_y i32, color bind.raylib.Color) {
		ImageDrawPixel(self, pos_x, pos_y, color);
	}

	/// Draws a single pixel at `position`.
	pub fn draw_pixel_v(
		self *mut Self,
		position bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		ImageDrawPixelV(self, position, color);
	}

	/// Draws a line between `(start_pos_x, start_pos_y)` and `(end_pos_x, end_pos_y)`.
	pub fn draw_line(
		self *mut Self,
		start_pos_x i32,
		start_pos_y i32,
		end_pos_x i32,
		end_pos_y i32,
		color bind.raylib.Color
	) {
		ImageDrawLine(self, start_pos_x, start_pos_y, end_pos_x, end_pos_y, color);
	}

	/// Draws a line between `start` and `end`.
	pub fn draw_line_v(
		self *mut Self,
		start bind.raylib.Vector2,
		end bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		ImageDrawLineV(self, start, end, color);
	}

	/// Draws a line of thickness `thick` between `start` and `end`.
	pub fn draw_line_ex(
		self *mut Self,
		start bind.raylib.Vector2,
		end bind.raylib.Vector2,
		thick i32,
		color bind.raylib.Color
	) {
		ImageDrawLineEx(self, start, end, thick, color);
	}

	/// Draws a connected sequence of line segments into `self`.
	pub fn draw_line_strip(
		self *mut Self,
		points [*]bind.raylib.Vector2,
		point_count i32,
		color bind.raylib.Color
	) {
		ImageDrawLineStrip(self, points, point_count, color);
	}

	/// Draws a filled triangle into `self`.
	pub fn draw_triangle(
		self *mut Self,
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		ImageDrawTriangle(self, v1, v2, v3, color);
	}

	/// Draws a vertex-colored gradient triangle into `self`.
	pub fn draw_triangle_gradient(
		self *mut Self,
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		c1 bind.raylib.Color,
		c2 bind.raylib.Color,
		c3 bind.raylib.Color
	) {
		ImageDrawTriangleGradient(self, v1, v2, v3, c1, c2, c3);
	}

	/// Draws a triangle outline into `self`.
	pub fn draw_triangle_lines(
		self *mut Self,
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		ImageDrawTriangleLines(self, v1, v2, v3, color);
	}

	/// Draws a triangle fan defined by `points` into `self`.
	pub fn draw_triangle_fan(
		self *mut Self,
		points [*]bind.raylib.Vector2,
		point_count i32,
		color bind.raylib.Color
	) {
		ImageDrawTriangleFan(self, points, point_count, color);
	}

	/// Draws a triangle strip defined by `points` into `self`.
	pub fn draw_triangle_strip(
		self *mut Self,
		points [*]bind.raylib.Vector2,
		point_count i32,
		color bind.raylib.Color
	) {
		ImageDrawTriangleStrip(self, points, point_count, color);
	}

	/// Draws a filled rectangle into `self`.
	pub fn draw_rectangle(
		self *mut Self,
		pos_x i32,
		pos_y i32,
		width i32,
		height i32,
		color bind.raylib.Color
	) {
		ImageDrawRectangle(self, pos_x, pos_y, width, height, color);
	}

	/// Draws a filled rectangle specified by vector position and size into `self`.
	pub fn draw_rectangle_v(
		self *mut Self,
		position bind.raylib.Vector2,
		size bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		ImageDrawRectangleV(self, position, size, color);
	}

	/// Draws a filled rectangle defined by `rec` into `self`.
	pub fn draw_rectangle_rec(
		self *mut Self,
		rec bind.raylib.Rectangle,
		color bind.raylib.Color
	) {
		ImageDrawRectangleRec(self, rec, color);
	}

	/// Draws a rotated filled rectangle into `self`.
	pub fn draw_rectangle_pro(
		self *mut Self,
		rec bind.raylib.Rectangle,
		origin bind.raylib.Vector2,
		rotation f32,
		color bind.raylib.Color
	) {
		ImageDrawRectanglePro(self, rec, origin, rotation, color);
	}

	/// Draws a rectangle outline into `self`.
	pub fn draw_rectangle_lines(
		self *mut Self,
		pos_x i32,
		pos_y i32,
		width i32,
		height i32,
		color bind.raylib.Color
	) {
		ImageDrawRectangleLines(self, pos_x, pos_y, width, height, color);
	}

	/// Draws a rectangle outline with border thickness `thick` into `self`.
	pub fn draw_rectangle_lines_ex(
		self *mut Self,
		rec bind.raylib.Rectangle,
		thick i32,
		color bind.raylib.Color
	) {
		ImageDrawRectangleLinesEx(self, rec, thick, color);
	}

	/// Draws a four-corner gradient rectangle into `self`.
	pub fn draw_rectangle_gradient_ex(
		self *mut Self,
		rec bind.raylib.Rectangle,
		col1 bind.raylib.Color,
		col2 bind.raylib.Color,
		col3 bind.raylib.Color,
		col4 bind.raylib.Color
	) {
		ImageDrawRectangleGradientEx(self, rec, col1, col2, col3, col4);
	}

	/// Draws a filled circle into `self`.
	pub fn draw_circle(
		self *mut Self,
		center_x i32,
		center_y i32,
		radius i32,
		color bind.raylib.Color
	) {
		ImageDrawCircle(self, center_x, center_y, radius, color);
	}

	/// Draws a filled circle centered at `center` into `self`.
	pub fn draw_circle_v(
		self *mut Self,
		center bind.raylib.Vector2,
		radius i32,
		color bind.raylib.Color
	) {
		ImageDrawCircleV(self, center, radius, color);
	}

	/// Draws a circle outline into `self`.
	pub fn draw_circle_lines(
		self *mut Self,
		center_x i32,
		center_y i32,
		radius i32,
		color bind.raylib.Color
	) {
		ImageDrawCircleLines(self, center_x, center_y, radius, color);
	}

	/// Draws a circle outline centered at `center` into `self`.
	pub fn draw_circle_lines_v(
		self *mut Self,
		center bind.raylib.Vector2,
		radius i32,
		color bind.raylib.Color
	) {
		ImageDrawCircleLinesV(self, center, radius, color);
	}

	/// Draws a radial-gradient circle into `self`.
	pub fn draw_circle_gradient(
		self *mut Self,
		center bind.raylib.Vector2,
		radius f32,
		inner bind.raylib.Color,
		outer bind.raylib.Color
	) {
		ImageDrawCircleGradient(self, center, radius, inner, outer);
	}

	/// Blits `src` onto `self` at `(pos_x, pos_y)` tinted with `tint`.
	pub fn draw_image(
		self *mut Self,
		src Image,
		pos_x i32,
		pos_y i32,
		tint bind.raylib.Color
	) {
		ImageDrawImage(self, src, pos_x, pos_y, tint);
	}

	/// Blits `src` onto `self` with rotation and uniform scaling.
	pub fn draw_image_ex(
		self *mut Self,
		src Image,
		position bind.raylib.Vector2,
		rotation f32,
		scale f32,
		tint bind.raylib.Color
	) {
		ImageDrawImageEx(self, src, position, rotation, scale, tint);
	}

	/// Blits `src_rec` from `src` onto `self` at `position`.
	pub fn draw_image_rec(
		self *mut Self,
		src Image,
		src_rec bind.raylib.Rectangle,
		position bind.raylib.Vector2,
		tint bind.raylib.Color
	) {
		ImageDrawImageRec(self, src, src_rec, position, tint);
	}

	/// Blits `src_rec` from `src` into `dst_rec` on `self` with origin and rotation.
	pub fn draw_image_pro(
		self *mut Self,
		src Image,
		src_rec bind.raylib.Rectangle,
		dst_rec bind.raylib.Rectangle,
		origin bind.raylib.Vector2,
		rotation f32,
		tint bind.raylib.Color
	) {
		ImageDrawImagePro(self, src, src_rec, dst_rec, origin, rotation, tint);
	}

	/// Draws text using the default font onto `self`.
	pub fn draw_text(
		self *mut Self,
		text [*]u8,
		pos_x i32,
		pos_y i32,
		font_size i32,
		color bind.raylib.Color
	) {
		ImageDrawText(self, text, pos_x, pos_y, font_size, color);
	}
}

impl Texture {
	/// Reports whether the texture is loaded on the GPU.
	pub fn is_valid(self Self) bool {
		IsTextureValid(self)
	}

	/// Unloads the texture from GPU memory.
	pub fn unload(self Self) {
		UnloadTexture(self);
	}

	/// Replaces the entire GPU texture pixel buffer with `pixels`.
	pub fn update(self Self, pixels *opaque) {
		UpdateTexture(self, pixels);
	}

	/// Updates sub-rectangle `rec` of the GPU texture with `pixels`.
	pub fn update_rec(self Self, rec bind.raylib.Rectangle, pixels *opaque) {
		UpdateTextureRec(self, rec, pixels);
	}

	/// Generates GPU mipmaps for `self`.
	pub fn gen_mipmaps(self *mut Self) {
		GenTextureMipmaps(self);
	}

	/// Sets the texture scaling filter mode.
	pub fn set_filter(self Self, filter bind.raylib.TextureFilter) {
		SetTextureFilter(self, filter);
	}

	/// Sets the texture coordinate wrapping mode.
	pub fn set_wrap(self Self, wrap bind.raylib.TextureWrap) {
		SetTextureWrap(self, wrap);
	}

	/// Draws the texture at `(pos_x, pos_y)` tinted with `tint`.
	pub fn draw(self Self, pos_x i32, pos_y i32, tint bind.raylib.Color) {
		DrawTexture(self, pos_x, pos_y, tint);
	}

	/// Draws the texture at `position` tinted with `tint`.
	pub fn draw_v(self Self, position bind.raylib.Vector2, tint bind.raylib.Color) {
		DrawTextureV(self, position, tint);
	}

	/// Draws the texture at `position` with rotation and uniform scaling.
	pub fn draw_ex(
		self Self,
		position bind.raylib.Vector2,
		rotation f32,
		scale f32,
		tint bind.raylib.Color
	) {
		DrawTextureEx(self, position, rotation, scale, tint);
	}

	/// Draws sub-rectangle `rec` of the texture at `position`.
	pub fn draw_rec(
		self Self,
		rec bind.raylib.Rectangle,
		position bind.raylib.Vector2,
		tint bind.raylib.Color
	) {
		DrawTextureRec(self, rec, position, tint);
	}

	/// Draws `src_rec` into `dst_rec` with origin, rotation, and tint.
	pub fn draw_pro(
		self Self,
		src_rec bind.raylib.Rectangle,
		dst_rec bind.raylib.Rectangle,
		origin bind.raylib.Vector2,
		rotation f32,
		tint bind.raylib.Color
	) {
		DrawTexturePro(self, src_rec, dst_rec, origin, rotation, tint);
	}

	/// Draws the texture using nine-patch or three-patch stretching.
	pub fn draw_npatch(
		self Self,
		npatch_info NPatchInfo,
		dst_rec bind.raylib.Rectangle,
		origin bind.raylib.Vector2,
		rotation f32,
		tint bind.raylib.Color
	) {
		DrawTextureNPatch(self, npatch_info, dst_rec, origin, rotation, tint);
	}
}

impl RenderTexture {
	/// Reports whether the render texture framebuffer is valid on the GPU.
	pub fn is_valid(self Self) bool {
		IsRenderTextureValid(self)
	}

	/// Unloads the render texture framebuffer and its attachments from GPU memory.
	pub fn unload(self Self) {
		UnloadRenderTexture(self);
	}
}

/// CPU image loading, procedural generation, and color array helpers.
pub mod image {
	/// Loads an image from `file_name` into CPU memory.
	$!diag.discard("unload loaded Image")
	pub fn load(file_name [*]u8) Image {
		LoadImage(file_name)
	}

	/// Loads raw pixel data from `file_name` with explicit dimensions, format, and header skip.
	$!diag.discard("unload loaded Image")
	pub fn load_raw(
		file_name [*]u8,
		width i32,
		height i32,
		format bind.raylib.PixelFormat,
		header_size i32
	) Image {
		LoadImageRaw(file_name, width, height, format, header_size)
	}

	/// Loads an animated image sequence from `file_name` and writes frame count to `frames`.
	$!diag.discard("unload loaded Image")
	pub fn load_anim(file_name [*]u8, frames *mut i32) Image {
		LoadImageAnim(file_name, frames)
	}

	/// Loads an animated image sequence from an in-memory buffer.
	$!diag.discard("unload loaded Image")
	pub fn load_anim_from_memory(
		file_type [*]u8,
		file_data [*]u8,
		data_size i32,
		frames *mut i32
	) Image {
		LoadImageAnimFromMemory(file_type, file_data, data_size, frames)
	}

	/// Loads an image from an in-memory buffer (`file_type` is extension such as `c".png"`).
	$!diag.discard("unload loaded Image")
	pub fn load_from_memory(file_type [*]u8, file_data [*]u8, data_size i32) Image {
		LoadImageFromMemory(file_type, file_data, data_size)
	}

	/// Copies pixel data from GPU `tex` into a CPU `Image`.
	$!diag.discard("unload loaded Image")
	pub fn from_texture(tex Texture) Image {
		LoadImageFromTexture(tex)
	}

	/// Captures the current screen framebuffer into a CPU `Image`.
	$!diag.discard("unload screen Image")
	pub fn from_screen() Image {
		LoadImageFromScreen()
	}

	/// Renders `text` with the default font into a new CPU `Image`.
	$!diag.discard("unload text Image")
	pub fn from_text(text [*]u8, font_size i32, color bind.raylib.Color) Image {
		ImageText(text, font_size, color)
	}

	/// Frees a color array returned by `Image.load_colors`.
	pub fn unload_colors(colors ?[*]mut bind.raylib.Color) {
		UnloadImageColors(colors);
	}

	/// Frees a palette array returned by `Image.load_palette`.
	pub fn unload_palette(colors ?[*]mut bind.raylib.Color) {
		UnloadImagePalette(colors);
	}

	/// Procedural CPU image generators.
	pub mod gen {
		/// Generates a solid-color `width`x`height` image.
		$!diag.discard("unload generated Image")
		pub fn color(width i32, height i32, fill bind.raylib.Color) Image {
			GenImageColor(width, height, fill)
		}

		/// Procedural gradient image generators.
		pub mod gradient {
			/// Generates a linear gradient image rotated by `direction` degrees (`0..=360`).
			$!diag.discard("unload generated Image")
			pub fn linear(
				width i32,
				height i32,
				direction i32,
				start bind.raylib.Color,
				end bind.raylib.Color
			) Image {
				GenImageGradientLinear(width, height, direction, start, end)
			}

			/// Generates a radial gradient image.
			$!diag.discard("unload generated Image")
			pub fn radial(
				width i32,
				height i32,
				density f32,
				inner bind.raylib.Color,
				outer bind.raylib.Color
			) Image {
				GenImageGradientRadial(width, height, density, inner, outer)
			}

			/// Generates a square gradient image.
			$!diag.discard("unload generated Image")
			pub fn square(
				width i32,
				height i32,
				density f32,
				inner bind.raylib.Color,
				outer bind.raylib.Color
			) Image {
				GenImageGradientSquare(width, height, density, inner, outer)
			}
		}

		/// Generates a checkerboard pattern image.
		$!diag.discard("unload generated Image")
		pub fn checked(
			width i32,
			height i32,
			checks_x i32,
			checks_y i32,
			col1 bind.raylib.Color,
			col2 bind.raylib.Color
		) Image {
			GenImageChecked(width, height, checks_x, checks_y, col1, col2)
		}

		/// Generates a white-noise image with probability threshold `factor`.
		$!diag.discard("unload generated Image")
		pub fn white_noise(width i32, height i32, factor f32) Image {
			GenImageWhiteNoise(width, height, factor)
		}

		/// Generates a Perlin noise image.
		$!diag.discard("unload generated Image")
		pub fn perlin_noise(
			width i32,
			height i32,
			offset_x i32,
			offset_y i32,
			scale f32
		) Image {
			GenImagePerlinNoise(width, height, offset_x, offset_y, scale)
		}

		/// Generates a Worley/cellular noise image with cell size `tile_size`.
		$!diag.discard("unload generated Image")
		pub fn cellular(width i32, height i32, tile_size i32) Image {
			GenImageCellular(width, height, tile_size)
		}

		/// Generates a grayscale image from ASCII text data.
		$!diag.discard("unload generated Image")
		pub fn text(width i32, height i32, source [*]u8) Image {
			GenImageText(width, height, source)
		}
	}
}

/// GPU texture loading helpers.
pub mod texture {
	/// Loads a 2D texture from `file_name` into GPU memory.
	$!diag.discard("unload loaded Texture")
	pub fn load(file_name [*]u8) Texture {
		LoadTexture(file_name)
	}

	/// Uploads a CPU `Image` to GPU memory as a `Texture`.
	$!diag.discard("unload loaded Texture")
	pub fn from_image(img Image) Texture {
		LoadTextureFromImage(img)
	}

	/// Uploads a CPU `Image` to GPU memory as a `TextureCubemap`.
	$!diag.discard("unload loaded TextureCubemap")
	pub fn load_cubemap(img Image, layout bind.raylib.CubemapLayout) TextureCubemap {
		LoadTextureCubemap(img, layout)
	}
}

/// Offscreen render texture loading helpers.
pub mod render_texture {
	/// Allocates a render texture framebuffer of size `width`x`height`.
	$!diag.discard("unload loaded RenderTexture")
	pub fn load(width i32, height i32) RenderTexture {
		LoadRenderTexture(width, height)
	}

	/// Allocates a render texture framebuffer of size `width`x`height` with `format`.
	$!diag.discard("unload loaded RenderTexture")
	pub fn load_ex(
		width i32,
		height i32,
		format bind.raylib.PixelFormat
	) RenderTexture {
		LoadRenderTextureEx(width, height, format)
	}
}
