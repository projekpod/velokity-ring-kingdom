extends RefCounted

const GOLD := Color("#efc477")
const STEEL := Color("#d2c7e4")
const ICE := Color("#a6ecff")
const SHADE := Color("#21172c")


static func line(canvas: CanvasItem, first: Vector2, second: Vector2) -> void:
	var direction := first.direction_to(second)
	var length := first.distance_to(second)
	if length < 25.0:
		return
	for distance in range(13, int(length) - 8, 17):
		var point := first + direction * distance
		canvas.draw_line(point - direction * 7, point + direction * 7, SHADE, 11, true)
		canvas.draw_line(point - direction * 5, point + direction * 5, STEEL, 4, true)
		canvas.draw_circle(point + direction * 8, 3.0, GOLD, true, -1, true)


static func mark(canvas: CanvasItem, kind: String, center: Vector2, radius: float) -> void:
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
		"key":
			canvas.draw_circle(center - Vector2(size * 0.48, size * 0.30), size * 0.46, color, false, 2.4, true)
			canvas.draw_polyline(PackedVector2Array([center, center + Vector2(size, size * 0.66),
					center + Vector2(size * 1.20, size * 0.24)]), color, 2.8, true)
		"lock":
			canvas.draw_arc(center - Vector2(0, size * 0.16), size * 0.53, PI, TAU, 14, color, 2.5, true)
			canvas.draw_rect(Rect2(center - Vector2(size * 0.78, size * 0.17), Vector2(size * 1.56, size)), color)
			canvas.draw_circle(center + Vector2(0, size * 0.30), size * 0.18, SHADE, true, -1, true)
		"gear":
			canvas.draw_arc(center, size * 0.65, 0, TAU, 24, color, 3.0, true)
			for index in 8:
				var arm := Vector2.from_angle(TAU * index / 8.0) * size
				canvas.draw_line(center + arm * 0.6, center + arm, color, 3, true)
		"double_gap":
			canvas.draw_arc(center, size * 0.8, 0.35, 2.60, 24, color, 4, true)
			canvas.draw_arc(center, size * 0.8, 3.50, 5.75, 24, color, 4, true)
