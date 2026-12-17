mod bind.raylib;

/// Two-component single-precision floating-point vector.
$mem.repr(c)
pub struct Vector2 {
	pub x f32,
	pub y f32
}

/// Three-component single-precision floating-point vector.
$mem.repr(c)
pub struct Vector3 {
	pub x f32,
	pub y f32,
	pub z f32
}

/// Four-component single-precision floating-point vector.
$mem.repr(c)
pub struct Vector4 {
	pub x f32,
	pub y f32,
	pub z f32,
	pub w f32
}

/// Four-component quaternion (alias for `Vector4`).
pub const let Quaternion type = Vector4;

/// 4x4 column-major matrix (OpenGL right-handed layout).
$mem.repr(c)
pub struct Matrix {
	pub m0 f32,
	pub m4 f32,
	pub m8 f32,
	pub m12 f32,
	pub m1 f32,
	pub m5 f32,
	pub m9 f32,
	pub m13 f32,
	pub m2 f32,
	pub m6 f32,
	pub m10 f32,
	pub m14 f32,
	pub m3 f32,
	pub m7 f32,
	pub m11 f32,
	pub m15 f32
}

/// 8-bit-per-channel RGBA color (32-bit).
$mem.repr(c)
pub struct Color {
	pub r u8,
	pub g u8,
	pub b u8,
	pub a u8
}

/// Axis-aligned rectangle defined by top-left origin and dimensions.
$mem.repr(c)
pub struct Rectangle {
	pub x f32,
	pub y f32,
	pub width f32,
	pub height f32
}

/// Ray in 3D space defined by an origin and normalized direction.
$mem.repr(c)
pub struct Ray {
	pub position Vector3,
	pub direction Vector3
}

/// Result of a 3D ray intersection query.
$mem.repr(c)
pub struct RayCollision {
	pub hit bool,
	pub distance f32,
	pub point Vector3,
	pub normal Vector3
}

/// Axis-aligned 3D bounding box defined by minimum and maximum corners.
$mem.repr(c)
pub struct BoundingBox {
	pub min Vector3,
	pub max Vector3
}

/// Single recorded automation event.
$mem.repr(c)
pub struct AutomationEvent {
	pub frame u32,
	pub event_type u32,
	pub params [4]i32
}

/// Collection of recorded automation events.
$mem.repr(c)
pub struct AutomationEventList {
	pub capacity u32,
	pub count u32,
	pub events ?[*]mut AutomationEvent
}

/// System and window configuration bitflags.
pub enum ConfigFlags u32 {
	None = 0x00000000,
	FullscreenMode = 0x00000002,
	WindowResizable = 0x00000004,
	WindowUndecorated = 0x00000008,
	WindowTransparent = 0x00000010,
	Msaa4xHint = 0x00000020,
	VsyncHint = 0x00000040,
	WindowHidden = 0x00000080,
	WindowAlwaysRun = 0x00000100,
	WindowMinimized = 0x00000200,
	WindowMaximized = 0x00000400,
	WindowUnfocused = 0x00000800,
	WindowTopmost = 0x00001000,
	WindowHighdpi = 0x00002000,
	WindowMousePassthrough = 0x00004000,
	BorderlessWindowedMode = 0x00008000,
	InterlacedHint = 0x00010000
}

/// Trace logging severity threshold levels.
pub enum TraceLogLevel i32 {
	All = 0,
	Trace = 1,
	Debug = 2,
	Info = 3,
	Warning = 4,
	Error = 5,
	Fatal = 6,
	None = 7
}

