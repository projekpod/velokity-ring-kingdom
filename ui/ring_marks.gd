extends RefCounted

const GOLD := Color("#efc477")
const STEEL := Color("#d2c7e4")
const ICE := Color("#a6ecff")
const SHADE := Color("#21172c")


const LOCK_RADIUS := 34.0


static func line(canvas: CanvasItem, first: Vector2, second: Vector2, progress := 0.0) -> void:
	var distance := first.distance_to(second)
	if distance < 20.0:
		return
	var tangent := first.direction_to(second)
	var end_inset := minf(25.0, distance * 0.18)
	var span := distance - 2.0 * end_inset
	var count := maxi(2, ceili(span / 18.0))
	var pitch := span / count
	for index in count:
		var half := -1.0 if (index + 0.5) / count < 0.5 else 1.0
		var origin := first + tangent * (end_inset + (index + 0.5) * pitch)
		origin += (tangent * half * 26.0 + Vector2(0, 31)) * progress
		var angle := tangent.angle() + half * progress * TAU * 0.4
		var points := PackedVector2Array()
		for vertex in 17:
			var unit := Vector2.from_angle(TAU * vertex / 16.0)
			var ellipse := unit * Vector2(pitch * 0.69, 7.0 if index % 2 == 0 else 4.0)
			points.append(origin + ellipse.rotated(angle))
		canvas.draw_polyline(points, Color(SHADE, 1.0 - progress), 7.0, true)
		canvas.draw_polyline(points, Color(STEEL, 1.0 - progress), 3.0, true)


static func lock_badge(canvas: CanvasItem, kind: String, center: Vector2, progress := 0.0) -> void:
	var fade := 1.0 - progress
	var color := Color(GOLD.lightened(0.22), fade)
	canvas.draw_circle(center, LOCK_RADIUS, Color(SHADE, fade), true, -1, true)
	canvas.draw_circle(center, LOCK_RADIUS - 1.0, color, false, 2.5, true)
	if kind == "lock":
		var shackle := center + Vector2(0, -5) + Vector2(10, -12) * progress
		var swing := progress * 0.9
		canvas.draw_arc(shackle, 15, PI + swing, TAU + swing, 20, color, 6, true)
		canvas.draw_rect(Rect2(center + Vector2(-28, -5), Vector2(56, 28)), color)
		canvas.draw_circle(center + Vector2(0, 7), 5, Color(SHADE, fade), true, -1, true)
		canvas.draw_line(center + Vector2(0, 9), center + Vector2(0, 16), Color(SHADE, fade), 5, true)
	else:
		canvas.draw_circle(center + Vector2(-16, -8), 10, color, false, 6, true)
		canvas.draw_polyline(PackedVector2Array([center + Vector2(-6, -5), center + Vector2(24, 12),
				center + Vector2(28, 5)]), color, 6, true)
		canvas.draw_line(center + Vector2(14, 7), center + Vector2(19, -2), color, 6, true)


static func ice_shards(canvas: CanvasItem, center: Vector2, radius: float, progress: float) -> void:
	for index in 13:
		var angle := TAU * index / 13.0
		var direction := Vector2.from_angle(angle)
		var reach := radius + (19.0 + (index % 3) * 9.0) * progress
		var origin := center + direction * reach + Vector2(0, progress * progress * 18.0)
		var edge := direction.rotated(progress * (1.0 if index % 2 == 0 else -1.0))
		var width := (4.0 + index % 3) * (1.0 - progress * 0.65)
		canvas.draw_colored_polygon(PackedVector2Array([origin + edge * width * 1.8,
				origin + edge.orthogonal() * width, origin - edge * width,
				origin - edge.orthogonal() * width * 0.5]), Color(ICE.lightened(0.42), 1.0 - progress))

static func mark(canvas: CanvasItem, kind: String, center: Vector2, radius: float) -> void:
	if kind in ["key", "lock"]:
		lock_badge(canvas, kind, center)
		return
	var color := ICE if kind == "ice" else STEEL if kind == "chain" else GOLD
	canvas.draw_circle(center, radius, SHADE, true, -1, true)
	canvas.draw_circle(center, radius, color, false, 2, true)
	var size := radius * 0.55
	match kind:
		"ice":
			for index in 3:
				var arm := Vector2.from_angle(PI / 6 + PI / 3 * index) * size
				canvas.draw_line(center - arm, center + arm, color, 2.4, true)
		"chain":
			for side in [-1, 1]:
				canvas.draw_circle(center + Vector2(side * size * 0.55, 0), size * 0.64, color, false, 2.4, true)
		"gear":
			canvas.draw_arc(center, size * 0.65, 0, TAU, 24, color, 3.0, true)
			for index in 8:
				var arm := Vector2.from_angle(TAU * index / 8.0) * size
				canvas.draw_line(center + arm * 0.6, center + arm, color, 3, true)
		"double_gap":
			canvas.draw_arc(center, size * 0.8, 0.35, 2.60, 24, color, 4, true)
			canvas.draw_arc(center, size * 0.8, 3.50, 5.75, 24, color, 4, true)
