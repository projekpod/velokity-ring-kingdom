extends Control

const CASTLE_ROOT := "res://art/source/castle/"
const GOLD := Color("#e8b875")
const DARK := Color("#4a293c")
const CREAM := Color("#fff2c6")
const COLORS := [Color("#dc8191"), Color("#8bc6dc"), Color("#9ad4b1"), Color("#bc9de3")]
const CASTLE_ITEMS := {
	"throne_hall": ["throne", "banner", "banner", "crest", "brazier", "brazier"],
	"royal_garden": ["fountain", "tree", "tree", "arch", "flowers", "flowers"],
	"treasury": ["chest", "vase", "vase", "crest", "coins", "coins"],
}
const TREASURE_SHAPES := ["gem", "key", "vase", "coins", "crest", "crown",
	"flowers", "chest", "scepter", "goblet", "shield", "orb"]
const MATERIALS := [Color("#e8b875"), Color("#b8d0df"), Color("#e66a84"), Color("#6a9ceb"), Color("#f1d8e3")]

var _texture: Texture2D
var _shape := ""
var _accent := COLORS[0]
var _metal := GOLD


func castle_item(area_id: String, number: int) -> void:
	_set_art(CASTLE_ROOT + "%s/item_%d.png" % [area_id, number],
			CASTLE_ITEMS[area_id][number - 1], COLORS[(number - 1) % COLORS.size()])


func treasure(number: int) -> void:
	_texture = null
	_shape = TREASURE_SHAPES[(number - 1) % TREASURE_SHAPES.size()]
	_metal = MATERIALS[_material_index(number)]
	_accent = _metal.lightened(0.2)
	queue_redraw()


func undiscovered() -> void:
	_texture = null
	_shape = "undiscovered"
	queue_redraw()


static func treasure_name(number: int) -> String:
	var shape: String = TREASURE_SHAPES[(number - 1) % TREASURE_SHAPES.size()]
	var material := TranslationServer.translate("TREASURE_MATERIAL_%d" % _material_index(number))
	return TranslationServer.translate("TREASURE_" + shape.to_upper()) % material


static func _material_index(number: int) -> int:
	# Coprime shape and material counts give every pair a unique milestone.
	return (number - 1) % MATERIALS.size()