/// US keyboard layout key codes recognized by raylib.
pub enum KeyboardKey i32 {
	Null = 0,
	Back = 4,
	Menu = 5,
	VolumeUp = 24,
	VolumeDown = 25,
	Space = 32,
	Apostrophe = 39,
	Comma = 44,
	Minus = 45,
	Period = 46,
	Slash = 47,
	Zero = 48,
	One = 49,
	Two = 50,
	Three = 51,
	Four = 52,
	Five = 53,
	Six = 54,
	Seven = 55,
	Eight = 56,
	Nine = 57,
	Semicolon = 59,
	Equal = 61,
	A = 65,
	B = 66,
	C = 67,
	D = 68,
	E = 69,
	F = 70,
	G = 71,
	H = 72,
	I = 73,
	J = 74,
	K = 75,
	L = 76,
	M = 77,
	N = 78,
	O = 79,
	P = 80,
	Q = 81,
	R = 82,
	S = 83,
	T = 84,
	U = 85,
	V = 86,
	W = 87,
	X = 88,
	Y = 89,
	Z = 90,
	LeftBracket = 91,
	Backslash = 92,
	RightBracket = 93,
	Grave = 96,
	Escape = 256,
	Enter = 257,
	Tab = 258,
	Backspace = 259,
	Insert = 260,
	Delete = 261,
	Right = 262,
	Left = 263,
	Down = 264,
	Up = 265,
	PageUp = 266,
	PageDown = 267,
	Home = 268,
	End = 269,
	CapsLock = 280,
	ScrollLock = 281,
	NumLock = 282,
	PrintScreen = 283,
	Pause = 284,
	F1 = 290,
	F2 = 291,
	F3 = 292,
	F4 = 293,
	F5 = 294,
	F6 = 295,
	F7 = 296,
	F8 = 297,
	F9 = 298,
	F10 = 299,
	F11 = 300,
	F12 = 301,
	Kp0 = 320,
	Kp1 = 321,
	Kp2 = 322,
	Kp3 = 323,
	Kp4 = 324,
	Kp5 = 325,
	Kp6 = 326,
	Kp7 = 327,
	Kp8 = 328,
	Kp9 = 329,
	KpDecimal = 330,
	KpDivide = 331,
	KpMultiply = 332,
	KpSubtract = 333,
	KpAdd = 334,
	KpEnter = 335,
	KpEqual = 336,
	LeftShift = 340,
	LeftControl = 341,
	LeftAlt = 342,
	LeftSuper = 343,
	RightShift = 344,
	RightControl = 345,
	RightAlt = 346,
	RightSuper = 347,
	KbMenu = 348
}

/// Mouse button identifiers.
pub enum MouseButton i32 {
	Left = 0,
	Right = 1,
	Middle = 2,
	Side = 3,
	Extra = 4,
	Forward = 5,
	Back = 6
}

/// Standard system mouse cursor shapes.
pub enum MouseCursor i32 {
	Default = 0,
	Arrow = 1,
	Ibeam = 2,
	Crosshair = 3,
	PointingHand = 4,
	ResizeEw = 5,
	ResizeNs = 6,
	ResizeNwse = 7,
	ResizeNesw = 8,
	ResizeAll = 9,
	NotAllowed = 10
}

/// Gamepad button identifiers.
pub enum GamepadButton i32 {
	Unknown = 0,
	LeftFaceUp = 1,
	LeftFaceRight = 2,
	LeftFaceDown = 3,
	LeftFaceLeft = 4,
	RightFaceUp = 5,
	RightFaceRight = 6,
	RightFaceDown = 7,
	RightFaceLeft = 8,
	LeftTrigger1 = 9,
	LeftTrigger2 = 10,
	RightTrigger1 = 11,
	RightTrigger2 = 12,
	MiddleLeft = 13,
	Middle = 14,
	MiddleRight = 15,
	LeftThumb = 16,
	RightThumb = 17
}

/// Gamepad analog axis identifiers.
pub enum GamepadAxis i32 {
	LeftX = 0,
	LeftY = 1,
	RightX = 2,
	RightY = 3,
	LeftTrigger = 4,
	RightTrigger = 5
}

/// Material texture map slot indices.
pub enum MaterialMapIndex i32 {
	Albedo = 0,
	Metalness = 1,
	Normal = 2,
	Roughness = 3,
	Occlusion = 4,
	Emission = 5,
	Height = 6,
	Cubemap = 7,
	Irradiance = 8,
	Prefilter = 9,
	Brdf = 10
}

