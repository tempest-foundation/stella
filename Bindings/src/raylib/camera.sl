mod bind.raylib.camera;
import "./raylib.sl";

/// 3D camera defining position, target, up orientation, field of view, and projection.
$mem.repr(c)
pub struct Camera3D {
	pub position bind.raylib.Vector3,
	pub target bind.raylib.Vector3,
	pub up bind.raylib.Vector3,
	pub fovy f32,
	pub projection bind.raylib.CameraProjection
}

/// Default camera type alias referring to `Camera3D`.
pub const let Camera type = Camera3D;

/// 2D camera defining screen-space offset, world target, rotation, and zoom.
$mem.repr(c)
pub struct Camera2D {
	pub offset bind.raylib.Vector2,
	pub target bind.raylib.Vector2,
	pub rotation f32,
	pub zoom f32
}

$[fn.abi(c), link.name]
extern fn UpdateCamera(camera *mut Camera3D, mode bind.raylib.CameraMode);

$[fn.abi(c), link.name]
extern fn UpdateCameraPro(
	camera *mut Camera3D,
	movement bind.raylib.Vector3,
	rotation bind.raylib.Vector3,
	zoom f32
);

$[fn.abi(c), link.name]
extern fn GetScreenToWorldRay(position bind.raylib.Vector2, camera Camera3D) bind.raylib.Ray;

$[fn.abi(c), link.name]
extern fn GetScreenToWorldRayEx(
	position bind.raylib.Vector2,
	camera Camera3D,
	width i32,
	height i32
) bind.raylib.Ray;

$[fn.abi(c), link.name]
extern fn GetWorldToScreen(position bind.raylib.Vector3, camera Camera3D) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetWorldToScreenEx(
	position bind.raylib.Vector3,
	camera Camera3D,
	width i32,
	height i32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetWorldToScreen2D(position bind.raylib.Vector2, camera Camera2D) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetScreenToWorld2D(position bind.raylib.Vector2, camera Camera2D) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetCameraMatrix(camera Camera3D) bind.raylib.Matrix;

$[fn.abi(c), link.name]
extern fn GetCameraMatrix2D(camera Camera2D) bind.raylib.Matrix;

impl Camera3D {
	/// Updates the camera position and orientation using a built-in camera mode.
	pub fn update(self *mut Self, mode bind.raylib.CameraMode) {
		UpdateCamera(self, mode);
	}

	/// Updates the camera with explicit movement, rotation, and zoom deltas.
	pub fn update_pro(
		self *mut Self,
		movement bind.raylib.Vector3,
		rotation bind.raylib.Vector3,
		zoom f32
	) {
		UpdateCameraPro(self, movement, rotation, zoom);
	}

	/// Returns the 4x4 view transform matrix of the camera.
	pub fn matrix(self Self) bind.raylib.Matrix {
		GetCameraMatrix(self)
	}

	/// Computes a 3D world-space ray from a screen-space coordinate.
	pub fn screen_to_world_ray(self Self, position bind.raylib.Vector2) bind.raylib.Ray {
		GetScreenToWorldRay(position, self)
	}

	/// Computes a 3D world-space ray from a viewport coordinate of size `width`x`height`.
	pub fn screen_to_world_ray_ex(
		self Self,
		position bind.raylib.Vector2,
		width i32,
		height i32
	) bind.raylib.Ray {
		GetScreenToWorldRayEx(position, self, width, height)
	}

	/// Projects a 3D world-space coordinate into 2D screen space.
	pub fn world_to_screen(self Self, position bind.raylib.Vector3) bind.raylib.Vector2 {
		GetWorldToScreen(position, self)
	}

	/// Projects a 3D world-space coordinate into a viewport of size `width`x`height`.
	pub fn world_to_screen_ex(
		self Self,
		position bind.raylib.Vector3,
		width i32,
		height i32
	) bind.raylib.Vector2 {
		GetWorldToScreenEx(position, self, width, height)
	}
}

impl Camera2D {
	/// Returns the 4x4 transform matrix of the 2D camera.
	pub fn matrix(self Self) bind.raylib.Matrix {
		GetCameraMatrix2D(self)
	}

	/// Converts a 2D world-space position into screen space.
	pub fn world_to_screen(self Self, position bind.raylib.Vector2) bind.raylib.Vector2 {
		GetWorldToScreen2D(position, self)
	}

	/// Converts a 2D screen-space position into world space.
	pub fn screen_to_world(self Self, position bind.raylib.Vector2) bind.raylib.Vector2 {
		GetScreenToWorld2D(position, self)
	}
}

/// Updates `cam` using a built-in camera mode.
pub fn update(cam *mut Camera3D, mode bind.raylib.CameraMode) {
	UpdateCamera(cam, mode);
}

/// Updates `cam` with explicit movement, rotation, and zoom deltas.
pub fn update_pro(
	cam *mut Camera3D,
	movement bind.raylib.Vector3,
	rotation bind.raylib.Vector3,
	zoom f32
) {
	UpdateCameraPro(cam, movement, rotation, zoom);
}

/// Returns the 4x4 view transform matrix for `cam`.
pub fn matrix(cam Camera3D) bind.raylib.Matrix {
	GetCameraMatrix(cam)
}

/// Returns the 4x4 transform matrix for a 2D camera.
pub fn matrix_2d(cam Camera2D) bind.raylib.Matrix {
	GetCameraMatrix2D(cam)
}

/// Screen-space to world-space unprojection helpers.
pub mod screen_to_world {
	/// Computes a 3D ray from screen-space `position` through `cam`.
	pub fn ray(position bind.raylib.Vector2, cam Camera3D) bind.raylib.Ray {
		GetScreenToWorldRay(position, cam)
	}

	/// Computes a 3D ray from `position` in a `width`x`height` viewport through `cam`.
	pub fn ray_ex(
		position bind.raylib.Vector2,
		cam Camera3D,
		width i32,
		height i32
	) bind.raylib.Ray {
		GetScreenToWorldRayEx(position, cam, width, height)
	}

	/// Converts 2D screen-space `position` to world space using `cam`.
	pub fn point_2d(position bind.raylib.Vector2, cam Camera2D) bind.raylib.Vector2 {
		GetScreenToWorld2D(position, cam)
	}
}

/// World-space to screen-space projection helpers.
pub mod world_to_screen {
	/// Projects 3D world-space `position` to screen space using `cam`.
	pub fn point(position bind.raylib.Vector3, cam Camera3D) bind.raylib.Vector2 {
		GetWorldToScreen(position, cam)
	}

	/// Projects 3D world-space `position` into a `width`x`height` viewport using `cam`.
	pub fn point_ex(
		position bind.raylib.Vector3,
		cam Camera3D,
		width i32,
		height i32
	) bind.raylib.Vector2 {
		GetWorldToScreenEx(position, cam, width, height)
	}

	/// Converts 2D world-space `position` to screen space using `cam`.
	pub fn point_2d(position bind.raylib.Vector2, cam Camera2D) bind.raylib.Vector2 {
		GetWorldToScreen2D(position, cam)
	}
}
