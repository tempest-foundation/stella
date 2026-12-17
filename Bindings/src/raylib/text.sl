mod bind.raylib.text;
import "./raylib.sl";
import "./textures.sl";

/// Font character glyph metrics and rasterized bitmap image.
$mem.repr(c)
pub struct GlyphInfo {
	pub value i32,
	pub offset_x i32,
	pub offset_y i32,
	pub advance_x i32,
	pub image bind.raylib.textures.Image
}

/// GPU font atlas texture and per-glyph metadata.
$mem.repr(c)
pub struct Font {
	pub base_size i32,
	pub glyph_count i32,
	pub glyph_padding i32,
	pub texture bind.raylib.textures.Texture,
	pub recs ?[*]mut bind.raylib.Rectangle,
	pub glyphs ?[*]mut GlyphInfo
}

$[fn.abi(c), link.name]
extern fn ImageTextEx(
	fnt Font,
	text [*]u8,
	font_size f32,
	spacing f32,
	tint bind.raylib.Color
) bind.raylib.textures.Image;

$[fn.abi(c), link.name]
extern fn ImageDrawTextEx(
	dst *mut bind.raylib.textures.Image,
	fnt Font,
	text [*]u8,
	position bind.raylib.Vector2,
	font_size f32,
	spacing f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn ImageDrawTextPro(
	dst *mut bind.raylib.textures.Image,
	fnt Font,
	text [*]u8,
	position bind.raylib.Vector2,
	origin bind.raylib.Vector2,
	rotation f32,
	font_size f32,
	spacing f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn GetFontDefault() Font;

$[fn.abi(c), link.name]
extern fn LoadFont(file_name [*]u8) Font;

$[fn.abi(c), link.name]
extern fn LoadFontEx(
	file_name [*]u8,
	font_size i32,
	codepoints ?[*]i32,
	codepoint_count i32
) Font;

$[fn.abi(c), link.name]
extern fn LoadFontFromImage(
	img bind.raylib.textures.Image,
	key bind.raylib.Color,
	first_char i32
) Font;

$[fn.abi(c), link.name]
extern fn LoadFontFromMemory(
	file_type [*]u8,
	file_data [*]u8,
	data_size i32,
	font_size i32,
	codepoints ?[*]i32,
	codepoint_count i32
) Font;

$[fn.abi(c), link.name]
extern fn IsFontValid(fnt Font) bool;

$[fn.abi(c), link.name]
extern fn LoadFontData(
	file_data [*]u8,
	data_size i32,
	font_size i32,
	codepoints ?[*]i32,
	codepoint_count i32,
	font_type bind.raylib.FontType,
	glyph_count *mut i32
) ?[*]mut GlyphInfo;

$[fn.abi(c), link.name]
extern fn GenImageFontAtlas(
	glyphs [*]GlyphInfo,
	glyph_recs *mut ?[*]mut bind.raylib.Rectangle,
	glyph_count i32,
	font_size i32,
	padding i32,
	pack_method i32
) bind.raylib.textures.Image;

$[fn.abi(c), link.name]
extern fn UnloadFontData(glyphs ?[*]mut GlyphInfo, glyph_count i32);

$[fn.abi(c), link.name]
extern fn UnloadFont(fnt Font);

$[fn.abi(c), link.name]
extern fn ExportFontAsCode(fnt Font, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn DrawFPS(pos_x i32, pos_y i32);

$[fn.abi(c), link.name]
extern fn DrawText(text [*]u8, pos_x i32, pos_y i32, font_size i32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawTextEx(
	fnt Font,
	text [*]u8,
	position bind.raylib.Vector2,
	font_size f32,
	spacing f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTextPro(
	fnt Font,
	text [*]u8,
	position bind.raylib.Vector2,
	origin bind.raylib.Vector2,
	rotation f32,
	font_size f32,
	spacing f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTextCodepoint(
	fnt Font,
	codepoint i32,
	position bind.raylib.Vector2,
	font_size f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTextCodepoints(
	fnt Font,
	codepoints [*]i32,
	codepoint_count i32,
	position bind.raylib.Vector2,
	font_size f32,
	spacing f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn SetTextLineSpacing(spacing i32);

$[fn.abi(c), link.name]
extern fn MeasureText(text [*]u8, font_size i32) i32;

$[fn.abi(c), link.name]
extern fn MeasureTextEx(
	fnt Font,
	text [*]u8,
	font_size f32,
	spacing f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn MeasureTextCodepoints(
	fnt Font,
	codepoints [*]i32,
	length i32,
	font_size f32,
	spacing f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetGlyphIndex(fnt Font, codepoint i32) i32;

$[fn.abi(c), link.name]
extern fn GetGlyphInfo(fnt Font, codepoint i32) GlyphInfo;

$[fn.abi(c), link.name]
extern fn GetGlyphAtlasRec(fnt Font, codepoint i32) bind.raylib.Rectangle;

$[fn.abi(c), link.name]
extern fn LoadUTF8(codepoints [*]i32, length i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn UnloadUTF8(text ?[*]mut u8);

$[fn.abi(c), link.name]
extern fn LoadCodepoints(text [*]u8, count *mut i32) ?[*]mut i32;

$[fn.abi(c), link.name]
extern fn UnloadCodepoints(codepoints ?[*]mut i32);

$[fn.abi(c), link.name]
extern fn GetCodepointCount(text [*]u8) i32;

$[fn.abi(c), link.name]
extern fn GetCodepoint(text [*]u8, codepoint_size *mut i32) i32;

$[fn.abi(c), link.name]
extern fn GetCodepointNext(text [*]u8, codepoint_size *mut i32) i32;

$[fn.abi(c), link.name]
extern fn GetCodepointPrevious(text [*]u8, codepoint_size *mut i32) i32;

$[fn.abi(c), link.name]
extern fn CodepointToUTF8(codepoint i32, utf8_size *mut i32) [*]u8;

$[fn.abi(c), link.name]
extern fn LoadTextLines(text [*]u8, count *mut i32) ?[*]mut [*]mut u8;

$[fn.abi(c), link.name]
extern fn UnloadTextLines(text ?[*]mut [*]mut u8, line_count i32);

$[fn.abi(c), link.name]
extern fn TextCopy(dst [*]mut u8, src [*]u8) i32;

$[fn.abi(c), link.name]
extern fn TextIsEqual(text1 [*]u8, text2 [*]u8) bool;

$[fn.abi(c), link.name]
extern fn TextLength(text [*]u8) u32;

$[fn.abi(c), link.name]
extern fn TextSubtext(text [*]u8, position i32, length i32) [*]u8;

$[fn.abi(c), link.name]
extern fn TextRemoveSpaces(text [*]u8) [*]u8;

$[fn.abi(c), link.name]
extern fn GetTextBetween(text [*]u8, begin [*]u8, end [*]u8) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextReplace(text [*]u8, search [*]u8, replacement [*]u8) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextReplaceAlloc(text [*]u8, search [*]u8, replacement [*]u8) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextReplaceBetween(
	text [*]u8,
	begin [*]u8,
	end [*]u8,
	replacement [*]u8
) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextReplaceBetweenAlloc(
	text [*]u8,
	begin [*]u8,
	end [*]u8,
	replacement [*]u8
) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextInsert(text [*]u8, insert [*]u8, position i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextInsertAlloc(text [*]u8, insert [*]u8, position i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextJoin(text_list [*][*]u8, count i32, delimiter [*]u8) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn TextSplit(text [*]u8, delimiter u8, count *mut i32) ?[*]mut [*]mut u8;

$[fn.abi(c), link.name]
extern fn TextAppend(text [*]mut u8, append [*]u8, position *mut i32);

$[fn.abi(c), link.name]
extern fn TextFindIndex(text [*]u8, search [*]u8) i32;

$[fn.abi(c), link.name]
extern fn TextToUpper(text [*]u8) [*]mut u8;

$[fn.abi(c), link.name]
extern fn TextToLower(text [*]u8) [*]mut u8;

$[fn.abi(c), link.name]
extern fn TextToPascal(text [*]u8) [*]mut u8;

$[fn.abi(c), link.name]
extern fn TextToSnake(text [*]u8) [*]mut u8;

$[fn.abi(c), link.name]
extern fn TextToCamel(text [*]u8) [*]mut u8;

$[fn.abi(c), link.name]
extern fn TextToInteger(text [*]u8) i32;

$[fn.abi(c), link.name]
extern fn TextToFloat(text [*]u8) f32;

impl bind.raylib.Disposable for Font {
	fn destroy(self *Self) {
		UnloadFont(*self);
	}
}

impl Font {
	/// Reports whether the font glyph metadata is loaded.
	pub fn is_valid(self Self) bool {
		IsFontValid(self)
	}

	/// Unloads the font atlas and glyph data from GPU and CPU memory.
	pub fn unload(self Self) {
		UnloadFont(self);
	}

	/// Exports the font atlas and glyph definitions as a C header file.
	pub fn export_as_code(self Self, file_name [*]u8) bool {
		ExportFontAsCode(self, file_name)
	}

	/// Draws `text` using `self` at `position`.
	pub fn draw_ex(
		self Self,
		text [*]u8,
		position bind.raylib.Vector2,
		font_size f32,
		spacing f32,
		tint bind.raylib.Color
	) {
		DrawTextEx(self, text, position, font_size, spacing, tint);
	}

	/// Draws `text` using `self` with origin and rotation.
	pub fn draw_pro(
		self Self,
		text [*]u8,
		position bind.raylib.Vector2,
		origin bind.raylib.Vector2,
		rotation f32,
		font_size f32,
		spacing f32,
		tint bind.raylib.Color
	) {
		DrawTextPro(self, text, position, origin, rotation, font_size, spacing, tint);
	}

	/// Draws a single Unicode `codepoint` using `self`.
	pub fn draw_codepoint(
		self Self,
		codepoint i32,
		position bind.raylib.Vector2,
		font_size f32,
		tint bind.raylib.Color
	) {
		DrawTextCodepoint(self, codepoint, position, font_size, tint);
	}

	/// Draws an array of Unicode `codepoints` using `self`.
	pub fn draw_codepoints(
		self Self,
		codepoints [*]i32,
		codepoint_count i32,
		position bind.raylib.Vector2,
		font_size f32,
		spacing f32,
		tint bind.raylib.Color
	) {
		DrawTextCodepoints(self, codepoints, codepoint_count, position, font_size, spacing, tint);
	}

	/// Measures the rendered pixel dimensions of `text` using `self`.
	pub fn measure_ex(
		self Self,
		text [*]u8,
		font_size f32,
		spacing f32
	) bind.raylib.Vector2 {
		MeasureTextEx(self, text, font_size, spacing)
	}

	/// Measures the rendered pixel dimensions of a codepoint array using `self`.
	pub fn measure_codepoints(
		self Self,
		codepoints [*]i32,
		length i32,
		font_size f32,
		spacing f32
	) bind.raylib.Vector2 {
		MeasureTextCodepoints(self, codepoints, length, font_size, spacing)
	}

	/// Returns the glyph table index for `codepoint`, falling back to `'?'`.
	pub fn glyph_index(self Self, codepoint i32) i32 {
		GetGlyphIndex(self, codepoint)
	}

	/// Returns glyph metrics for `codepoint`, falling back to `'?'`.
	pub fn glyph_info(self Self, codepoint i32) GlyphInfo {
		GetGlyphInfo(self, codepoint)
	}

	/// Returns the atlas source rectangle for `codepoint`, falling back to `'?'`.
	pub fn glyph_atlas_rec(self Self, codepoint i32) bind.raylib.Rectangle {
		GetGlyphAtlasRec(self, codepoint)
	}
}

/// Draws the current frames-per-second counter at `(pos_x, pos_y)`.
pub fn draw_fps(pos_x i32, pos_y i32) {
	DrawFPS(pos_x, pos_y);
}

/// Draws `text` using the default built-in font at `(pos_x, pos_y)`.
pub fn draw(text [*]u8, pos_x i32, pos_y i32, font_size i32, color bind.raylib.Color) {
	DrawText(text, pos_x, pos_y, font_size, color);
}

/// Sets the vertical spacing in pixels between lines when drawing multiline text.
pub fn set_line_spacing(spacing i32) {
	SetTextLineSpacing(spacing);
}

/// Measures the width of `text` in pixels using the default font.
pub fn measure(text [*]u8, font_size i32) i32 {
	MeasureText(text, font_size)
}

/// Font loading and atlas generation helpers.
pub mod font {
	/// Returns raylib's built-in default font.
	pub fn default() Font {
		GetFontDefault()
	}

	/// Loads a font from `file_name` into GPU memory.
	$!diag.discard("unload loaded Font")
	pub fn load(file_name [*]u8) Font {
		LoadFont(file_name)
	}

	/// Loads a font with explicit size and optional codepoint subset (null for default ASCII).
	$!diag.discard("unload loaded Font")
	pub fn load_ex(
		file_name [*]u8,
		font_size i32,
		codepoints ?[*]i32,
		codepoint_count i32
	) Font {
		LoadFontEx(file_name, font_size, codepoints, codepoint_count)
	}

	/// Loads an XNA-style sprite font from CPU `img`.
	$!diag.discard("unload loaded Font")
	pub fn from_image(
		img bind.raylib.textures.Image,
		key bind.raylib.Color,
		first_char i32
	) Font {
		LoadFontFromImage(img, key, first_char)
	}

	/// Loads a font from an in-memory buffer (`file_type` is extension such as `c".ttf"`).
	$!diag.discard("unload loaded Font")
	pub fn from_memory(
		file_type [*]u8,
		file_data [*]u8,
		data_size i32,
		font_size i32,
		codepoints ?[*]i32,
		codepoint_count i32
	) Font {
		LoadFontFromMemory(file_type, file_data, data_size, font_size, codepoints, codepoint_count)
	}

	/// Rasterizes font glyph data into a newly allocated array; unload with `unload_data`.
	$!diag.discard("unload font data with text.font.unload_data")
	pub fn load_data(
		file_data [*]u8,
		data_size i32,
		font_size i32,
		codepoints ?[*]i32,
		codepoint_count i32,
		font_type bind.raylib.FontType,
		glyph_count *mut i32
	) ?[*]mut GlyphInfo {
		LoadFontData(
			file_data,
			data_size,
			font_size,
			codepoints,
			codepoint_count,
			font_type,
			glyph_count
		)
	}

	/// Packs `glyphs` into a CPU atlas image and writes glyph rectangles to `glyph_recs`.
	$!diag.discard("unload generated atlas Image")
	pub fn gen_atlas(
		glyphs [*]GlyphInfo,
		glyph_recs *mut ?[*]mut bind.raylib.Rectangle,
		glyph_count i32,
		font_size i32,
		padding i32,
		pack_method i32
	) bind.raylib.textures.Image {
		GenImageFontAtlas(glyphs, glyph_recs, glyph_count, font_size, padding, pack_method)
	}

	/// Frees glyph data previously returned by `load_data`.
	pub fn unload_data(glyphs ?[*]mut GlyphInfo, glyph_count i32) {
		UnloadFontData(glyphs, glyph_count);
	}
}

/// Custom-font CPU image rendering helpers.
pub mod image {
	/// Creates a new CPU `Image` rendered from `text` using custom `fnt`.
	$!diag.discard("unload text Image")
	pub fn from_text_ex(
		fnt Font,
		text [*]u8,
		font_size f32,
		spacing f32,
		tint bind.raylib.Color
	) bind.raylib.textures.Image {
		ImageTextEx(fnt, text, font_size, spacing, tint)
	}

	/// Draws `text` using custom `fnt` onto CPU image `dst`.
	pub fn draw_text_ex(
		dst *mut bind.raylib.textures.Image,
		fnt Font,
		text [*]u8,
		position bind.raylib.Vector2,
		font_size f32,
		spacing f32,
		tint bind.raylib.Color
	) {
		ImageDrawTextEx(dst, fnt, text, position, font_size, spacing, tint);
	}

	/// Draws rotated `text` using custom `fnt` onto CPU image `dst`.
	pub fn draw_text_pro(
		dst *mut bind.raylib.textures.Image,
		fnt Font,
		text [*]u8,
		position bind.raylib.Vector2,
		origin bind.raylib.Vector2,
		rotation f32,
		font_size f32,
		spacing f32,
		tint bind.raylib.Color
	) {
		ImageDrawTextPro(dst, fnt, text, position, origin, rotation, font_size, spacing, tint);
	}
}

/// UTF-8 and Unicode codepoint conversion helpers.
pub mod unicode {
	/// Encodes `codepoints` into a newly allocated UTF-8 string; unload with `unload_utf8`.
	$!diag.discard("unload UTF-8 string with text.unicode.unload_utf8")
	pub fn load_utf8(codepoints [*]i32, length i32) ?[*]mut u8 {
		LoadUTF8(codepoints, length)
	}

	/// Frees a UTF-8 string returned by `load_utf8`.
	pub fn unload_utf8(text ?[*]mut u8) {
		UnloadUTF8(text);
	}

	/// Unicode codepoint decoding and encoding helpers.
	pub mod codepoint {
		/// Decodes all codepoints from UTF-8 `text`; unload with `unload`.
		$!diag.discard("unload codepoints with text.unicode.codepoint.unload")
		pub fn load(text [*]u8, count *mut i32) ?[*]mut i32 {
			LoadCodepoints(text, count)
		}

		/// Frees a codepoint array returned by `load`.
		pub fn unload(codepoints ?[*]mut i32) {
			UnloadCodepoints(codepoints);
		}

		/// Returns the number of Unicode codepoints in UTF-8 `text`.
		pub fn count(text [*]u8) i32 {
			GetCodepointCount(text)
		}

		/// Decodes the next codepoint in `text` and writes its byte length to `codepoint_size`.
		pub fn get(text [*]u8, codepoint_size *mut i32) i32 {
			GetCodepoint(text, codepoint_size)
		}

		/// Decodes the next codepoint in `text` (alias for sequential iteration).
		pub fn next(text [*]u8, codepoint_size *mut i32) i32 {
			GetCodepointNext(text, codepoint_size)
		}

		/// Decodes the previous codepoint before `text` and writes its byte length.
		pub fn previous(text [*]u8, codepoint_size *mut i32) i32 {
			GetCodepointPrevious(text, codepoint_size)
		}

		/// Encodes a single `cp` into a static UTF-8 buffer and writes its length to `utf8_size`.
		pub fn to_utf8(cp i32, utf8_size *mut i32) [*]u8 {
			CodepointToUTF8(cp, utf8_size)
		}
	}
}

/// C byte-string utility helpers (non-UTF-8; static buffers unless under `alloc`).
pub mod str {
	/// Splits `text` on newlines into an allocated line array; unload with `unload_lines`.
	$!diag.discard("unload lines with text.str.unload_lines")
	pub fn load_lines(text [*]u8, count *mut i32) ?[*]mut [*]mut u8 {
		LoadTextLines(text, count)
	}

	/// Frees a line array returned by `load_lines`.
	pub fn unload_lines(lines ?[*]mut [*]mut u8, line_count i32) {
		UnloadTextLines(lines, line_count);
	}

	/// Copies NUL-terminated `src` into `dst` and returns the byte count copied.
	pub fn copy(dst [*]mut u8, src [*]u8) i32 {
		TextCopy(dst, src)
	}

	/// Reports whether two NUL-terminated strings are byte-for-byte identical.
	pub fn is_equal(text1 [*]u8, text2 [*]u8) bool {
		TextIsEqual(text1, text2)
	}

	/// Returns the byte length of NUL-terminated `text`.
	pub fn length(text [*]u8) u32 {
		TextLength(text)
	}

	/// Formats a string using `sprintf`-style arguments into an internal static buffer.
	$[fn.abi(c), link.name("TextFormat")]
	pub extern fn format(text [*]u8, ...) [*]u8;

	/// Returns a slice of `text` starting at `position` of length `len` (static buffer).
	pub fn subtext(text [*]u8, position i32, len i32) [*]u8 {
		TextSubtext(text, position, len)
	}

	/// Removes ASCII spaces from `text` (static buffer).
	pub fn remove_spaces(text [*]u8) [*]u8 {
		TextRemoveSpaces(text)
	}

	/// Returns the substring delimited by `begin` and `end` (static buffer), or null.
	pub fn between(text [*]u8, begin [*]u8, end [*]u8) ?[*]mut u8 {
		GetTextBetween(text, begin, end)
	}

	/// Replaces occurrences of `search` with `replacement` (static buffer).
	pub fn replace(text [*]u8, search [*]u8, replacement [*]u8) ?[*]mut u8 {
		TextReplace(text, search, replacement)
	}

	/// Replaces the substring between `begin` and `end` (static buffer).
	pub fn replace_between(
		text [*]u8,
		begin [*]u8,
		end [*]u8,
		replacement [*]u8
	) ?[*]mut u8 {
		TextReplaceBetween(text, begin, end, replacement)
	}

	/// Inserts `ins` into `text` at byte index `position` (static buffer).
	pub fn insert(text [*]u8, ins [*]u8, position i32) ?[*]mut u8 {
		TextInsert(text, ins, position)
	}

	/// Joins `count` strings from `text_list` separated by `delimiter` (static buffer).
	pub fn join(text_list [*][*]u8, count i32, delimiter [*]u8) ?[*]mut u8 {
		TextJoin(text_list, count, delimiter)
	}

	/// Splits `text` by byte `delimiter` using raylib's static split table.
	pub fn split(text [*]u8, delimiter u8, count *mut i32) ?[*]mut [*]mut u8 {
		TextSplit(text, delimiter, count)
	}

	/// Appends `suffix` into `text` at `*position` and advances `*position`.
	pub fn append(text [*]mut u8, suffix [*]u8, position *mut i32) {
		TextAppend(text, suffix, position);
	}

	/// Returns the first byte index of `search` in `text`, or -1 if not found.
	pub fn find_index(text [*]u8, search [*]u8) i32 {
		TextFindIndex(text, search)
	}

	/// Returns an uppercase copy of `text` (static buffer).
	pub fn to_upper(text [*]u8) [*]mut u8 {
		TextToUpper(text)
	}

	/// Returns a lowercase copy of `text` (static buffer).
	pub fn to_lower(text [*]u8) [*]mut u8 {
		TextToLower(text)
	}

	/// Converts `text` to `PascalCase` (static buffer).
	pub fn to_pascal(text [*]u8) [*]mut u8 {
		TextToPascal(text)
	}

	/// Converts `text` to `snake_case` (static buffer).
	pub fn to_snake(text [*]u8) [*]mut u8 {
		TextToSnake(text)
	}

	/// Converts `text` to `camelCase` (static buffer).
	pub fn to_camel(text [*]u8) [*]mut u8 {
		TextToCamel(text)
	}

	/// Parses `text` as a signed 32-bit integer.
	pub fn to_integer(text [*]u8) i32 {
		TextToInteger(text)
	}

	/// Parses `text` as a single-precision floating-point number.
	pub fn to_float(text [*]u8) f32 {
		TextToFloat(text)
	}

	/// Heap-allocated string editing helpers (free results with `bind.raylib.mem.free`).
	pub mod alloc {
		/// Replaces `search` with `replacement` in a newly allocated string.
		$!diag.discard("free result with bind.raylib.mem.free")
		pub fn replace(text [*]u8, search [*]u8, replacement [*]u8) ?[*]mut u8 {
			TextReplaceAlloc(text, search, replacement)
		}

		/// Replaces the substring between `begin` and `end` in a newly allocated string.
		$!diag.discard("free result with bind.raylib.mem.free")
		pub fn replace_between(
			text [*]u8,
			begin [*]u8,
			end [*]u8,
			replacement [*]u8
		) ?[*]mut u8 {
			TextReplaceBetweenAlloc(text, begin, end, replacement)
		}

		/// Inserts `ins` into `text` at byte index `position` in a newly allocated string.
		$!diag.discard("free result with bind.raylib.mem.free")
		pub fn insert(text [*]u8, ins [*]u8, position i32) ?[*]mut u8 {
			TextInsertAlloc(text, ins, position)
		}
	}
}