/// Standard shader attribute and uniform location slot indices.
pub enum ShaderLocationIndex i32 {
	VertexPosition = 0,
	VertexTexcoord01 = 1,
	VertexTexcoord02 = 2,
	VertexNormal = 3,
	VertexTangent = 4,
	VertexColor = 5,
	MatrixMvp = 6,
	MatrixView = 7,
	MatrixProjection = 8,
	MatrixModel = 9,
	MatrixNormal = 10,
	VectorView = 11,
	ColorDiffuse = 12,
	ColorSpecular = 13,
	ColorAmbient = 14,
	MapAlbedo = 15,
	MapMetalness = 16,
	MapNormal = 17,
	MapRoughness = 18,
	MapOcclusion = 19,
	MapEmission = 20,
	MapHeight = 21,
	MapCubemap = 22,
	MapIrradiance = 23,
	MapPrefilter = 24,
	MapBrdf = 25,
	VertexBoneids = 26,
	VertexBoneweights = 27,
	MatrixBonetransforms = 28,
	VertexInstancetransform = 29
}

/// Shader uniform value data types.
pub enum ShaderUniformDataType i32 {
	Float = 0,
	Vec2 = 1,
	Vec3 = 2,
	Vec4 = 3,
	Int = 4,
	Ivec2 = 5,
	Ivec3 = 6,
	Ivec4 = 7,
	Uint = 8,
	Uivec2 = 9,
	Uivec3 = 10,
	Uivec4 = 11,
	Sampler2d = 12
}

/// Shader vertex attribute data types.
pub enum ShaderAttributeDataType i32 {
	Float = 0,
	Vec2 = 1,
	Vec3 = 2,
	Vec4 = 3
}

/// Pixel storage formats for CPU images and GPU textures.
pub enum PixelFormat i32 {
	UncompressedGrayscale = 1,
	UncompressedGrayAlpha = 2,
	UncompressedR5g6b5 = 3,
	UncompressedR8g8b8 = 4,
	UncompressedR5g5b5a1 = 5,
	UncompressedR4g4b4a4 = 6,
	UncompressedR8g8b8a8 = 7,
	UncompressedR32 = 8,
	UncompressedR32g32b32 = 9,
	UncompressedR32g32b32a32 = 10,
	UncompressedR16 = 11,
	UncompressedR16g16b16 = 12,
	UncompressedR16g16b16a16 = 13,
	CompressedDxt1Rgb = 14,
	CompressedDxt1Rgba = 15,
	CompressedDxt3Rgba = 16,
	CompressedDxt5Rgba = 17,
	CompressedEtc1Rgb = 18,
	CompressedEtc2Rgb = 19,
	CompressedEtc2EacRgba = 20,
	CompressedPvrtRgb = 21,
	CompressedPvrtRgba = 22,
	CompressedAstc4x4Rgba = 23,
	CompressedAstc8x8Rgba = 24
}

/// Texture minification and magnification filtering modes.
pub enum TextureFilter i32 {
	Point = 0,
	Bilinear = 1,
	Trilinear = 2,
	Anisotropic4x = 3,
	Anisotropic8x = 4,
	Anisotropic16x = 5
}

/// Texture coordinate wrapping modes.
pub enum TextureWrap i32 {
	Repeat = 0,
	Clamp = 1,
	MirrorRepeat = 2,
	MirrorClamp = 3
}

/// Cubemap face arrangement layouts.
pub enum CubemapLayout i32 {
	AutoDetect = 0,
	LineVertical = 1,
	LineHorizontal = 2,
	CrossThreeByFour = 3,
	CrossFourByThree = 4
}

/// Font atlas generation methods.
pub enum FontType i32 {
	Default = 0,
	Bitmap = 1,
	Sdf = 2
}

/// Predefined framebuffer color blending modes.
pub enum BlendMode i32 {
	Alpha = 0,
	Additive = 1,
	Multiplied = 2,
	AddColors = 3,
	SubtractColors = 4,
	AlphaPremultiply = 5,
	Custom = 6,
	CustomSeparate = 7
}

/// Touch gesture bitflags.
pub enum Gesture u32 {
	None = 0,
	Tap = 1,
	Doubletap = 2,
	Hold = 4,
	Drag = 8,
	SwipeRight = 16,
	SwipeLeft = 32,
	SwipeUp = 64,
	SwipeDown = 128,
	PinchIn = 256,
	PinchOut = 512
}

/// Built-in 3D camera update modes.
pub enum CameraMode i32 {
	Custom = 0,
	Free = 1,
	Orbital = 2,
	FirstPerson = 3,
	ThirdPerson = 4
}

/// 3D camera projection types.
pub enum CameraProjection i32 {
	Perspective = 0,
	Orthographic = 1
}

