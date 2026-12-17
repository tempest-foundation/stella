mod bind.raylib.models;
import "./camera.sl";
import "./raylib.sl";
import "./shader.sl";
import "./textures.sl";

/// Vertex geometry buffers and OpenGL VAO/VBO identifiers.
$mem.repr(c)
pub struct Mesh {
	pub vertex_count i32,
	pub triangle_count i32,
	pub vertices ?[*]mut f32,
	pub texcoords ?[*]mut f32,
	pub texcoords2 ?[*]mut f32,
	pub normals ?[*]mut f32,
	pub tangents ?[*]mut f32,
	pub colors ?[*]mut u8,
	pub indices ?[*]mut u16,
	pub bone_count i32,
	pub bone_indices ?[*]mut u8,
	pub bone_weights ?[*]mut f32,
	pub anim_vertices ?[*]mut f32,
	pub anim_normals ?[*]mut f32,
	pub vao_id u32,
	pub vbo_id ?[*]mut u32
}

/// Single material channel binding a texture, tint color, and scalar factor.
$mem.repr(c)
pub struct MaterialMap {
	pub texture bind.raylib.textures.Texture,
	pub color bind.raylib.Color,
	pub value f32
}

/// Surface material combining a shader, map table, and generic parameters.
$mem.repr(c)
pub struct Material {
	pub shader bind.raylib.shader.Shader,
	pub maps ?[*]mut MaterialMap,
	pub params [4]f32
}

/// 3D affine transform composed of translation, quaternion rotation, and scale.
$mem.repr(c)
pub struct Transform {
	pub translation bind.raylib.Vector3,
	pub rotation bind.raylib.Quaternion,
	pub scale bind.raylib.Vector3
}

/// Array of bone transforms representing a skeletal animation pose.
pub const let ModelAnimPose type = ?[*]mut Transform;

/// Skeletal animation bone name and parent index.
$mem.repr(c)
pub struct BoneInfo {
	pub name [32]u8,
	pub parent i32
}

/// Skeletal animation bone hierarchy and bind pose (raylib 6.2 layout).
$mem.repr(c)
pub struct ModelSkeleton {
	pub bone_count u32,
	pub bones ?[*]mut BoneInfo,
	pub bind_pose ModelAnimPose
}

/// 3D model combining meshes, materials, local transform, and skeletal data (raylib 6.2 layout).
$mem.repr(c)
pub struct Model {
	pub transform bind.raylib.Matrix,
	pub mesh_count i32,
	pub material_count i32,
	pub meshes ?[*]mut Mesh,
	pub materials ?[*]mut Material,
	pub mesh_material ?[*]mut i32,
	pub skeleton ModelSkeleton,
	pub current_pose ModelAnimPose,
	pub bone_matrices ?[*]mut bind.raylib.Matrix
}

/// Skeletal animation clip containing per-keyframe bone poses (raylib 6.2 layout).
$mem.repr(c)
pub struct ModelAnimation {
	pub name [32]u8,
	pub bone_count u32,
	pub keyframe_count i32,
	pub keyframe_poses ?[*]mut ModelAnimPose
}

