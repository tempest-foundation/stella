mod bind.raylib.shapes;
import "./raylib.sl";
import "./textures.sl";

$[fn.abi(c), link.name]
extern fn SetShapesTexture(texture bind.raylib.textures.Texture, rec bind.raylib.Rectangle);

$[fn.abi(c), link.name]
extern fn GetShapesTexture() bind.raylib.textures.Texture;

$[fn.abi(c), link.name]
extern fn GetShapesTextureRectangle() bind.raylib.Rectangle;

$[fn.abi(c), link.name]
extern fn DrawPixel(pos_x i32, pos_y i32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawPixelV(position bind.raylib.Vector2, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawLine(
	start_pos_x i32,
	start_pos_y i32,
	end_pos_x i32,
	end_pos_y i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawLineV(
	start_pos bind.raylib.Vector2,
	end_pos bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawLineEx(
	start_pos bind.raylib.Vector2,
	end_pos bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawLineStrip(
	points [*]bind.raylib.Vector2,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawLineBezier(
	start_pos bind.raylib.Vector2,
	end_pos bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawLineDashed(
	start_pos bind.raylib.Vector2,
	end_pos bind.raylib.Vector2,
	dash_size i32,
	space_size i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangle(
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangleGradient(
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	c1 bind.raylib.Color,
	c2 bind.raylib.Color,
	c3 bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangleLines(
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangleLinesEx(
	v1 bind.raylib.Vector2,
	v2 bind.raylib.Vector2,
	v3 bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangleFan(
	points [*]bind.raylib.Vector2,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawTriangleStrip(
	points [*]bind.raylib.Vector2,
	point_count i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangle(pos_x i32, pos_y i32, width i32, height i32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawRectangleV(
	position bind.raylib.Vector2,
	size bind.raylib.Vector2,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleRec(rec bind.raylib.Rectangle, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawRectanglePro(
	rec bind.raylib.Rectangle,
	origin bind.raylib.Vector2,
	rotation f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleGradientV(
	pos_x i32,
	pos_y i32,
	width i32,
	height i32,
	top bind.raylib.Color,
	bottom bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleGradientH(
	pos_x i32,
	pos_y i32,
	width i32,
	height i32,
	left bind.raylib.Color,
	right bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleGradientEx(
	rec bind.raylib.Rectangle,
	col1 bind.raylib.Color,
	col2 bind.raylib.Color,
	col3 bind.raylib.Color,
	col4 bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleLines(
	pos_x i32,
	pos_y i32,
	width i32,
	height i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleLinesEx(rec bind.raylib.Rectangle, thick f32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawRectangleRounded(
	rec bind.raylib.Rectangle,
	roundness f32,
	segments i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleRoundedLines(
	rec bind.raylib.Rectangle,
	roundness f32,
	segments i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRectangleRoundedLinesEx(
	rec bind.raylib.Rectangle,
	roundness f32,
	segments i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawPoly(
	center bind.raylib.Vector2,
	sides i32,
	radius f32,
	rotation f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawPolyLines(
	center bind.raylib.Vector2,
	sides i32,
	radius f32,
	rotation f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawPolyLinesEx(
	center bind.raylib.Vector2,
	sides i32,
	radius f32,
	rotation f32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCircle(center_x i32, center_y i32, radius f32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawCircleV(center bind.raylib.Vector2, radius f32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawCircleGradient(
	center bind.raylib.Vector2,
	radius f32,
	inner bind.raylib.Color,
	outer bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCircleSector(
	center bind.raylib.Vector2,
	radius f32,
	start_angle f32,
	end_angle f32,
	segments i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCircleSectorLines(
	center bind.raylib.Vector2,
	radius f32,
	start_angle f32,
	end_angle f32,
	segments i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCircleSectorLinesEx(
	center bind.raylib.Vector2,
	radius f32,
	start_angle f32,
	end_angle f32,
	segments i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawCircleLines(center_x i32, center_y i32, radius f32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawCircleLinesV(center bind.raylib.Vector2, radius f32, color bind.raylib.Color);

$[fn.abi(c), link.name]
extern fn DrawCircleLinesEx(
	center bind.raylib.Vector2,
	radius f32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawEllipse(
	center_x i32,
	center_y i32,
	radius_h f32,
	radius_v f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawEllipseV(
	center bind.raylib.Vector2,
	radius_h f32,
	radius_v f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawEllipseLines(
	center_x i32,
	center_y i32,
	radius_h f32,
	radius_v f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawEllipseLinesV(
	center bind.raylib.Vector2,
	radius_h f32,
	radius_v f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawEllipseLinesEx(
	center bind.raylib.Vector2,
	radius_h f32,
	radius_v f32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRing(
	center bind.raylib.Vector2,
	inner_radius f32,
	outer_radius f32,
	start_angle f32,
	end_angle f32,
	segments i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRingLines(
	center bind.raylib.Vector2,
	inner_radius f32,
	outer_radius f32,
	start_angle f32,
	end_angle f32,
	segments i32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawRingLinesEx(
	center bind.raylib.Vector2,
	inner_radius f32,
	outer_radius f32,
	start_angle f32,
	end_angle f32,
	segments i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineLinear(
	points [*]bind.raylib.Vector2,
	point_count i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineBasis(
	points [*]bind.raylib.Vector2,
	point_count i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineCatmullRom(
	points [*]bind.raylib.Vector2,
	point_count i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineBezierQuadratic(
	points [*]bind.raylib.Vector2,
	point_count i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineBezierCubic(
	points [*]bind.raylib.Vector2,
	point_count i32,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineSegmentLinear(
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineSegmentBasis(
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2,
	p4 bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineSegmentCatmullRom(
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2,
	p4 bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineSegmentBezierQuadratic(
	p1 bind.raylib.Vector2,
	c2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn DrawSplineSegmentBezierCubic(
	p1 bind.raylib.Vector2,
	c2 bind.raylib.Vector2,
	c3 bind.raylib.Vector2,
	p4 bind.raylib.Vector2,
	thick f32,
	color bind.raylib.Color
);

$[fn.abi(c), link.name]
extern fn GetSplinePointLinear(
	start_pos bind.raylib.Vector2,
	end_pos bind.raylib.Vector2,
	t f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetSplinePointBasis(
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2,
	p4 bind.raylib.Vector2,
	t f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetSplinePointCatmullRom(
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2,
	p4 bind.raylib.Vector2,
	t f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetSplinePointBezierQuadratic(
	p1 bind.raylib.Vector2,
	c2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2,
	t f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn GetSplinePointBezierCubic(
	p1 bind.raylib.Vector2,
	c2 bind.raylib.Vector2,
	c3 bind.raylib.Vector2,
	p4 bind.raylib.Vector2,
	t f32
) bind.raylib.Vector2;

$[fn.abi(c), link.name]
extern fn CheckCollisionRecs(rec1 bind.raylib.Rectangle, rec2 bind.raylib.Rectangle) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionCircles(
	center1 bind.raylib.Vector2,
	radius1 f32,
	center2 bind.raylib.Vector2,
	radius2 f32
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionCircleRec(
	center bind.raylib.Vector2,
	radius f32,
	rec bind.raylib.Rectangle
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionCircleLine(
	center bind.raylib.Vector2,
	radius f32,
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionPointRec(point bind.raylib.Vector2, rec bind.raylib.Rectangle) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionPointCircle(
	point bind.raylib.Vector2,
	center bind.raylib.Vector2,
	radius f32
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionPointTriangle(
	point bind.raylib.Vector2,
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	p3 bind.raylib.Vector2
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionPointLine(
	point bind.raylib.Vector2,
	p1 bind.raylib.Vector2,
	p2 bind.raylib.Vector2,
	threshold i32
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionPointPoly(
	point bind.raylib.Vector2,
	points [*]bind.raylib.Vector2,
	point_count i32
) bool;

$[fn.abi(c), link.name]
extern fn CheckCollisionLines(
	start_pos1 bind.raylib.Vector2,
	end_pos1 bind.raylib.Vector2,
	start_pos2 bind.raylib.Vector2,
	end_pos2 bind.raylib.Vector2,
	collision_point ?*mut bind.raylib.Vector2
) bool;

$[fn.abi(c), link.name]
extern fn GetCollisionRec(
	rec1 bind.raylib.Rectangle,
	rec2 bind.raylib.Rectangle
) bind.raylib.Rectangle;

/// Shapes batching texture configuration helpers.
pub mod texture {
	/// Sets the texture and source rectangle used when drawing basic shapes.
	pub fn set(tex bind.raylib.textures.Texture, rec bind.raylib.Rectangle) {
		SetShapesTexture(tex, rec);
	}

	/// Returns the texture currently used for basic shapes drawing.
	pub fn get() bind.raylib.textures.Texture {
		GetShapesTexture()
	}

	/// Returns the source rectangle currently used for basic shapes drawing.
	pub fn rect() bind.raylib.Rectangle {
		GetShapesTextureRectangle()
	}
}

/// 2D pixel drawing helpers.
pub mod pixel {
	/// Draws a pixel at `(pos_x, pos_y)`.
	pub fn draw(pos_x i32, pos_y i32, color bind.raylib.Color) {
		DrawPixel(pos_x, pos_y, color);
	}

	/// Draws a pixel at vector `position`.
	pub fn v(position bind.raylib.Vector2, color bind.raylib.Color) {
		DrawPixelV(position, color);
	}
}

/// 2D line drawing helpers.
pub mod line {
	/// Draws a line between `(start_pos_x, start_pos_y)` and `(end_pos_x, end_pos_y)`.
	pub fn draw(
		start_pos_x i32,
		start_pos_y i32,
		end_pos_x i32,
		end_pos_y i32,
		color bind.raylib.Color
	) {
		DrawLine(start_pos_x, start_pos_y, end_pos_x, end_pos_y, color);
	}

	/// Draws a line between `start_pos` and `end_pos`.
	pub fn v(
		start_pos bind.raylib.Vector2,
		end_pos bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		DrawLineV(start_pos, end_pos, color);
	}

	/// Draws a thick line using triangles/quads.
	pub fn ex(
		start_pos bind.raylib.Vector2,
		end_pos bind.raylib.Vector2,
		thick f32,
		color bind.raylib.Color
	) {
		DrawLineEx(start_pos, end_pos, thick, color);
	}

	/// Draws a connected sequence of line segments.
	pub fn strip(
		points [*]bind.raylib.Vector2,
		point_count i32,
		color bind.raylib.Color
	) {
		DrawLineStrip(points, point_count, color);
	}

	/// Draws a cubic Bezier curve with ease-in-out control points.
	pub fn bezier(
		start_pos bind.raylib.Vector2,
		end_pos bind.raylib.Vector2,
		thick f32,
		color bind.raylib.Color
	) {
		DrawLineBezier(start_pos, end_pos, thick, color);
	}

	/// Draws a dashed line between `start_pos` and `end_pos`.
	pub fn dashed(
		start_pos bind.raylib.Vector2,
		end_pos bind.raylib.Vector2,
		dash_size i32,
		space_size i32,
		color bind.raylib.Color
	) {
		DrawLineDashed(start_pos, end_pos, dash_size, space_size, color);
	}
}

/// 2D triangle drawing helpers.
pub mod triangle {
	/// Draws a filled triangle (counter-clockwise vertex order).
	pub fn solid(
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		DrawTriangle(v1, v2, v3, color);
	}

	/// Draws a filled triangle with interpolated per-vertex colors.
	pub fn gradient(
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		c1 bind.raylib.Color,
		c2 bind.raylib.Color,
		c3 bind.raylib.Color
	) {
		DrawTriangleGradient(v1, v2, v3, c1, c2, c3);
	}

	/// Draws a triangle outline (counter-clockwise vertex order).
	pub fn lines(
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		DrawTriangleLines(v1, v2, v3, color);
	}

	/// Draws a triangle outline with line thickness `thick`.
	pub fn lines_ex(
		v1 bind.raylib.Vector2,
		v2 bind.raylib.Vector2,
		v3 bind.raylib.Vector2,
		thick f32,
		color bind.raylib.Color
	) {
		DrawTriangleLinesEx(v1, v2, v3, thick, color);
	}

	/// Draws a triangle fan defined by `points` (first vertex is center).
	pub fn fan(
		points [*]bind.raylib.Vector2,
		point_count i32,
		color bind.raylib.Color
	) {
		DrawTriangleFan(points, point_count, color);
	}

	/// Draws a triangle strip defined by `points`.
	pub fn strip(
		points [*]bind.raylib.Vector2,
		point_count i32,
		color bind.raylib.Color
	) {
		DrawTriangleStrip(points, point_count, color);
	}
}

/// 2D rectangle drawing helpers.
pub mod rectangle {
	/// Draws a filled rectangle at `(pos_x, pos_y)`.
	pub fn solid(pos_x i32, pos_y i32, width i32, height i32, color bind.raylib.Color) {
		DrawRectangle(pos_x, pos_y, width, height, color);
	}

	/// Draws a filled rectangle using vector position and size.
	pub fn v(
		position bind.raylib.Vector2,
		size bind.raylib.Vector2,
		color bind.raylib.Color
	) {
		DrawRectangleV(position, size, color);
	}

	/// Draws a filled rectangle defined by `rec`.
	pub fn rec(rec bind.raylib.Rectangle, color bind.raylib.Color) {
		DrawRectangleRec(rec, color);
	}

	/// Draws a filled rectangle with origin and rotation.
	pub fn pro(
		rec bind.raylib.Rectangle,
		origin bind.raylib.Vector2,
		rotation f32,
		color bind.raylib.Color
	) {
		DrawRectanglePro(rec, origin, rotation, color);
	}

	/// Draws a rectangle outline.
	pub fn lines(pos_x i32, pos_y i32, width i32, height i32, color bind.raylib.Color) {
		DrawRectangleLines(pos_x, pos_y, width, height, color);
	}

	/// Draws a rectangle outline with border thickness `thick`.
	pub fn lines_ex(rec bind.raylib.Rectangle, thick f32, color bind.raylib.Color) {
		DrawRectangleLinesEx(rec, thick, color);
	}

	/// Draws a filled rectangle with rounded corners.
	pub fn rounded(
		rec bind.raylib.Rectangle,
		roundness f32,
		segments i32,
		color bind.raylib.Color
	) {
		DrawRectangleRounded(rec, roundness, segments, color);
	}

	/// Draws a rounded rectangle outline.
	pub fn rounded_lines(
		rec bind.raylib.Rectangle,
		roundness f32,
		segments i32,
		color bind.raylib.Color
	) {
		DrawRectangleRoundedLines(rec, roundness, segments, color);
	}

	/// Draws a rounded rectangle outline with border thickness `thick`.
	pub fn rounded_lines_ex(
		rec bind.raylib.Rectangle,
		roundness f32,
		segments i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawRectangleRoundedLinesEx(rec, roundness, segments, thick, color);
	}

	/// Gradient-filled rectangle drawing helpers.
	pub mod gradient {
		/// Draws a vertically gradient-filled rectangle.
		pub fn v(
			pos_x i32,
			pos_y i32,
			width i32,
			height i32,
			top bind.raylib.Color,
			bottom bind.raylib.Color
		) {
			DrawRectangleGradientV(pos_x, pos_y, width, height, top, bottom);
		}

		/// Draws a horizontally gradient-filled rectangle.
		pub fn h(
			pos_x i32,
			pos_y i32,
			width i32,
			height i32,
			left bind.raylib.Color,
			right bind.raylib.Color
		) {
			DrawRectangleGradientH(pos_x, pos_y, width, height, left, right);
		}

		/// Draws a gradient-filled rectangle with four counter-clockwise corner colors.
		pub fn ex(
			rec bind.raylib.Rectangle,
			col1 bind.raylib.Color,
			col2 bind.raylib.Color,
			col3 bind.raylib.Color,
			col4 bind.raylib.Color
		) {
			DrawRectangleGradientEx(rec, col1, col2, col3, col4);
		}
	}
}

/// Regular 2D polygon drawing helpers.
pub mod poly {
	/// Draws a filled regular polygon with `sides` sides.
	pub fn solid(
		center bind.raylib.Vector2,
		sides i32,
		radius f32,
		rotation f32,
		color bind.raylib.Color
	) {
		DrawPoly(center, sides, radius, rotation, color);
	}

	/// Draws the outline of a regular polygon with `sides` sides.
	pub fn lines(
		center bind.raylib.Vector2,
		sides i32,
		radius f32,
		rotation f32,
		color bind.raylib.Color
	) {
		DrawPolyLines(center, sides, radius, rotation, color);
	}

	/// Draws the outline of a regular polygon with line thickness `thick`.
	pub fn lines_ex(
		center bind.raylib.Vector2,
		sides i32,
		radius f32,
		rotation f32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawPolyLinesEx(center, sides, radius, rotation, thick, color);
	}
}

/// 2D circle drawing helpers.
pub mod circle {
	/// Draws a filled circle at `(center_x, center_y)`.
	pub fn solid(center_x i32, center_y i32, radius f32, color bind.raylib.Color) {
		DrawCircle(center_x, center_y, radius, color);
	}

	/// Draws a filled circle centered at `center`.
	pub fn v(center bind.raylib.Vector2, radius f32, color bind.raylib.Color) {
		DrawCircleV(center, radius, color);
	}

	/// Draws a radial-gradient filled circle.
	pub fn gradient(
		center bind.raylib.Vector2,
		radius f32,
		inner bind.raylib.Color,
		outer bind.raylib.Color
	) {
		DrawCircleGradient(center, radius, inner, outer);
	}

	/// Draws a filled circular sector between `start_angle` and `end_angle` degrees.
	pub fn sector(
		center bind.raylib.Vector2,
		radius f32,
		start_angle f32,
		end_angle f32,
		segments i32,
		color bind.raylib.Color
	) {
		DrawCircleSector(center, radius, start_angle, end_angle, segments, color);
	}

	/// Draws the outline of a circular sector.
	pub fn sector_lines(
		center bind.raylib.Vector2,
		radius f32,
		start_angle f32,
		end_angle f32,
		segments i32,
		color bind.raylib.Color
	) {
		DrawCircleSectorLines(center, radius, start_angle, end_angle, segments, color);
	}

	/// Draws the outline of a circular sector with line thickness `thick`.
	pub fn sector_lines_ex(
		center bind.raylib.Vector2,
		radius f32,
		start_angle f32,
		end_angle f32,
		segments i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawCircleSectorLinesEx(center, radius, start_angle, end_angle, segments, thick, color);
	}

	/// Draws a circle outline at `(center_x, center_y)`.
	pub fn lines(center_x i32, center_y i32, radius f32, color bind.raylib.Color) {
		DrawCircleLines(center_x, center_y, radius, color);
	}

	/// Draws a circle outline centered at `center`.
	pub fn lines_v(center bind.raylib.Vector2, radius f32, color bind.raylib.Color) {
		DrawCircleLinesV(center, radius, color);
	}

	/// Draws a circle outline with line thickness `thick`.
	pub fn lines_ex(
		center bind.raylib.Vector2,
		radius f32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawCircleLinesEx(center, radius, thick, color);
	}
}

/// 2D ellipse drawing helpers.
pub mod ellipse {
	/// Draws a filled ellipse at `(center_x, center_y)`.
	pub fn solid(
		center_x i32,
		center_y i32,
		radius_h f32,
		radius_v f32,
		color bind.raylib.Color
	) {
		DrawEllipse(center_x, center_y, radius_h, radius_v, color);
	}

	/// Draws a filled ellipse centered at `center`.
	pub fn v(
		center bind.raylib.Vector2,
		radius_h f32,
		radius_v f32,
		color bind.raylib.Color
	) {
		DrawEllipseV(center, radius_h, radius_v, color);
	}

	/// Draws an ellipse outline at `(center_x, center_y)`.
	pub fn lines(
		center_x i32,
		center_y i32,
		radius_h f32,
		radius_v f32,
		color bind.raylib.Color
	) {
		DrawEllipseLines(center_x, center_y, radius_h, radius_v, color);
	}

	/// Draws an ellipse outline centered at `center`.
	pub fn lines_v(
		center bind.raylib.Vector2,
		radius_h f32,
		radius_v f32,
		color bind.raylib.Color
	) {
		DrawEllipseLinesV(center, radius_h, radius_v, color);
	}

	/// Draws an ellipse outline with line thickness `thick`.
	pub fn lines_ex(
		center bind.raylib.Vector2,
		radius_h f32,
		radius_v f32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawEllipseLinesEx(center, radius_h, radius_v, thick, color);
	}
}

/// 2D ring drawing helpers.
pub mod ring {
	/// Draws a filled ring arc.
	pub fn solid(
		center bind.raylib.Vector2,
		inner_radius f32,
		outer_radius f32,
		start_angle f32,
		end_angle f32,
		segments i32,
		color bind.raylib.Color
	) {
		DrawRing(center, inner_radius, outer_radius, start_angle, end_angle, segments, color);
	}

	/// Draws the outline of a ring arc.
	pub fn lines(
		center bind.raylib.Vector2,
		inner_radius f32,
		outer_radius f32,
		start_angle f32,
		end_angle f32,
		segments i32,
		color bind.raylib.Color
	) {
		DrawRingLines(center, inner_radius, outer_radius, start_angle, end_angle, segments, color);
	}

	/// Draws the outline of a ring arc with line thickness `thick`.
	pub fn lines_ex(
		center bind.raylib.Vector2,
		inner_radius f32,
		outer_radius f32,
		start_angle f32,
		end_angle f32,
		segments i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawRingLinesEx(
			center,
			inner_radius,
			outer_radius,
			start_angle,
			end_angle,
			segments,
			thick,
			color
		);
	}
}

/// 2D spline drawing and curve evaluation helpers.
pub mod spline {
	/// Draws a linear spline through `points` (minimum 2 points).
	pub fn linear(
		points [*]bind.raylib.Vector2,
		point_count i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawSplineLinear(points, point_count, thick, color);
	}

	/// Draws a B-spline through `points` (minimum 4 points).
	pub fn basis(
		points [*]bind.raylib.Vector2,
		point_count i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawSplineBasis(points, point_count, thick, color);
	}

	/// Draws a Catmull-Rom spline through `points` (minimum 4 points).
	pub fn catmull_rom(
		points [*]bind.raylib.Vector2,
		point_count i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawSplineCatmullRom(points, point_count, thick, color);
	}

	/// Draws a quadratic Bezier spline through `points` (minimum 3 points).
	pub fn bezier_quadratic(
		points [*]bind.raylib.Vector2,
		point_count i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawSplineBezierQuadratic(points, point_count, thick, color);
	}

	/// Draws a cubic Bezier spline through `points` (minimum 4 points).
	pub fn bezier_cubic(
		points [*]bind.raylib.Vector2,
		point_count i32,
		thick f32,
		color bind.raylib.Color
	) {
		DrawSplineBezierCubic(points, point_count, thick, color);
	}

	/// Single spline segment drawing helpers.
	pub mod segment {
		/// Draws a linear spline segment between `p1` and `p2`.
		pub fn linear(
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			thick f32,
			color bind.raylib.Color
		) {
			DrawSplineSegmentLinear(p1, p2, thick, color);
		}

		/// Draws a 4-point B-spline segment.
		pub fn basis(
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2,
			p4 bind.raylib.Vector2,
			thick f32,
			color bind.raylib.Color
		) {
			DrawSplineSegmentBasis(p1, p2, p3, p4, thick, color);
		}

		/// Draws a 4-point Catmull-Rom spline segment.
		pub fn catmull_rom(
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2,
			p4 bind.raylib.Vector2,
			thick f32,
			color bind.raylib.Color
		) {
			DrawSplineSegmentCatmullRom(p1, p2, p3, p4, thick, color);
		}

		/// Draws a quadratic Bezier segment with control point `c2`.
		pub fn bezier_quadratic(
			p1 bind.raylib.Vector2,
			c2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2,
			thick f32,
			color bind.raylib.Color
		) {
			DrawSplineSegmentBezierQuadratic(p1, c2, p3, thick, color);
		}

		/// Draws a cubic Bezier segment with control points `c2` and `c3`.
		pub fn bezier_cubic(
			p1 bind.raylib.Vector2,
			c2 bind.raylib.Vector2,
			c3 bind.raylib.Vector2,
			p4 bind.raylib.Vector2,
			thick f32,
			color bind.raylib.Color
		) {
			DrawSplineSegmentBezierCubic(p1, c2, c3, p4, thick, color);
		}
	}

	/// Spline curve evaluation helpers for parameter `t` in `0.0..=1.0`.
	pub mod point {
		/// Evaluates a linear spline segment at `t`.
		pub fn linear(
			start_pos bind.raylib.Vector2,
			end_pos bind.raylib.Vector2,
			t f32
		) bind.raylib.Vector2 {
			GetSplinePointLinear(start_pos, end_pos, t)
		}

		/// Evaluates a 4-point B-spline segment at `t`.
		pub fn basis(
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2,
			p4 bind.raylib.Vector2,
			t f32
		) bind.raylib.Vector2 {
			GetSplinePointBasis(p1, p2, p3, p4, t)
		}

		/// Evaluates a 4-point Catmull-Rom spline segment at `t`.
		pub fn catmull_rom(
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2,
			p4 bind.raylib.Vector2,
			t f32
		) bind.raylib.Vector2 {
			GetSplinePointCatmullRom(p1, p2, p3, p4, t)
		}

		/// Evaluates a quadratic Bezier segment at `t`.
		pub fn bezier_quadratic(
			p1 bind.raylib.Vector2,
			c2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2,
			t f32
		) bind.raylib.Vector2 {
			GetSplinePointBezierQuadratic(p1, c2, p3, t)
		}

		/// Evaluates a cubic Bezier segment at `t`.
		pub fn bezier_cubic(
			p1 bind.raylib.Vector2,
			c2 bind.raylib.Vector2,
			c3 bind.raylib.Vector2,
			p4 bind.raylib.Vector2,
			t f32
		) bind.raylib.Vector2 {
			GetSplinePointBezierCubic(p1, c2, c3, p4, t)
		}
	}
}

/// 2D shape collision detection helpers.
pub mod collision {
	/// Reports whether two rectangles intersect.
	pub fn recs(rec1 bind.raylib.Rectangle, rec2 bind.raylib.Rectangle) bool {
		CheckCollisionRecs(rec1, rec2)
	}

	/// Reports whether two circles intersect.
	pub fn circles(
		center1 bind.raylib.Vector2,
		radius1 f32,
		center2 bind.raylib.Vector2,
		radius2 f32
	) bool {
		CheckCollisionCircles(center1, radius1, center2, radius2)
	}

	/// Reports whether a circle intersects a rectangle.
	pub fn circle_rec(
		center bind.raylib.Vector2,
		radius f32,
		rec bind.raylib.Rectangle
	) bool {
		CheckCollisionCircleRec(center, radius, rec)
	}

	/// Reports whether a circle intersects a line segment between `p1` and `p2`.
	pub fn circle_line(
		center bind.raylib.Vector2,
		radius f32,
		p1 bind.raylib.Vector2,
		p2 bind.raylib.Vector2
	) bool {
		CheckCollisionCircleLine(center, radius, p1, p2)
	}

	/// Reports whether two line segments intersect, optionally storing the hit point.
	pub fn lines(
		start_pos1 bind.raylib.Vector2,
		end_pos1 bind.raylib.Vector2,
		start_pos2 bind.raylib.Vector2,
		end_pos2 bind.raylib.Vector2,
		collision_point ?*mut bind.raylib.Vector2
	) bool {
		CheckCollisionLines(start_pos1, end_pos1, start_pos2, end_pos2, collision_point)
	}

	/// Returns the overlapping intersection rectangle of `rec1` and `rec2`.
	pub fn rec(rec1 bind.raylib.Rectangle, rec2 bind.raylib.Rectangle) bind.raylib.Rectangle {
		GetCollisionRec(rec1, rec2)
	}

	/// Point-against-shape 2D collision checks.
	pub mod point {
		/// Reports whether `pt` lies inside `rec`.
		pub fn rec(pt bind.raylib.Vector2, rec bind.raylib.Rectangle) bool {
			CheckCollisionPointRec(pt, rec)
		}

		/// Reports whether `pt` lies inside the circle `(center, radius)`.
		pub fn circle(
			pt bind.raylib.Vector2,
			center bind.raylib.Vector2,
			radius f32
		) bool {
			CheckCollisionPointCircle(pt, center, radius)
		}

		/// Reports whether `pt` lies inside triangle `(p1, p2, p3)`.
		pub fn triangle(
			pt bind.raylib.Vector2,
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			p3 bind.raylib.Vector2
		) bool {
			CheckCollisionPointTriangle(pt, p1, p2, p3)
		}

		/// Reports whether `pt` lies within `threshold` pixels of segment `(p1, p2)`.
		pub fn line(
			pt bind.raylib.Vector2,
			p1 bind.raylib.Vector2,
			p2 bind.raylib.Vector2,
			threshold i32
		) bool {
			CheckCollisionPointLine(pt, p1, p2, threshold)
		}

		/// Reports whether `pt` lies inside the polygon defined by `points`.
		pub fn poly(
			pt bind.raylib.Vector2,
			points [*]bind.raylib.Vector2,
			point_count i32
		) bool {
			CheckCollisionPointPoly(pt, points, point_count)
		}
	}
}