/// N-patch texture stretch layouts.
pub enum NPatchLayout i32 {
	NinePatch = 0,
	ThreePatchVertical = 1,
	ThreePatchHorizontal = 2
}

/// Custom trace logging callback signature.
pub const let TraceLogCallback type = $fn.abi(c) fn(TraceLogLevel, [*]u8, @va.list);

/// Custom binary file loader callback signature.
pub const let LoadFileDataCallback type = $fn.abi(c) fn([*]u8, *mut i32) ?[*]mut u8;

/// Custom binary file saver callback signature.
pub const let SaveFileDataCallback type = $fn.abi(c) fn([*]u8, *opaque, i32) bool;

/// Custom text file loader callback signature.
pub const let LoadFileTextCallback type = $fn.abi(c) fn([*]u8) ?[*]mut u8;

/// Custom text file saver callback signature.
pub const let SaveFileTextCallback type = $fn.abi(c) fn([*]u8, [*]u8) bool;

/// Audio stream buffer callback and processor signature.
pub const let AudioCallback type = $fn.abi(c) fn(*mut opaque, u32);

/// Interface for raylib resources requiring explicit unloading.
pub trait Disposable {
	fn destroy(self *Self);
}

/// Unloads a `Disposable` raylib resource.
pub fn dispose<D Disposable>(resource *D) {
	resource.destroy();
}

$[fn.abi(c), link.name]
extern fn SetTargetFPS(fps i32);

$[fn.abi(c), link.name]
extern fn GetFrameTime() f32;

$[fn.abi(c), link.name]
extern fn GetTime() f64;

$[fn.abi(c), link.name]
extern fn GetFPS() i32;

$[fn.abi(c), link.name]
extern fn SwapScreenBuffer();

$[fn.abi(c), link.name]
extern fn PollInputEvents();

$[fn.abi(c), link.name]
extern fn WaitTime(seconds f64);

$[fn.abi(c), link.name]
extern fn SetRandomSeed(seed u32);

$[fn.abi(c), link.name]
extern fn GetRandomValue(min i32, max i32) i32;

$[fn.abi(c), link.name]
extern fn LoadRandomSequence(count u32, min i32, max i32) ?[*]mut i32;

$[fn.abi(c), link.name]
extern fn UnloadRandomSequence(sequence ?[*]mut i32);

$[fn.abi(c), link.name]
extern fn TakeScreenshot(file_name [*]u8);

$[fn.abi(c), link.name]
extern fn SetConfigFlags(flags ConfigFlags);

$[fn.abi(c), link.name]
extern fn OpenURL(url [*]u8);

$[fn.abi(c), link.name]
extern fn SetTraceLogLevel(log_level TraceLogLevel);

$[fn.abi(c), link.name]
extern fn SetTraceLogCallback(callback TraceLogCallback);

$[fn.abi(c), link.name]
extern fn MemAlloc(size u32) ?*mut opaque;

$[fn.abi(c), link.name]
extern fn MemRealloc(ptr ?*mut opaque, size u32) ?*mut opaque;

$[fn.abi(c), link.name]
extern fn MemFree(ptr ?*mut opaque);

