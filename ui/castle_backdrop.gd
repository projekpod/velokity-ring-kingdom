extends Control

const MetaArt := preload("res://ui/meta_art.gd")
const PAGE := Vector2(720, 1280)
const PALETTES := {
	"throne_hall": [Color("#24172e"), Color("#57334b"), Color("#8c5c66"), Color("#3b253f")],
	"royal_garden": [Color("#172b35"), Color("#355e5b"), Color("#86a98c"), Color("#233f42")],
	"treasury": [Color("#171d35"), Color("#3f4369"), Color("#72718f"), Color("#282b48")],
}

var _area_id := ""
var _palette: Array
var _texture: Texture2D


func show_area(area_id: String) -> void:
	_area_id = area_id
	_palette = PALETTES[area_id]
	_texture = MetaArt.texture_at(MetaArt.CASTLE_ROOT + area_id + "/background.png")
	queue_redraw()


func _draw() -> void:
	if _palette.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), _palette[0])
	var origin := (size - PAGE) * 0.5
	draw_set_transform(origin)
	if _texture:
		var bounds := Rect2(Vector2.ZERO, PAGE)
		var scaled := _texture.get_size()
		var cover := maxf(PAGE.x / scaled.x, PAGE.y / scaled.y)
		var crop := PAGE / cover
		draw_texture_rect_region(_texture, bounds, Rect2((scaled - crop) * 0.5, crop))
		return

	var upper: Color = _palette[0]
	var stone: Color = _palette[1]
	var trim: Color = _palette[2]
	var floor: Color = _palette[3]
	draw_rect(Rect2(Vector2.ZERO, PAGE), stone)
	draw_rect(Rect2(0, 817, PAGE.x, 463), floor)
	if _area_id == "royal_garden":
		draw_circle(Vector2(360, 407), 238, upper, true, -1, true)
		draw_circle(Vector2(360, 407), 222, trim.darkened(0.17), true, -1, true)
		draw_circle(Vector2(360, 407), 62, Color("#e5c796"), true, -1, true)
		for index in 11:
			var x := 39.0 + index * 64.0
			draw_circle(Vector2(x, 700 - sin(index * 1.7) * 38), 76.0, stone.darkened(0.30), true, -1, true)
	else:
		for x: float in [130.0, 360.0, 590.0]:
			var width := 182.0 if x == 360.0 else 120.0
			var arch := Vector2(x, 405.0 if x == 360.0 else 428.0)
			draw_circle(arch, width * 0.5, upper, true, -1, true)
			draw_rect(Rect2(x - width * 0.5, arch.y, width, 817 - arch.y), upper)
			draw_arc(arch, width * 0.5, PI, TAU, 48, trim, 3, true)
			for side: int in [-1, 1]:
				var edge := x + side * width * 0.5
				draw_line(Vector2(edge, arch.y), Vector2(edge, 817), trim, 2, true)
			draw_line(arch + Vector2(0, -width * 0.47), Vector2(x, 807), stone, 3, true)
		for y in range(329, 817, 61):
			for x: float in [34.0, 686.0]:
				draw_line(Vector2(x - 33, y), Vector2(x + 33, y), trim.darkened(0.28), 2, true)

	draw_line(Vector2(0, 817), Vector2(720, 817), trim, 3, true)
	for y: float in [844.0, 894.0, 961.0, 1045.0, 1155.0]:
		draw_line(Vector2(0, y), Vector2(720, y), stone, 2, true)
	for x: float in [-470.0, -120.0, 260.0, 460.0, 840.0, 1190.0]:
		draw_line(Vector2(360, 761).lerp(Vector2(x, 1280), 0.108), Vector2(x, 1280), stone, 2, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(313, 817), Vector2(407, 817), Vector2(532, 1280), Vector2(188, 1280),
	]), upper.lightened(0.08))
	for side: int in [-1, 1]:
		draw_line(Vector2(360 + side * 47, 817), Vector2(360 + side * 172, 1280), trim, 2, true)
