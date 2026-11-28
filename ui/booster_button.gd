extends Button

const INK := Color("#1a152b")
const GOLD := Color("#efc477")
const CREAM := Color("#fff1d9")

var kind := &""
var stock := 0
var buy_text := ""
var title := ""


func configure(name_text: String, count: int, price_text: String) -> void:
	title = name_text
	stock = count
	buy_text = price_text
	accessibility_name = "%s · %s" % [title, str(stock) if stock > 0 else buy_text]
	queue_redraw()


func _draw() -> void:
	var color := Color("#baa8b8") if disabled else GOLD
	var center := Vector2(size.x * 0.5, 41)
	match kind:
		&"rewind":
			draw_arc(center, 12, -2.62, 2.25, 26, color, 4, true)
			draw_colored_polygon(PackedVector2Array([center + Vector2(-16, -10),
					center + Vector2(-4, -16), center + Vector2(-5, -3)]), color)
		&"key":
			draw_circle(center + Vector2(-7, -6), 7, color, false, 4, true)
			draw_line(center + Vector2(-2, -1), center + Vector2(13, 14), color, 4, true)
			draw_line(center + Vector2(7, 8), center + Vector2(13, 3), color, 4, true)
		&"hammer":
			draw_line(center + Vector2(-9, 13), center + Vector2(6, -8), color, 5, true)
			draw_line(center + Vector2(-4, -15), center + Vector2(12, -4), color, 9, true)
	var font := get_theme_font("font")
	var title_size := 23
	draw_string(font, Vector2(0, 86), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, title_size,
			color if disabled else CREAM)
	if stock > 0:
		var point := Vector2(size.x - 31, 27)
		var badge := "99+" if stock > 99 else str(stock)
		draw_circle(point, 19.0, INK, true, -1, true)
		draw_circle(point, 19.0, color, false, 1.4, true)
		draw_string(font, point + Vector2(-19, 6), badge, HORIZONTAL_ALIGNMENT_CENTER, 38, 17, color)
	else:
		draw_string(font, Vector2(0, 119), buy_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, color)
