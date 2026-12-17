mod bind.raylib.shader;
import "./raylib.sl";
import "./textures.sl";

/// GPU shader program handle and cached attribute/uniform locations.
$mem.repr(c)
pub struct Shader {
	pub id u32,
	pub locs ?[*]mut i32
}

$[fn.abi(c), link.name]
extern fn LoadShader(vs_file_name ?[*]u8, fs_file_name ?[*]u8) Shader;

$[fn.abi(c), link.name]
extern fn LoadShaderFromMemory(vs_code ?[*]u8, fs_code ?[*]u8) Shader;

$[fn.abi(c), link.name]
extern fn IsShaderValid(shader Shader) bool;

$[fn.abi(c), link.name]
extern fn GetShaderLocation(shader Shader, uniform_name [*]u8) i32;

$[fn.abi(c), link.name]
extern fn GetShaderLocationAttrib(shader Shader, attrib_name [*]u8) i32;

$[fn.abi(c), link.name]
extern fn SetShaderValue(
	shader Shader,
	loc_index i32,
	value *opaque,
	uniform_type bind.raylib.ShaderUniformDataType
);

$[fn.abi(c), link.name]
extern fn SetShaderValueV(
	shader Shader,
	loc_index i32,
	value *opaque,
	uniform_type bind.raylib.ShaderUniformDataType,
	count i32
);

$[fn.abi(c), link.name]
extern fn SetShaderValueMatrix(shader Shader, loc_index i32, mat bind.raylib.Matrix);

$[fn.abi(c), link.name]
extern fn SetShaderValueTexture(
	shader Shader,
	loc_index i32,
	texture bind.raylib.textures.Texture
);

$[fn.abi(c), link.name]
extern fn UnloadShader(shader Shader);

impl bind.raylib.Disposable for Shader {
	fn destroy(self *Self) {
		UnloadShader(*self);
	}
}

impl Shader {
	/// Reports whether the shader program is loaded on the GPU.
	pub fn is_valid(self Self) bool {
		IsShaderValid(self)
	}

	/// Returns the uniform location index for `uniform_name`, or -1 if not found.
	pub fn location(self Self, uniform_name [*]u8) i32 {
		GetShaderLocation(self, uniform_name)
	}

	/// Returns the vertex attribute location index for `attrib_name`, or -1 if not found.
	pub fn location_attrib(self Self, attrib_name [*]u8) i32 {
		GetShaderLocationAttrib(self, attrib_name)
	}

	/// Uploads a single uniform value to `loc_index`.
	pub fn set_value(
		self Self,
		loc_index i32,
		value *opaque,
		uniform_type bind.raylib.ShaderUniformDataType
	) {
		SetShaderValue(self, loc_index, value, uniform_type);
	}

	/// Uploads an array of `count` uniform values to `loc_index`.
	pub fn set_value_v(
		self Self,
		loc_index i32,
		value *opaque,
		uniform_type bind.raylib.ShaderUniformDataType,
		count i32
	) {
		SetShaderValueV(self, loc_index, value, uniform_type, count);
	}

	/// Uploads a 4x4 matrix uniform to `loc_index`.
	pub fn set_value_matrix(self Self, loc_index i32, mat bind.raylib.Matrix) {
		SetShaderValueMatrix(self, loc_index, mat);
	}

	/// Binds `texture` to sampler uniform `loc_index`.
	pub fn set_value_texture(
		self Self,
		loc_index i32,
		texture bind.raylib.textures.Texture
	) {
		SetShaderValueTexture(self, loc_index, texture);
	}

	/// Unloads the shader program from GPU memory.
	pub fn unload(self Self) {
		UnloadShader(self);
	}
}

/// Loads a shader from vertex and/or fragment source files (either may be null).
$!diag.discard("unload loaded Shader")
pub fn load(vs_file_name ?[*]u8, fs_file_name ?[*]u8) Shader {
	LoadShader(vs_file_name, fs_file_name)
}

/// Compiles a shader from in-memory vertex and/or fragment GLSL source strings.
$!diag.discard("unload loaded Shader")
pub fn from_memory(vs_code ?[*]u8, fs_code ?[*]u8) Shader {
	LoadShaderFromMemory(vs_code, fs_code)
}