$[fn.abi(c), link.name]
extern fn DrawLine3D(
	start_pos bind.raylib.Vector3,
	end_pos bind.raylib.Vector3,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawPoint3D(position bind.raylib.Vector3, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawCircle3D(
	center bind.raylib.Vector3,
	radius f32,
	rotation_axis bind.raylib.Vector3,
	rotation_angle f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangle3D(
	v1 bind.raylib.Vector3,
	v2 bind.raylib.Vector3,
	v3 bind.raylib.Vector3,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangleStrip3D(
	points [*]bind.raylib.Vector3,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCube(
	position bind.raylib.Vector3,
	width f32,
	height f32,
	length f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCubeV(
	position bind.raylib.Vector3,
	size bind.raylib.Vector3,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCubeWires(
	position bind.raylib.Vector3,
	width f32,
	height f32,
	length f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCubeWiresV(
	position bind.raylib.Vector3,
	size bind.raylib.Vector3,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSphere(center_pos bind.raylib.Vector3, radius f32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawSphereEx(
	center_pos bind.raylib.Vector3,
	radius f32,
	rings i32,
	slices i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSphereWires(
	center_pos bind.raylib.Vector3,
	radius f32,
	rings i32,
	slices i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCylinder(
	position bind.raylib.Vector3,
	radius_top f32,
	radius_bottom f32,
	height f32,
	sides i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCylinderEx(
	start_pos bind.raylib.Vector3,
	end_pos bind.raylib.Vector3,
	start_radius f32,
	end_radius f32,
	sides i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCylinderWires(
	position bind.raylib.Vector3,
	radius_top f32,
	radius_bottom f32,
	height f32,
	sides i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCylinderWiresEx(
	start_pos bind.raylib.Vector3,
	end_pos bind.raylib.Vector3,
	start_radius f32,
	end_radius f32,
	sides i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCapsule(
	start_pos bind.raylib.Vector3,
	end_pos bind.raylib.Vector3,
	radius f32,
	rings i32,
	slices i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCapsuleWires(
	start_pos bind.raylib.Vector3,
	end_pos bind.raylib.Vector3,
	radius f32,
	rings i32,
	slices i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawPlane(
	center_pos bind.raylib.Vector3,
	size bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRay(ray bind.raylib.Ray, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawGrid(slices i32, spacing f32);

$[fn.abi(c), link.name]
extern fn LoadModel(file_name [*]u8) Model;

$[fn.abi(c), link.name]
extern fn LoadModelFromMesh(m Mesh) Model;

$[fn.abi(c), link.name]
extern fn IsModelValid(mdl Model) bool;

$[fn.abi(c), link.name]
extern fn UnloadModel(mdl Model);

$[fn.abi(c), link.name]
extern fn GetModelBoundingBox(mdl Model) bind.raylib.BoundingBox;

$[fn.abi(c), link.name]
extern fn DrawModel(
	mdl Model,
	position bind.raylib.Vector3,
	scale f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawModelEx(
	mdl Model,
	position bind.raylib.Vector3,
	rotation_axis bind.raylib.Vector3,
	rotation_angle f32,
	scale bind.raylib.Vector3,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawModelWires(
	mdl Model,
	position bind.raylib.Vector3,
	scale f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawModelWiresEx(
	mdl Model,
	position bind.raylib.Vector3,
	rotation_axis bind.raylib.Vector3,
	rotation_angle f32,
	scale bind.raylib.Vector3,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawBoundingBox(box bind.raylib.BoundingBox, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawBillboard(
	cam bind.raylib.camera.Camera3D,
	tex bind.raylib.textures.Texture,
	position bind.raylib.Vector3,
	scale f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawBillboardRec(
	cam bind.raylib.camera.Camera3D,
	tex bind.raylib.textures.Texture,
	rec bind.raylib.Rectangle,
	position bind.raylib.Vector3,
	size bind.raylib.Vector2,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawBillboardPro(
	cam bind.raylib.camera.Camera3D,
	tex bind.raylib.textures.Texture,
	rec bind.raylib.Rectangle,
	position bind.raylib.Vector3,
	up bind.raylib.Vector3,
	size bind.raylib.Vector2,
	origin bind.raylib.Vector2,
	rotation f32,
	tint bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn UploadMesh(m *mut Mesh, dynamic bool);

$[fn.abi(c), link.name]
extern fn UpdateMeshBuffer(m Mesh, index i32, data *opaque, data_size i32, offset i32);

$[fn.abi(c), link.name]
extern fn UnloadMesh(m Mesh);

$[fn.abi(c), link.name]
extern fn DrawMesh(m Mesh, mat Material, transform bind.raylib.Matrix);

$[fn.abi(c), link.name]
extern fn DrawMeshInstanced(
	m Mesh,
	mat Material,
	transforms [*]bind.raylib.Matrix,
	instances i32
);

$[fn.abi(c), link.name]
extern fn GetMeshBoundingBox(m Mesh) bind.raylib.BoundingBox;

$[fn.abi(c), link.name]
extern fn GenMeshTangents(m *mut Mesh);

$[fn.abi(c), link.name]
extern fn ExportMesh(m Mesh, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn ExportMeshAsCode(m Mesh, file_name [*]u8) bool;

$[fn.abi(c), link.name]
extern fn GenMeshPoly(sides i32, radius f32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshPlane(width f32, length f32, res_x i32, res_z i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshCube(width f32, height f32, length f32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshSphere(radius f32, rings i32, slices i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshHemiSphere(radius f32, rings i32, slices i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshCylinder(radius f32, height f32, slices i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshCone(radius f32, height f32, slices i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshTorus(radius f32, size f32, rad_seg i32, sides i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshKnot(radius f32, size f32, rad_seg i32, sides i32) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshHeightmap(
	heightmap bind.raylib.textures.Image,
	size bind.raylib.Vector3
) Mesh;

$[fn.abi(c), link.name]
extern fn GenMeshCubicmap(
	cubicmap bind.raylib.textures.Image,
	cube_size bind.raylib.Vector3
) Mesh;

$[fn.abi(c), link.name]
extern fn LoadMaterials(file_name [*]u8, material_count *mut i32) ?[*]mut Material;

$[fn.abi(c), link.name]
extern fn LoadMaterialDefault() Material;

$[fn.abi(c), link.name]
extern fn IsMaterialValid(mat Material) bool;

$[fn.abi(c), link.name]
extern fn UnloadMaterial(mat Material);

$[fn.abi(c), link.name]
extern fn SetMaterialTexture(
	mat *mut Material,
	map_type bind.raylib.MaterialMapIndex,
	tex bind.raylib.textures.Texture
);

$[fn.abi(c), link.name]
extern fn SetModelMeshMaterial(mdl *mut Model, mesh_id i32, material_id i32);

$[fn.abi(c), link.name]
extern fn LoadModelAnimations(file_name [*]u8, anim_count *mut i32) ?[*]mut ModelAnimation;

$[fn.abi(c), link.name]
extern fn UpdateModelAnimation(mdl Model, anim ModelAnimation, frame f32);

$[fn.abi(c), link.name]
extern fn UpdateModelAnimationEx(
	mdl Model,
	anim_a ModelAnimation,
	frame_a f32,
	anim_b ModelAnimation,
	frame_b f32,
	blend f32
);

$[fn.abi(c), link.name]
extern fn UnloadModelAnimations(animations ?[*]mut ModelAnimation, anim_count i32);

$[fn.abi(c), link.name]
extern fn IsModelAnimationValid(mdl Model, anim ModelAnimation) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionSpheres(
	center1 bind.raylib.Vector3,
	radius1 f32,
	center2 bind.raylib.Vector3,
	radius2 f32
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionBoxes(
	box1 bind.raylib.BoundingBox,
	box2 bind.raylib.BoundingBox
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionBoxSphere(
	box bind.raylib.BoundingBox,
	center bind.raylib.Vector3,
	radius f32
) bool;

$[fn.abi(c), link.name]
extern fn GetRayCollisionSphere(
	ray bind.raylib.Ray,
	center bind.raylib.Vector3,
	radius f32
) bind.raylib.RayCollision;

$[fn.abi(c), link.name]
extern fn GetRayCollisionBox(
	ray bind.raylib.Ray,
	box bind.raylib.BoundingBox
) bind.raylib.RayCollision;

$[fn.abi(c), link.name]
extern fn GetRayCollisionMesh(
	ray bind.raylib.Ray,
	m Mesh,
	transform bind.raylib.Matrix
) bind.raylib.RayCollision;

$[fn.abi(c), link.name]
extern fn GetRayCollisionTriangle(
	ray bind.raylib.Ray,
	p1 bind.raylib.Vector3,
	p2 bind.raylib.Vector3,
	p3 bind.raylib.Vector3
) bind.raylib.RayCollision;

$[fn.abi(c), link.name]
extern fn GetRayCollisionQuad(
	ray bind.raylib.Ray,
	p1 bind.raylib.Vector3,
	p2 bind.raylib.Vector3,
	p3 bind.raylib.Vector3,
	p4 bind.raylib.Vector3
) bind.raylib.RayCollision;

impl bind.raylib.Disposable for Mesh {
	fn destroy(self *Self) {
		UnloadMesh(*self);
	}
}

impl bind.raylib.Disposable for Material {
	fn destroy(self *Self) {
		UnloadMaterial(*self);
	}
}

impl bind.raylib.Disposable for Model {
	fn destroy(self *Self) {
		UnloadModel(*self);
	}
}

impl Mesh {
	/// Uploads vertex attribute data to the GPU and allocates VAO/VBO handles.
	pub fn upload(self *mut Self, dynamic bool) {
		UploadMesh(self, dynamic);
	}

	/// Updates GPU buffer `index` at byte `offset` with `data_size` bytes from `data`.
	pub fn update_buffer(self Self, index i32, data *opaque, data_size i32, offset i32) {
		UpdateMeshBuffer(self, index, data, data_size, offset);
	}

	/// Unloads mesh vertex data from CPU and GPU memory.
	pub fn unload(self Self) {
		UnloadMesh(self);
	}

	/// Draws `self` with `mat` and world `transform`.
	pub fn draw(self Self, mat Material, transform bind.raylib.Matrix) {
		DrawMesh(self, mat, transform);
	}

	/// Draws `instances` copies of `self` using per-instance `transforms`.
	pub fn draw_instanced(
		self Self,
		mat Material,
		transforms [*]bind.raylib.Matrix,
		instances i32
	) {
		DrawMeshInstanced(self, mat, transforms, instances);
	}

	/// Computes the axis-aligned bounding box of `self`.
	pub fn bounding_box(self Self) bind.raylib.BoundingBox {
		GetMeshBoundingBox(self)
	}

	/// Computes tangent vectors for `self` in-place.
	pub fn gen_tangents(self *mut Self) {
		GenMeshTangents(self);
	}

	/// Exports `self` to a 3D mesh file at `file_name`.
	pub fn export_file(self Self, file_name [*]u8) bool {
		ExportMesh(self, file_name)
	}

	/// Exports `self` as a C header file defining vertex attribute arrays.
	pub fn export_as_code(self Self, file_name [*]u8) bool {
		ExportMeshAsCode(self, file_name)
	}
}

impl Material {
	/// Reports whether the material shader and map textures are valid on the GPU.
	pub fn is_valid(self Self) bool {
		IsMaterialValid(self)
	}

	/// Unloads the material and its owned textures/shader from GPU memory.
	pub fn unload(self Self) {
		UnloadMaterial(self);
	}

	/// Assigns `tex` to material map slot `map_type`.
	pub fn set_texture(
		self *mut Self,
		map_type bind.raylib.MaterialMapIndex,
		tex bind.raylib.textures.Texture
	) {
		SetMaterialTexture(self, map_type, tex);
	}
}

impl Model {
	/// Reports whether the model meshes and GPU buffers are valid.
	pub fn is_valid(self Self) bool {
		IsModelValid(self)
	}

	/// Unloads the model and its meshes from CPU and GPU memory.
	pub fn unload(self Self) {
		UnloadModel(self);
	}

	/// Computes the combined axis-aligned bounding box across all meshes of `self`.
	pub fn bounding_box(self Self) bind.raylib.BoundingBox {
		GetModelBoundingBox(self)
	}

	/// Draws `self` at `position` with uniform `scale` and `tint`.
	pub fn draw(
		self Self,
		position bind.raylib.Vector3,
		scale f32,
		tint bind.raylib.Color
	) {
		DrawModel(self, position, scale, tint);
	}

	/// Draws `self` with custom rotation axis, angle, and non-uniform `scale`.
	pub fn draw_ex(
		self Self,
		position bind.raylib.Vector3,
		rotation_axis bind.raylib.Vector3,
		rotation_angle f32,
		scale bind.raylib.Vector3,
		tint bind.raylib.Color
	) {
		DrawModelEx(self, position, rotation_axis, rotation_angle, scale, tint);
	}

	/// Draws `self` as a wireframe at `position` with uniform `scale`.
	pub fn draw_wires(
		self Self,
		position bind.raylib.Vector3,
		scale f32,
		tint bind.raylib.Color
	) {
		DrawModelWires(self, position, scale, tint);
	}

	/// Draws `self` as a wireframe with custom rotation axis, angle, and `scale`.
	pub fn draw_wires_ex(
		self Self,
		position bind.raylib.Vector3,
		rotation_axis bind.raylib.Vector3,
		rotation_angle f32,
		scale bind.raylib.Vector3,
		tint bind.raylib.Color
	) {
		DrawModelWiresEx(self, position, rotation_axis, rotation_angle, scale, tint);
	}

	/// Assigns `material_id` to `mesh_id` within `self`.
	pub fn set_mesh_material(self *mut Self, mesh_id i32, material_id i32) {
		SetModelMeshMaterial(self, mesh_id, material_id);
	}

	/// Updates vertex buffers and bone matrices for `anim` at `frame`.
	pub fn update_animation(self Self, anim ModelAnimation, frame f32) {
		UpdateModelAnimation(self, anim, frame);
	}

	/// Blends two animations `anim_a` and `anim_b` by `blend` (`0.0..=1.0`).
	pub fn update_animation_ex(
		self Self,
		anim_a ModelAnimation,
		frame_a f32,
		anim_b ModelAnimation,
		frame_b f32,
		blend f32
	) {
		UpdateModelAnimationEx(self, anim_a, frame_a, anim_b, frame_b, blend);
	}

	/// Reports whether `anim` matches the skeleton of `self`.
	pub fn is_animation_valid(self Self, anim ModelAnimation) bool {
		IsModelAnimationValid(self, anim)
	}
}

/// Basic 3D geometry and billboard drawing helpers.
pub mod draw {
	/// Draws a 3D line segment between `start_pos` and `end_pos`.
	pub fn line(
		start_pos bind.raylib.Vector3,
		end_pos bind.raylib.Vector3,
		color bind.raylib.Color
	) {
		DrawLine3D(start_pos, end_pos, color);
	}

	/// Draws a single point in 3D space.
	pub fn point(position bind.raylib.Vector3, color bind.raylib.Color) {
		DrawPoint3D(position, color);
	}

	/// Draws a 3D circle oriented around `rotation_axis` by `rotation_angle` degrees.
	pub fn circle(
		center bind.raylib.Vector3,
		radius f32,
		rotation_axis bind.raylib.Vector3,
		rotation_angle f32,
		color bind.raylib.Color
	) {
		DrawCircle3D(center, radius, rotation_axis, rotation_angle, color);
	}

	/// Draws a filled 3D triangle (counter-clockwise vertex order).
	pub fn triangle(
		v1 bind.raylib.Vector3,
		v2 bind.raylib.Vector3,
		v3 bind.raylib.Vector3,
		color bind.raylib.Color
	) {
		DrawTriangle3D(v1, v2, v3, color);
	}

	/// Draws a 3D triangle strip defined by `points`.
	pub fn triangle_strip(
		points [*]bind.raylib.Vector3,
		point_count i32,
		color bind.raylib.Color
	) {
		DrawTriangleStrip3D(points, point_count, color);
	}

	/// Draws an XZ-aligned plane centered at `center_pos`.
	pub fn plane(
		center_pos bind.raylib.Vector3,
		size bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		DrawPlane(center_pos, size, color);
	}

	/// Draws a ray line in 3D space.
	pub fn ray(r bind.raylib.Ray, color bind.raylib.Color) {
		DrawRay(r, color);
	}

	/// Draws a ground reference grid centered at the world origin.
	pub fn grid(slices i32, spacing f32) {
		DrawGrid(slices, spacing);
	}

	/// Draws the wireframe of an axis-aligned `BoundingBox`.
	pub fn bounding_box(box bind.raylib.BoundingBox, color bind.raylib.Color) {
		DrawBoundingBox(box, color);
	}

	/// 3D cube drawing helpers.
	pub mod cube {
		/// Draws a filled cuboid centered at `position`.
		pub fn solid(
			position bind.raylib.Vector3,
			width f32,
			height f32,
			length f32,
			color bind.raylib.Color
		) {
			DrawCube(position, width, height, length, color);
		}

		/// Draws a filled cuboid using vector `size`.
		pub fn solid_v(
			position bind.raylib.Vector3,
			size bind.raylib.Vector3,
			color bind.raylib.Color
		) {
			DrawCubeV(position, size, color);
		}

		/// Draws a cuboid wireframe centered at `position`.
		pub fn wires(
			position bind.raylib.Vector3,
			width f32,
			height f32,
			length f32,
			color bind.raylib.Color
		) {
			DrawCubeWires(position, width, height, length, color);
		}

		/// Draws a cuboid wireframe using vector `size`.
		pub fn wires_v(
			position bind.raylib.Vector3,
			size bind.raylib.Vector3,
			color bind.raylib.Color
		) {
			DrawCubeWiresV(position, size, color);
		}
	}

	/// 3D sphere drawing helpers.
	pub mod sphere {
		/// Draws a filled sphere with default tessellation.
		pub fn solid(center_pos bind.raylib.Vector3, radius f32, color bind.raylib.Color) {
			DrawSphere(center_pos, radius, color);
		}

		/// Draws a filled sphere with explicit `rings` and `slices`.
		pub fn ex(
			center_pos bind.raylib.Vector3,
			radius f32,
			rings i32,
			slices i32,
			color bind.raylib.Color
		) {
			DrawSphereEx(center_pos, radius, rings, slices, color);
		}

		/// Draws a sphere wireframe with explicit `rings` and `slices`.
		pub fn wires(
			center_pos bind.raylib.Vector3,
			radius f32,
			rings i32,
			slices i32,
			color bind.raylib.Color
		) {
			DrawSphereWires(center_pos, radius, rings, slices, color);
		}
	}

	/// 3D cylinder and cone drawing helpers.
	pub mod cylinder {
		/// Draws a filled vertical cylinder or cone.
		pub fn solid(
			position bind.raylib.Vector3,
			radius_top f32,
			radius_bottom f32,
			height f32,
			sides i32,
			color bind.raylib.Color
		) {
			DrawCylinder(position, radius_top, radius_bottom, height, sides, color);
		}

		/// Draws a filled cylinder between `start_pos` and `end_pos`.
		pub fn ex(
			start_pos bind.raylib.Vector3,
			end_pos bind.raylib.Vector3,
			start_radius f32,
			end_radius f32,
			sides i32,
			color bind.raylib.Color
		) {
			DrawCylinderEx(start_pos, end_pos, start_radius, end_radius, sides, color);
		}

		/// Draws a vertical cylinder or cone wireframe.
		pub fn wires(
			position bind.raylib.Vector3,
			radius_top f32,
			radius_bottom f32,
			height f32,
			sides i32,
			color bind.raylib.Color
		) {
			DrawCylinderWires(position, radius_top, radius_bottom, height, sides, color);
		}

		/// Draws a cylinder wireframe between `start_pos` and `end_pos`.
		pub fn wires_ex(
			start_pos bind.raylib.Vector3,
			end_pos bind.raylib.Vector3,
			start_radius f32,
			end_radius f32,
			sides i32,
			color bind.raylib.Color
		) {
			DrawCylinderWiresEx(start_pos, end_pos, start_radius, end_radius, sides, color);
		}
	}

	/// 3D capsule drawing helpers.
	pub mod capsule {
		/// Draws a filled capsule with hemispherical caps at `start_pos` and `end_pos`.
		pub fn solid(
			start_pos bind.raylib.Vector3,
			end_pos bind.raylib.Vector3,
			radius f32,
			rings i32,
			slices i32,
			color bind.raylib.Color
		) {
			DrawCapsule(start_pos, end_pos, radius, rings, slices, color);
		}

		/// Draws a capsule wireframe with hemispherical caps at `start_pos` and `end_pos`.
		pub fn wires(
			start_pos bind.raylib.Vector3,
			end_pos bind.raylib.Vector3,
			radius f32,
			rings i32,
			slices i32,
			color bind.raylib.Color
		) {
			DrawCapsuleWires(start_pos, end_pos, radius, rings, slices, color);
		}
	}

	/// Camera-facing 3D billboard texture drawing helpers.
	pub mod billboard {
		/// Draws a billboard texture facing `cam`.
		pub fn draw(
			cam bind.raylib.camera.Camera3D,
			tex bind.raylib.textures.Texture,
			position bind.raylib.Vector3,
			scale f32,
			tint bind.raylib.Color
		) {
			DrawBillboard(cam, tex, position, scale, tint);
		}

		/// Draws sub-rectangle `rec` of `tex` as a billboard facing `cam`.
		pub fn draw_rec(
			cam bind.raylib.camera.Camera3D,
			tex bind.raylib.textures.Texture,
			rec bind.raylib.Rectangle,
			position bind.raylib.Vector3,
			size bind.raylib.Vector2,
			tint bind.raylib.Color
		) {
			DrawBillboardRec(cam, tex, rec, position, size, tint);
		}

		/// Draws a billboard with explicit `up` axis, `origin`, and `rotation`.
		pub fn draw_pro(
			cam bind.raylib.camera.Camera3D,
			tex bind.raylib.textures.Texture,
			rec bind.raylib.Rectangle,
			position bind.raylib.Vector3,
			up bind.raylib.Vector3,
			size bind.raylib.Vector2,
			origin bind.raylib.Vector2,
			rotation f32,
			tint bind.raylib.Color
		) {
			DrawBillboardPro(cam, tex, rec, position, up, size, origin, rotation, tint);
		}
	}
}

/// 3D model loading helpers.
pub mod model {
	/// Loads a 3D model (meshes and materials) from `file_name`.
	$!diag.discard("unload loaded Model")
	pub fn load(file_name [*]u8) Model {
		LoadModel(file_name)
	}

	/// Wraps a generated `Mesh` in a `Model` with the default material.
	$!diag.discard("unload created Model")
	pub fn from_mesh(m Mesh) Model {
		LoadModelFromMesh(m)
	}
}

/// Procedural 3D mesh generators.
pub mod mesh.gen {
	/// Generates a flat regular polygon mesh with `sides` sides.
	$!diag.discard("unload generated Mesh")
	pub fn poly(sides i32, radius f32) Mesh {
		GenMeshPoly(sides, radius)
	}

	/// Generates a subdivided XZ plane mesh.
	$!diag.discard("unload generated Mesh")
	pub fn plane(width f32, length f32, res_x i32, res_z i32) Mesh {
		GenMeshPlane(width, length, res_x, res_z)
	}

	/// Generates a cuboid mesh.
	$!diag.discard("unload generated Mesh")
	pub fn cube(width f32, height f32, length f32) Mesh {
		GenMeshCube(width, height, length)
	}

	/// Generates a UV sphere mesh.
	$!diag.discard("unload generated Mesh")
	pub fn sphere(radius f32, rings i32, slices i32) Mesh {
		GenMeshSphere(radius, rings, slices)
	}

	/// Generates a hemisphere mesh without a bottom cap.
	$!diag.discard("unload generated Mesh")
	pub fn hemisphere(radius f32, rings i32, slices i32) Mesh {
		GenMeshHemiSphere(radius, rings, slices)
	}

	/// Generates a cylinder mesh.
	$!diag.discard("unload generated Mesh")
	pub fn cylinder(radius f32, height f32, slices i32) Mesh {
		GenMeshCylinder(radius, height, slices)
	}

	/// Generates a cone or pyramid mesh.
	$!diag.discard("unload generated Mesh")
	pub fn cone(radius f32, height f32, slices i32) Mesh {
		GenMeshCone(radius, height, slices)
	}

	/// Generates a torus mesh.
	$!diag.discard("unload generated Mesh")
	pub fn torus(radius f32, size f32, rad_seg i32, sides i32) Mesh {
		GenMeshTorus(radius, size, rad_seg, sides)
	}

	/// Generates a trefoil knot mesh.
	$!diag.discard("unload generated Mesh")
	pub fn knot(radius f32, size f32, rad_seg i32, sides i32) Mesh {
		GenMeshKnot(radius, size, rad_seg, sides)
	}

	/// Generates a terrain heightmap mesh from a grayscale CPU `Image`.
	$!diag.discard("unload generated Mesh")
	pub fn heightmap(heightmap bind.raylib.textures.Image, size bind.raylib.Vector3) Mesh {
		GenMeshHeightmap(heightmap, size)
	}

	/// Generates a voxel/cubes-based map mesh from a CPU `Image`.
	$!diag.discard("unload generated Mesh")
	pub fn cubicmap(cubicmap bind.raylib.textures.Image, cube_size bind.raylib.Vector3) Mesh {
		GenMeshCubicmap(cubicmap, cube_size)
	}
}

/// Surface material loading helpers.
pub mod material {
	/// Loads all materials defined in `file_name` and writes count to `material_count`.
	$!diag.discard("unload loaded materials")
	pub fn load(file_name [*]u8, material_count *mut i32) ?[*]mut Material {
		LoadMaterials(file_name, material_count)
	}

	/// Loads raylib's default material.
	$!diag.discard("unload default Material")
	pub fn default() Material {
		LoadMaterialDefault()
	}
}

/// Skeletal model animation loading and unloading helpers.
pub mod animation {
	/// Loads all animations from `file_name` and writes count to `anim_count`.
	$!diag.discard("unload animations with models.animation.unload")
	pub fn load(file_name [*]u8, anim_count *mut i32) ?[*]mut ModelAnimation {
		LoadModelAnimations(file_name, anim_count)
	}

	/// Unloads an animation array previously returned by `load`.
	pub fn unload(animations ?[*]mut ModelAnimation, anim_count i32) {
		UnloadModelAnimations(animations, anim_count);
	}
}

/// 3D volume and raycast collision detection helpers.
pub mod collision {
	/// Reports whether two spheres intersect.
	pub fn spheres(
		center1 bind.raylib.Vector3,
		radius1 f32,
		center2 bind.raylib.Vector3,
		radius2 f32
	) bool {
		CheckCollisionSpheres(center1, radius1, center2, radius2)
	}

	/// Reports whether two axis-aligned bounding boxes intersect.
	pub fn boxes(box1 bind.raylib.BoundingBox, box2 bind.raylib.BoundingBox) bool {
		CheckCollisionBoxes(box1, box2)
	}

	/// Reports whether an axis-aligned bounding box intersects a sphere.
	pub fn box_sphere(
		box bind.raylib.BoundingBox,
		center bind.raylib.Vector3,
		radius f32
	) bool {
		CheckCollisionBoxSphere(box, center, radius)
	}

	/// 3D ray intersection tests.
	pub mod ray {
		/// Intersects `r` against a sphere centered at `center` with `radius`.
		pub fn sphere(
			r bind.raylib.Ray,
			center bind.raylib.Vector3,
			radius f32
		) bind.raylib.RayCollision {
			GetRayCollisionSphere(r, center, radius)
		}

		/// Intersects `r` against an axis-aligned bounding box.
		pub fn box(r bind.raylib.Ray, b bind.raylib.BoundingBox) bind.raylib.RayCollision {
			GetRayCollisionBox(r, b)
		}

		/// Intersects `r` against `m` transformed by `transform`.
		pub fn mesh(
			r bind.raylib.Ray,
			m Mesh,
			transform bind.raylib.Matrix
		) bind.raylib.RayCollision {
			GetRayCollisionMesh(r, m, transform)
		}

		/// Intersects `r` against the 3D triangle `(p1, p2, p3)`.
		pub fn triangle(
			r bind.raylib.Ray,
			p1 bind.raylib.Vector3,
			p2 bind.raylib.Vector3,
			p3 bind.raylib.Vector3
		) bind.raylib.RayCollision {
			GetRayCollisionTriangle(r, p1, p2, p3)
		}

		/// Intersects `r` against the 3D quad `(p1, p2, p3, p4)`.
		pub fn quad(
			r bind.raylib.Ray,
			p1 bind.raylib.Vector3,
			p2 bind.raylib.Vector3,
			p3 bind.raylib.Vector3,
			p4 bind.raylib.Vector3
		) bind.raylib.RayCollision {
			GetRayCollisionQuad(r, p1, p2, p3, p4)
		}
	}
}
