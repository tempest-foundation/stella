mod bind.raylib.vr;
import "./raylib.sl";

/// Head-mounted display hardware parameters for VR stereo rendering.
$mem.repr(c)
pub struct VrDeviceInfo {
	pub h_resolution i32,
	pub v_resolution i32,
	pub h_screen_size f32,
	pub v_screen_size f32,
	pub eye_to_screen_distance f32,
	pub lens_separation_distance f32,
	pub interpupillary_distance f32,
	pub lens_distortion_values [4]f32,
	pub chroma_ab_correction [4]f32
}

/// Computed per-eye matrices and lens distortion parameters for VR stereo rendering.
$mem.repr(c)
pub struct VrStereoConfig {
	pub projection [2]bind.raylib.Matrix,
	pub view_offset [2]bind.raylib.Matrix,
	pub left_lens_center [2]f32,
	pub right_lens_center [2]f32,
	pub left_screen_center [2]f32,
	pub right_screen_center [2]f32,
	pub scale [2]f32,
	pub scale_in [2]f32
}

$[fn.abi(c), link.name]
extern fn LoadVrStereoConfig(device VrDeviceInfo) VrStereoConfig;

$[fn.abi(c), link.name]
extern fn UnloadVrStereoConfig(config VrStereoConfig);

impl bind.raylib.Disposable for VrStereoConfig {
	fn destroy(self *Self) {
		UnloadVrStereoConfig(*self);
	}
}

impl VrStereoConfig {
	/// Unloads the VR stereo configuration.
	pub fn unload(self Self) {
		UnloadVrStereoConfig(self);
	}
}

/// Computes a `VrStereoConfig` for the given head-mounted display parameters.
$!diag.discard("unload config with VrStereoConfig.unload or dispose")
pub fn load_stereo_config(device VrDeviceInfo) VrStereoConfig {
	LoadVrStereoConfig(device)
}

/// Unloads a `VrStereoConfig`.
pub fn unload_stereo_config(config VrStereoConfig) {
	UnloadVrStereoConfig(config);
}