$[fn.abi(c), link.name]
extern fn CompressData(data [*]u8, data_size i32, comp_data_size *mut i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn DecompressData(comp_data [*]u8, comp_data_size i32, data_size *mut i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn EncodeDataBase64(data [*]u8, data_size i32, output_size *mut i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn DecodeDataBase64(text [*]u8, output_size *mut i32) ?[*]mut u8;

$[fn.abi(c), link.name]
extern fn ComputeCRC32(data [*]u8, data_size i32) u32;

$[fn.abi(c), link.name]
extern fn ComputeMD5(data [*]u8, data_size i32) [*]mut u32;

$[fn.abi(c), link.name]
extern fn ComputeSHA1(data [*]u8, data_size i32) [*]mut u32;

$[fn.abi(c), link.name]
extern fn ComputeSHA256(data [*]u8, data_size i32) [*]mut u32;

$[fn.abi(c), link.name]
extern fn LoadAutomationEventList(file_name ?[*]u8) AutomationEventList;

$[fn.abi(c), link.name]
extern fn UnloadAutomationEventList(list AutomationEventList);

$[fn.abi(c), link.name]
extern fn ExportAutomationEventList(list AutomationEventList, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn SetAutomationEventList(list ?*mut AutomationEventList);

$[fn.abi(c), link.name]
extern fn SetAutomationEventBaseFrame(frame i32);

$[fn.abi(c), link.name]
extern fn StartAutomationEventRecording();

$[fn.abi(c), link.name]
extern fn StopAutomationEventRecording();

$[fn.abi(c), link.name]
extern fn PlayAutomationEvent(event AutomationEvent);

$[fn.abi(c), link.name]
extern fn ColorIsEqual(col1 Color, col2 Color) bool;

$[fn.abi(c), link.name]
extern fn Fade(color Color, alpha f32) Color;

$[fn.abi(c), link.name]
extern fn ColorToInt(color Color) i32;

$[fn.abi(c), link.name]
extern fn ColorNormalize(color Color) Vector4;

$[fn.abi(c), link.name]
extern fn ColorFromNormalized(normalized Vector4) Color;

$[fn.abi(c), link.name]
extern fn ColorToHSV(color Color) Vector3;

$[fn.abi(c), link.name]
extern fn ColorFromHSV(hue f32, saturation f32, value f32) Color;

$[fn.abi(c), link.name]
extern fn ColorTint(color Color, tint Color) Color;

$[fn.abi(c), link.name]
extern fn ColorBrightness(color Color, factor f32) Color;

$[fn.abi(c), link.name]
extern fn ColorContrast(color Color, contrast f32) Color;

$[fn.abi(c), link.name]
extern fn ColorAlpha(color Color, alpha f32) Color;

$[fn.abi(c), link.name]
extern fn ColorAlphaBlend(dst Color, src Color, tint Color) Color;

$[fn.abi(c), link.name]
extern fn ColorLerp(color1 Color, color2 Color, factor f32) Color;

$[fn.abi(c), link.name]
extern fn GetColor(hex_value u32) Color;

$[fn.abi(c), link.name]
extern fn GetPixelColor(src_ptr *opaque, format PixelFormat) Color;

$[fn.abi(c), link.name]
extern fn SetPixelColor(dst_ptr *mut opaque, color Color, format PixelFormat);

$[fn.abi(c), link.name]
extern fn GetPixelDataSize(width i32, height i32, format PixelFormat) i32;

impl Color {
	/// Reports whether two colors have identical RGBA components.
	pub fn is_equal(self Self, other Color) bool {
		ColorIsEqual(self, other)
	}

	/// Returns a copy of `self` with alpha set to `alpha` (`0.0` to `1.0`).
	pub fn fade(self Self, alpha f32) Color {
		Fade(self, alpha)
	}

	/// Returns the packed hexadecimal value (`0xRRGGBBAA`) of `self`.
	pub fn to_int(self Self) i32 {
		ColorToInt(self)
	}

	/// Converts `self` to normalized floating-point RGBA components in `0.0..=1.0`.
	pub fn normalize(self Self) Vector4 {
		ColorNormalize(self)
	}

	/// Converts `self` to HSV (hue `0..=360`, saturation and value `0..=1`).
	pub fn to_hsv(self Self) Vector3 {
		ColorToHSV(self)
	}

	/// Returns `self` multiplied by `tint`.
	pub fn tint(self Self, tint Color) Color {
		ColorTint(self, tint)
	}

	/// Returns `self` with brightness adjusted by `factor` (`-1.0` to `1.0`).
	pub fn brightness(self Self, factor f32) Color {
		ColorBrightness(self, factor)
	}

	/// Returns `self` with contrast adjusted by `contrast` (`-1.0` to `1.0`).
	pub fn contrast(self Self, contrast f32) Color {
		ColorContrast(self, contrast)
	}

	/// Returns `self` with alpha replaced by `alpha` (`0.0` to `1.0`).
	pub fn alpha(self Self, alpha f32) Color {
		ColorAlpha(self, alpha)
	}

	/// Alpha-blends `src` tinted with `tint` onto `self`.
	pub fn alpha_blend(self Self, src Color, tint Color) Color {
		ColorAlphaBlend(self, src, tint)
	}

	/// Linearly interpolates between `self` and `other` by `factor` (`0.0` to `1.0`).
	pub fn lerp(self Self, other Color, factor f32) Color {
		ColorLerp(self, other, factor)
	}
}

/// Standard raylib color palette and color/pixel conversion helpers.
pub mod color {
	/// Light gray (`200, 200, 200, 255`).
	pub const let LIGHTGRAY Color = .{ r = 200, g = 200, b = 200, a = 255 };

	/// Gray (`130, 130, 130, 255`).
	pub const let GRAY Color = .{ r = 130, g = 130, b = 130, a = 255 };

	/// Dark gray (`80, 80, 80, 255`).
	pub const let DARKGRAY Color = .{ r = 80, g = 80, b = 80, a = 255 };

	/// Yellow (`253, 249, 0, 255`).
	pub const let YELLOW Color = .{ r = 253, g = 249, b = 0, a = 255 };

	/// Gold (`255, 203, 0, 255`).
	pub const let GOLD Color = .{ r = 255, g = 203, b = 0, a = 255 };

	/// Orange (`255, 161, 0, 255`).
	pub const let ORANGE Color = .{ r = 255, g = 161, b = 0, a = 255 };

	/// Pink (`255, 109, 194, 255`).
	pub const let PINK Color = .{ r = 255, g = 109, b = 194, a = 255 };

	/// Red (`230, 41, 55, 255`).
	pub const let RED Color = .{ r = 230, g = 41, b = 55, a = 255 };

	/// Maroon (`190, 33, 55, 255`).
	pub const let MAROON Color = .{ r = 190, g = 33, b = 55, a = 255 };

	/// Green (`0, 228, 48, 255`).
	pub const let GREEN Color = .{ r = 0, g = 228, b = 48, a = 255 };

	/// Lime (`0, 158, 47, 255`).
	pub const let LIME Color = .{ r = 0, g = 158, b = 47, a = 255 };

	/// Dark green (`0, 117, 44, 255`).
	pub const let DARKGREEN Color = .{ r = 0, g = 117, b = 44, a = 255 };

	/// Sky blue (`102, 191, 255, 255`).
	pub const let SKYBLUE Color = .{ r = 102, g = 191, b = 255, a = 255 };

	/// Blue (`0, 121, 241, 255`).
	pub const let BLUE Color = .{ r = 0, g = 121, b = 241, a = 255 };

	/// Dark blue (`0, 82, 172, 255`).
	pub const let DARKBLUE Color = .{ r = 0, g = 82, b = 172, a = 255 };

	/// Purple (`200, 122, 255, 255`).
	pub const let PURPLE Color = .{ r = 200, g = 122, b = 255, a = 255 };

	/// Violet (`135, 60, 190, 255`).
	pub const let VIOLET Color = .{ r = 135, g = 60, b = 190, a = 255 };

	/// Dark purple (`112, 31, 126, 255`).
	pub const let DARKPURPLE Color = .{ r = 112, g = 31, b = 126, a = 255 };

	/// Beige (`211, 176, 131, 255`).
	pub const let BEIGE Color = .{ r = 211, g = 176, b = 131, a = 255 };

	/// Brown (`127, 106, 79, 255`).
	pub const let BROWN Color = .{ r = 127, g = 106, b = 79, a = 255 };

	/// Dark brown (`76, 63, 47, 255`).
	pub const let DARKBROWN Color = .{ r = 76, g = 63, b = 47, a = 255 };

	/// White (`255, 255, 255, 255`).
	pub const let WHITE Color = .{ r = 255, g = 255, b = 255, a = 255 };

	/// Black (`0, 0, 0, 255`).
	pub const let BLACK Color = .{ r = 0, g = 0, b = 0, a = 255 };

	/// Blank transparent color (`0, 0, 0, 0`).
	pub const let BLANK Color = .{ r = 0, g = 0, b = 0, a = 0 };

	/// Magenta (`255, 0, 255, 255`).
	pub const let MAGENTA Color = .{ r = 255, g = 0, b = 255, a = 255 };

	/// Raylib signature off-white (`245, 245, 245, 255`).
	pub const let RAYWHITE Color = .{ r = 245, g = 245, b = 245, a = 255 };

	/// Constructs a `Color` from a packed hexadecimal `0xRRGGBBAA` integer.
	pub fn from_int(hex_value u32) Color {
		GetColor(hex_value)
	}

	/// Constructs a `Color` from normalized floating-point RGBA values (`0.0..=1.0`).
	pub fn from_normalized(normalized Vector4) Color {
		ColorFromNormalized(normalized)
	}

	/// Constructs a `Color` from HSV values (hue `0..=360`, saturation and value `0..=1`).
	pub fn from_hsv(hue f32, saturation f32, value f32) Color {
		ColorFromHSV(hue, saturation, value)
	}

	/// Decodes a single pixel from `src_ptr` in the given pixel format.
	pub fn pixel_color(src_ptr *opaque, format PixelFormat) Color {
		GetPixelColor(src_ptr, format)
	}

	/// Encodes `color` into `dst_ptr` using the given pixel format.
	pub fn set_pixel_color(dst_ptr *mut opaque, color Color, format PixelFormat) {
		SetPixelColor(dst_ptr, color, format);
	}

	/// Returns the byte size required to store a `width`x`height` image in `format`.
	pub fn pixel_data_size(width i32, height i32, format PixelFormat) i32 {
		GetPixelDataSize(width, height, format)
	}
}

impl Disposable for AutomationEventList {
	fn destroy(self *Self) {
		UnloadAutomationEventList(*self);
	}
}

impl AutomationEventList {
	/// Unloads the automation event list's heap allocation.
	pub fn unload(self Self) {
		UnloadAutomationEventList(self);
	}

	/// Exports the automation event list to a text file at `file_name`.
	pub fn export_file(self Self, file_name [*]u8) bool {
		ExportAutomationEventList(self, file_name)
	}

	/// Sets `self` as the active target list for automation event recording.
	pub fn set_active(self *mut Self) {
		SetAutomationEventList(self);
	}
}

/// Sets the maximum target frames per second.
pub fn set_target_fps(fps i32) {
	SetTargetFPS(fps);
}

/// Returns the delta time in seconds for the last drawn frame.
pub fn frame_time() f32 {
	GetFrameTime()
}

/// Returns elapsed time in seconds since window initialization.
pub fn time() f64 {
	GetTime()
}

/// Returns the current frames per second.
pub fn fps() i32 {
	GetFPS()
}

/// Swaps the back buffer with the front buffer (custom frame control).
pub fn swap_screen_buffer() {
	SwapScreenBuffer();
}

/// Polls all pending input events (custom frame control).
pub fn poll_input_events() {
	PollInputEvents();
}

/// Halts execution for `seconds` seconds.
pub fn wait_time(seconds f64) {
	WaitTime(seconds);
}

/// Takes a screenshot of the current screen and saves it to `file_name`.
pub fn take_screenshot(file_name [*]u8) {
	TakeScreenshot(file_name);
}

/// Sets initialization configuration flags prior to window creation.
pub fn set_config_flags(flags ConfigFlags) {
	SetConfigFlags(flags);
}

/// Opens `url` in the default system browser if available.
pub fn open_url(url [*]u8) {
	OpenURL(url);
}

/// Pseudo-random number generation helpers.
pub mod random {
	/// Sets the seed for raylib's random number generator.
	pub fn set_seed(seed u32) {
		SetRandomSeed(seed);
	}

	/// Returns a random integer in the inclusive range `[min, max]`.
	pub fn value(min i32, max i32) i32 {
		GetRandomValue(min, max)
	}

	/// Allocates a sequence of `count` unique random values in `[min, max]`.
	$!diag.discard("unload sequence with random.unload_sequence")
	pub fn load_sequence(count u32, min i32, max i32) ?[*]mut i32 {
		LoadRandomSequence(count, min, max)
	}

	/// Frees a random sequence returned by `load_sequence`.
	pub fn unload_sequence(sequence ?[*]mut i32) {
		UnloadRandomSequence(sequence);
	}
}

/// Trace logging configuration and output helpers.
pub mod log {
	/// Sets the minimum trace log severity threshold.
	pub fn set_level(log_level TraceLogLevel) {
		SetTraceLogLevel(log_level);
	}

	/// Emits a formatted trace log message at `log_level`.
	$[fn.abi(c), link.name("TraceLog")]
	pub extern fn trace(log_level TraceLogLevel, text [*]u8, ...);

	/// Registers a custom trace logging callback.
	pub fn set_callback(callback TraceLogCallback) {
		SetTraceLogCallback(callback);
	}
}

/// Raylib internal memory allocator helpers.
pub mod mem {
	/// Allocates `size` bytes using raylib's internal allocator.
	$!diag.discard("free allocated memory with mem.free")
	pub fn alloc(size u32) ?*mut opaque {
		MemAlloc(size)
	}

	/// Reallocates `ptr` to `size` bytes using raylib's internal allocator.
	$!diag.discard("use or free reallocated pointer")
	pub fn realloc(ptr ?*mut opaque, size u32) ?*mut opaque {
		MemRealloc(ptr, size)
	}

	/// Frees memory allocated by raylib's internal allocator.
	pub fn free(ptr ?*mut opaque) {
		MemFree(ptr);
	}
}

/// Data compression, Base64 encoding, and cryptographic/checksum hashing helpers.
pub mod codec {
	/// Compresses `data` using DEFLATE; caller must free the result with `mem.free`.
	$!diag.discard("free compressed buffer with mem.free")
	pub fn compress(data [*]u8, data_size i32, comp_data_size *mut i32) ?[*]mut u8 {
		CompressData(data, data_size, comp_data_size)
	}

	/// Decompresses DEFLATE `comp_data`; caller must free the result with `mem.free`.
	$!diag.discard("free decompressed buffer with mem.free")
	pub fn decompress(comp_data [*]u8, comp_data_size i32, data_size *mut i32) ?[*]mut u8 {
		DecompressData(comp_data, comp_data_size, data_size)
	}

	/// Encodes `data` to a NUL-terminated Base64 string; free with `mem.free`.
	$!diag.discard("free Base64 buffer with mem.free")
	pub fn encode_base64(data [*]u8, data_size i32, output_size *mut i32) ?[*]mut u8 {
		EncodeDataBase64(data, data_size, output_size)
	}

	/// Decodes a NUL-terminated Base64 string; free with `mem.free`.
	$!diag.discard("free decoded buffer with mem.free")
	pub fn decode_base64(text [*]u8, output_size *mut i32) ?[*]mut u8 {
		DecodeDataBase64(text, output_size)
	}

	/// Computes the CRC32 checksum of `data`.
	pub fn crc32(data [*]u8, data_size i32) u32 {
		ComputeCRC32(data, data_size)
	}

	/// Computes the MD5 digest of `data` (returns pointer to static 4x`u32` buffer).
	pub fn md5(data [*]u8, data_size i32) [*]mut u32 {
		ComputeMD5(data, data_size)
	}

	/// Computes the SHA-1 digest of `data` (returns pointer to static 5x`u32` buffer).
	pub fn sha1(data [*]u8, data_size i32) [*]mut u32 {
		ComputeSHA1(data, data_size)
	}

	/// Computes the SHA-256 digest of `data` (returns pointer to static 8x`u32` buffer).
	pub fn sha256(data [*]u8, data_size i32) [*]mut u32 {
		ComputeSHA256(data, data_size)
	}
}

/// Automation event recording and playback helpers.
pub mod automation {
	/// Loads an automation event list from `file_name`, or creates an empty list if null.
	$!diag.discard("unload list with AutomationEventList.unload or dispose")
	pub fn load(file_name ?[*]u8) AutomationEventList {
		LoadAutomationEventList(file_name)
	}

	/// Unloads an automation event list.
	pub fn unload(list AutomationEventList) {
		UnloadAutomationEventList(list);
	}

	/// Exports `list` as a text file to `file_name`.
	pub fn export_file(list AutomationEventList, file_name [*]u8) bool {
		ExportAutomationEventList(list, file_name)
	}

	/// Sets the automation event list to record into (or null to clear).
	pub fn set_list(list ?*mut AutomationEventList) {
		SetAutomationEventList(list);
	}

	/// Sets the base frame index used when recording automation events.
	pub fn set_base_frame(frame i32) {
		SetAutomationEventBaseFrame(frame);
	}

	/// Starts recording automation events into the configured list.
	pub fn start_recording() {
		StartAutomationEventRecording();
	}

	/// Stops recording automation events.
	pub fn stop_recording() {
		StopAutomationEventRecording();
	}

	/// Plays back a single recorded automation event.
	pub fn play(event AutomationEvent) {
		PlayAutomationEvent(event);
	}
}
