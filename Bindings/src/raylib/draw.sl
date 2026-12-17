mod bind.raylib.draw;
import "./camera.sl";
import "./raylib.sl";
import "./shader.sl";
import "./textures.sl";
import "./vr.sl";

$[fn.abi(c), link.name]
extern fn ClearBackground(color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn BeginDrawing();

$[fn.abi(c), link.name]
extern fn EndDrawing();

$[fn.abi(c), link.name]
extern fn BeginMode2D(camera bind.raylib.camera.Camera2D);

$[fn.abi(c), link.name]
extern fn EndMode2D();

$[fn.abi(c), link.name]
extern fn BeginMode3D(camera bind.raylib.camera.Camera3D);

$[fn.abi(c), link.name]
extern fn EndMode3D();

$[fn.abi(c), link.name]
extern fn BeginTextureMode(target bind.raylib.textures.RenderTexture);

$[fn.abi(c), link.name]
extern fn EndTextureMode();

$[fn.abi(c), link.name]
extern fn BeginShaderMode(shader bind.raylib.shader.Shader);

$[fn.abi(c), link.name]
extern fn EndShaderMode();

$[fn.abi(c), link.name]
extern fn BeginBlendMode(mode bind.raylib.BlendMode);

$[fn.abi(c), link.name]
extern fn EndBlendMode();

$[fn.abi(c), link.name]
extern fn BeginScissorMode(x i32, y i32, width i32, height i32);

$[fn.abi(c), link.name]
extern fn EndScissorMode();

$[fn.abi(c), link.name]
extern fn BeginVrStereoMode(config bind.raylib.vr.VrStereoConfig);

$[fn.abi(c), link.name]
extern fn EndVrStereoMode();

/// Clears the active framebuffer to `color`.
pub fn clear_background(color bind.raylib.Color) {
	ClearBackground(color);
}

/// Begins canvas framebuffer rendering for the current frame.
pub fn begin() {
	BeginDrawing();
}

/// Ends canvas framebuffer rendering and swaps buffers.
pub fn end() {
	EndDrawing();
}

/// 2D camera drawing mode scope helpers.
pub mod mode_2d {
	/// Begins 2D rendering transformed by `camera`.
	pub fn begin(camera bind.raylib.camera.Camera2D) {
		BeginMode2D(camera);
	}

	/// Ends 2D camera rendering mode.
	pub fn end() {
		EndMode2D();
	}
}

/// 3D camera drawing mode scope helpers.
pub mod mode_3d {
	/// Begins 3D rendering transformed by `camera`.
	pub fn begin(camera bind.raylib.camera.Camera3D) {
		BeginMode3D(camera);
	}

	/// Ends 3D camera rendering mode and returns to default 2D orthographic mode.
	pub fn end() {
		EndMode3D();
	}
}

/// Render-texture offscreen drawing mode scope helpers.
pub mod texture_mode {
	/// Begins rendering into `target`.
	pub fn begin(target bind.raylib.textures.RenderTexture) {
		BeginTextureMode(target);
	}

	/// Ends rendering into the active render texture.
	pub fn end() {
		EndTextureMode();
	}
}

/// Custom shader drawing mode scope helpers.
pub mod shader_mode {
	/// Begins rendering with custom `shader`.
	pub fn begin(shader bind.raylib.shader.Shader) {
		BeginShaderMode(shader);
	}

	/// Ends custom shader rendering and restores the default shader.
	pub fn end() {
		EndShaderMode();
	}
}

/// Color blending mode scope helpers.
pub mod blend_mode {
	/// Begins rendering with color blending `mode`.
	pub fn begin(mode bind.raylib.BlendMode) {
		BeginBlendMode(mode);
	}

	/// Ends custom blending and restores default alpha blending.
	pub fn end() {
		EndBlendMode();
	}
}

/// Scissor clipping rectangle scope helpers.
pub mod scissor_mode {
	/// Restricts subsequent drawing to the screen rectangle `(x, y, width, height)`.
	pub fn begin(x i32, y i32, width i32, height i32) {
		BeginScissorMode(x, y, width, height);
	}

	/// Disables scissor clipping.
	pub fn end() {
		EndScissorMode();
	}
}

/// VR stereo rendering mode scope helpers.
pub mod vr_stereo_mode {
	/// Begins VR stereo rendering with `config`.
	pub fn begin(config bind.raylib.vr.VrStereoConfig) {
		BeginVrStereoMode(config);
	}

	/// Ends VR stereo rendering.
	pub fn end() {
		EndVrStereoMode();
	}
}