static func texture_at(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _set_art(path: String, shape: String, accent: Color) -> void:
	_texture = texture_at(path)
	_metal = GOLD
	_shape = shape
	_accent = accent
	queue_redraw()


func _draw() -> void:
	if _texture:
		var scaled := _texture.get_size()
		scaled *= minf(size.x / scaled.x, size.y / scaled.y)
		draw_texture_rect(_texture, Rect2((size - scaled) * 0.5, scaled), false)
		return
	var ratio := minf(size.x, size.y) / 160.0
	draw_set_transform(size * 0.5, 0, Vector2.ONE * ratio)
	match _shape:
		"undiscovered":
			draw_polyline(PackedVector2Array([Vector2(0, -35), Vector2(35, 0), Vector2(0, 35),
					Vector2(-35, 0), Vector2(0, -35)]), Color("#9f83a2"), 4, true)
		"throne":
			box(Rect2(-48, -72, 96, 116), _metal, 27)
			box(Rect2(-40, -63, 80, 106), Color("#8e3956"), 22)
			box(Rect2(-29, -50, 58, 75), Color("#a74761"), 18)
			diamond(Vector2(0, -20), 15, _metal)
			for x: float in [-49.0, 49.0]:
				box(Rect2(x - 8, 0, 16, 69), DARK, 5)
				draw_circle(Vector2(x, 5), 13, _metal, true, -1, true)
			box(Rect2(-58, 21, 116, 27), _metal, 9)
			box(Rect2(-48, 12, 96, 21), _accent.darkened(0.28), 8)
		"banner":
			draw_line(Vector2(-47, -54), Vector2(47, -54), _metal, 7, true)
			polygon([Vector2(-36, -51), Vector2(36, -51), Vector2(36, 41),
				Vector2(0, 65), Vector2(-36, 41)], _metal)
			polygon([Vector2(-31, -48), Vector2(31, -48), Vector2(31, 38),
				Vector2(0, 56), Vector2(-31, 38)], _accent.darkened(0.38))
			diamond(Vector2(0, -8), 19, _metal)
			diamond(Vector2(0, -8), 9, CREAM)
		"crest":
			draw_circle(Vector2.ZERO, 53, DARK, true, -1, true)
			draw_arc(Vector2.ZERO, 50, 0, TAU, 48, _metal, 5, true)
			crown(Vector2(0, -8))
			diamond(Vector2(0, 29), 6, _accent)
		"brazier":
			box(Rect2(-6, -4, 12, 58), _metal, 4)
			box(Rect2(-30, 51, 60, 12), _metal, 5)
			polygon([Vector2(-37, -6), Vector2(37, -6), Vector2(21, 13), Vector2(-21, 13)], _metal)
			polygon([Vector2(-25, -8), Vector2(-17, -35), Vector2(-8, -30),
				Vector2(4, -64), Vector2(23, -35), Vector2(26, -8)], Color("#df8062"))
			polygon([Vector2(-13, -8), Vector2(5, -39), Vector2(15, -8)], CREAM)
		"fountain":
			for side: int in [-1, 1]:
				draw_arc(Vector2(side * 23, -24), 23, PI, TAU, 24, _accent.lightened(0.3), 2, true)
			box(Rect2(-8, -40, 16, 75), _metal, 8)
			box(Rect2(-33, -34, 66, 12), CREAM, 6)
			box(Rect2(-50, 15, 100, 31), _metal, 12)
			box(Rect2(-47, 10, 94, 18), Color("#81bfd1"), 8)
			box(Rect2(-59, 44, 118, 13), _metal, 4)
		"tree":
			box(Rect2(-7, -11, 14, 58), Color("#9a6c55"), 4)
			polygon([Vector2(-28, 35), Vector2(28, 35), Vector2(20, 65), Vector2(-20, 65)], _metal)
			for center: Vector2 in [Vector2(-22, -20), Vector2(22, -20), Vector2(0, -46), Vector2(0, -11)]:
				draw_circle(center, 25, Color("#4b8771"), true, -1, true)
				draw_circle(center + Vector2(-5, -5), 14, Color("#74a481"), true, -1, true)
				diamond(center, 5, _accent)
		"arch":
			for side: int in [-1, 1]:
				box(Rect2(side * 48 - 6, -13, 12, 70), _metal, 4)
			draw_arc(Vector2(0, -13), 48, PI, TAU, 32, _metal, 12, true)
			for index in 7:
				var point := Vector2(0, -13) + Vector2.from_angle(PI + index * PI / 6) * 47
				draw_circle(point, 9, Color("#76a284"), true, -1, true)
				diamond(point, 3, CREAM)
		"flowers":
			for index in 5:
				var tip := Vector2((index - 2) * 20, -14 - (index % 3) * 13)
				draw_line(Vector2.ZERO, tip, Color("#77a792"), 4, true)
				draw_circle(tip, 12, _accent.lightened(index * 0.08), true, -1, true)
				diamond(tip, 5, CREAM)
			box(Rect2(-50, 0, 100, 20), _metal, 6)
			box(Rect2(-43, 18, 86, 24), DARK, 5)
		"chest":
			box(Rect2(-59, -46, 118, 94), _metal, 16)
			box(Rect2(-53, -40, 106, 82), _accent.darkened(0.53), 12)
			box(Rect2(-59, -6, 118, 10), _metal, 3)
			box(Rect2(-13, -17, 26, 31), CREAM, 5)
			diamond(Vector2(0, -3), 7, DARK)
		"vase":
			polygon([Vector2(-25, -59), Vector2(25, -59), Vector2(18, -29),
				Vector2(39, -2), Vector2(30, 30), Vector2(18, 52), Vector2(-18, 52),
				Vector2(-30, 30), Vector2(-39, -2), Vector2(-18, -29)], _accent)
			box(Rect2(-25, -59, 50, 9), _metal, 4)
			box(Rect2(-24, 45, 48, 10), _metal, 4)
			diamond(Vector2.ZERO, 19, _metal)
			diamond(Vector2.ZERO, 9, DARK)
		"coins":
			for center: Vector2 in [Vector2(-32, 23), Vector2(31, 22), Vector2(1, -8)]:
				draw_circle(center, 26, _metal.darkened(0.28), true, -1, true)
				draw_circle(center + Vector2(0, -5), 25, _metal, true, -1, true)
				draw_arc(center + Vector2(0, -5), 18, 0, TAU, 24, CREAM, 2, true)
				diamond(center + Vector2(0, -5), 8, CREAM)
		"gem":
			var edge := Vector2(0, 53)
			polygon([Vector2(-49, -17), Vector2(-27, -42), Vector2(27, -42),
				Vector2(49, -17), edge], _accent)
			polygon([Vector2(-49, -17), Vector2(-20, -17), edge], _accent.darkened(0.35))
			polygon([Vector2(49, -17), Vector2(20, -17), edge], _accent.darkened(0.18))
			polygon([Vector2(-27, -42), Vector2(27, -42), Vector2(20, -17), Vector2(-20, -17)], _accent.lightened(0.42))
		"key":
			draw_circle(Vector2(0, -29), 27, _metal, false, 10, true)
			draw_line(Vector2(0, -6), Vector2(0, 52), _metal, 11, true)
			draw_line(Vector2(0, 43), Vector2(20, 43), _metal, 10, true)
			draw_line(Vector2(0, 24), Vector2(14, 24), _metal, 8, true)
			diamond(Vector2(0, -29), 13, _accent)
		"crown":
			crown(Vector2.ZERO)
		"scepter":
			draw_line(Vector2(-32, 54), Vector2(29, -37), _metal.darkened(0.30), 18, true)
			draw_line(Vector2(-32, 49), Vector2(26, -34), _metal, 11, true)
			diamond(Vector2(27, -34), 27, _metal)
			diamond(Vector2(27, -34), 16, _accent.lightened(0.34))
			diamond(Vector2(-33, 53), 10, _accent)
		"goblet":
			box(Rect2(-8, 0, 16, 47), _metal, 5)
			box(Rect2(-32, 43, 64, 13), _metal, 6)
			polygon([Vector2(-43, -43), Vector2(43, -43), Vector2(35, -12),
				Vector2(17, 12), Vector2(-17, 12), Vector2(-35, -12)], _metal)
			box(Rect2(-45, -47, 90, 9), _accent.lightened(0.4), 4)
			diamond(Vector2(0, -17), 13, DARK)
		"shield":
			polygon([Vector2(-43, -45), Vector2(43, -45), Vector2(40, 7),
				Vector2(25, 34), Vector2(0, 55), Vector2(-25, 34), Vector2(-40, 7)], _metal)
			polygon([Vector2(-33, -34), Vector2(33, -34), Vector2(30, 6),
				Vector2(0, 41), Vector2(-30, 6)], _metal.darkened(0.38))
			diamond(Vector2(0, -5), 23, _accent)
		"orb":
			draw_circle(Vector2(0, 7), 43, _metal.darkened(0.27), true, -1, true)
			draw_circle(Vector2(-3, 4), 38, _metal, true, -1, true)
			draw_arc(Vector2(-4, 3), 27, PI, 1.58 * PI, 16, _accent.lightened(0.4), 5, true)
			draw_line(Vector2(-37, 8), Vector2(38, 8), _accent, 6, true)
			draw_line(Vector2(0, -35), Vector2(0, -59), _metal, 8, true)
			draw_line(Vector2(-10, -49), Vector2(10, -49), _metal, 8, true)


func crown(center: Vector2) -> void:
	polygon([center + Vector2(-38, 22), center + Vector2(-50, -25),
		center + Vector2(-22, -9), center + Vector2(0, -38), center + Vector2(22, -9),
		center + Vector2(50, -25), center + Vector2(38, 22)], _metal)
	diamond(center, 12, _accent)
	box(Rect2(center + Vector2(-37, 15), Vector2(74, 8)), CREAM, 4)


func diamond(center: Vector2, radius: float, color: Color) -> void:
	polygon([center + Vector2.UP * radius, center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius, center + Vector2.LEFT * radius], color)


func polygon(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func box(rect: Rect2, color: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)
