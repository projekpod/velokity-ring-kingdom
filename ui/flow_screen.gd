extends Control

const PAGE := Vector2(720, 1280)
const INK := Color("#171229")
const CREAM := Color("#fff1d9")
const GOLD := Color("#efc477")
const MUTED := Color("#d8bbdc")

var content := Control.new()


func _ready() -> void:
	add_child(content)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)
	_place()


func _place() -> void:
	content.position = (size - PAGE) / 2.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_set_transform(content.position)
	for side: int in [-1, 1]:
		var x := 360.0 + side * 338
		draw_line(Vector2(x, 148), Vector2(x, 1225), Color("#51354f"), 1, true)
		draw_circle(Vector2(x, 156), 4.0, GOLD, true, -1, true)


func label(text: String, rect: Rect2, font_size := 24, color := CREAM) -> Label:
	var output := Label.new()
	output.text = text
	output.position = rect.position
	output.size = rect.size
	output.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	output.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	output.mouse_filter = Control.MOUSE_FILTER_IGNORE
	output.add_theme_font_size_override("font_size", font_size)
	output.add_theme_color_override("font_color", color)
	content.add_child(output)
	return output


func button(text: String, rect: Rect2, action: Callable) -> Button:
	var output := Button.new()
	output.text = text
	output.position = rect.position
	output.custom_minimum_size = rect.size
	style_button(output)
	output.pressed.connect(action)
	content.add_child(output)
	return output


static func style_button(node: Button, active := false) -> void:
	node.add_theme_font_size_override("font_size", 25)
	node.add_theme_color_override("font_color", CREAM)
	node.add_theme_color_override("font_disabled_color", Color("#bfafc5"))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(20)
		style.set_border_width_all(2)
		var base := Color("#7a453d") if active else Color("#31213f")
		style.bg_color = Color("#251c32") if state == "disabled" else base
		if state == "hover":
			style.bg_color = base.lightened(0.16)
		elif state == "pressed":
			style.bg_color = base.darkened(0.14)
		style.border_color = GOLD if active and state != "disabled" else Color("#745677")
		node.add_theme_stylebox_override(state, style)


static func qa_enabled() -> bool:
	return OS.has_feature("web") and OS.has_feature("qa")


static func qa_screen(screen: String) -> void:
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-screen", screen)


func go(path: String) -> void:
	Audio.play_effect(&"button")
	get_tree().change_scene_to_file(path)
