extends Control

const ART_ROOT := "res://art/source/velokity/"
const GOLD := Color("#efc477")
const INK := Color("#171229")
const CREAM := Color("#fff1d9")

var _king: Texture2D
var _cushion: Texture2D
var _series: Label
var _title: Label
var _tagline: Label
var _status: Label
var _language: Button


func _ready() -> void:
	_king = _load_art("king_idle")
	_cushion = _load_art("cushion")
	_series = _make_label(40, 21, GOLD)
	_title = _make_label(74, 68, CREAM)
	_tagline = _make_label(161, 24, Color("#d9bdda"))
	_status = _make_label(989, 19, Color("#d9bdda"))
	_language = Button.new()
	_language.custom_minimum_size = Vector2(138, 56)
	_language.add_theme_font_size_override("font_size", 19)
	_language.add_theme_color_override("font_color", CREAM)
	_language.add_theme_stylebox_override("normal", _button_style(Color("#332142")))
	_language.add_theme_stylebox_override("hover", _button_style(Color("#493052")))
	_language.add_theme_stylebox_override("pressed", _button_style(Color("#21162f")))
	add_child(_language)
	_language.pressed.connect(_switch_language)
	resized.connect(_layout)
	Events.settings_changed.connect(_refresh_text)
	_refresh_text()
	_layout()
	_first_screen_ready.call_deferred()


func _make_label(top: float, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position.y = top
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(27)
	return style


func _layout() -> void:
	var top := (size.y - 1080.0) / 2.0
	_series.position.y = top + 40
	_title.position.y = top + 74
	_tagline.position.y = top + 161
	_status.position.y = top + 989
	for label: Label in [_series, _title, _tagline, _status]:
		label.size.x = size.x
	_language.position = Vector2((size.x - _language.size.x) / 2.0, top + 911)
	queue_redraw()


func _refresh_text() -> void:
	_series.text = tr("SERIES_TITLE")
	_title.text = tr("GAME_TITLE")
	_tagline.text = tr("TITLE_TAGLINE")
	_status.text = tr("TITLE_STATUS")
	var is_indonesian := TranslationServer.get_locale().get_slice("_", 0) == "id"
	_language.text = "English" if is_indonesian else "Indonesia"
	_language.tooltip_text = tr("LANGUAGE_SWITCH")
	_language.accessibility_name = _language.tooltip_text
	if OS.has_feature("web") and OS.has_feature("qa"):
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-locale", "id" if is_indonesian else "en")


func _switch_language() -> void:
	var is_indonesian := TranslationServer.get_locale().get_slice("_", 0) == "id"
	if await Settings.set_value("language", "en" if is_indonesian else "id"):
		Audio.play_effect(&"button")


func _first_screen_ready() -> void:
	if not Save.startup_complete:
		await Save.startup_finished
	if OS.has_feature("web") and OS.has_feature("qa"):
		JavaScriptBridge.get_interface("document").documentElement.setAttribute("data-velokity-qa-screen", "title")
	Ads.notify_game_ready()


func _load_art(name: String) -> Texture2D:
	var path := ART_ROOT + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_set_transform(Vector2(size.x / 2.0, (size.y - 1080.0) / 2.0))
	var center := Vector2(0, 540)
	for radius in range(410, 160, -5):
		var weight := 1.0 - (radius - 165.0) / 245.0
		draw_circle(center, radius, Color("#352345").lerp(Color("#563650"), weight))
	for radius in [311.0, 288.0]:
		draw_arc(center, radius, 0.25, TAU - 0.25, 128, Color("#98627b"), 1.5, true)
	for point in [Vector2(-268, 330), Vector2(242, 324), Vector2(-187, 276), Vector2(149, 283), Vector2(252, 690), Vector2(-258, 711)]:
		_diamond(point, 7.0, GOLD)
	_draw_castle(Vector2(-350, 793))
	draw_set_transform(Vector2(size.x / 2.0, (size.y - 1080.0) / 2.0))
	var king_top := Vector2(-248, 286)
	var crown_scale := 0.72
	var seat := king_top + Vector2(345, 687) * crown_scale
	if _cushion:
		draw_texture_rect(_cushion, Rect2(seat - Vector2(243, 143), Vector2(486, 324)), false)
	else:
		draw_circle(seat, 138, Color("#744983"))
	if _king:
		draw_texture_rect(_king, Rect2(king_top, Vector2(720, 719) * crown_scale), false)
	else:
		_draw_king_placeholder(center + Vector2(0, 57))
	draw_line(Vector2(-218, 882), Vector2(218, 882), Color("#78516d"), 1)
	_diamond(Vector2(0, 882), 6.0, GOLD)


func _draw_castle(origin: Vector2) -> void:
	var stone := Color("#261934")
	draw_rect(Rect2(origin + Vector2(0, -38), Vector2(700, 110)), stone)
	for x in [32, 123, 518, 609]:
		var base := origin + Vector2(x, -152 if x in [32, 609] else -96)
		draw_rect(Rect2(base, Vector2(59, 155)), stone)
		for tooth in [0, 23, 46]:
			draw_rect(Rect2(base + Vector2(tooth, -18), Vector2(13, 20)), stone)
		draw_rect(Rect2(base + Vector2(26, 29), Vector2(8, 21)), Color("#8c617c"))


func _draw_king_placeholder(center: Vector2) -> void:
	var fur := Color("#818ba4")
	draw_circle(center + Vector2(0, 115), 103, Color("#9f384e"))
	for side in [-1, 1]:
		draw_colored_polygon(PackedVector2Array([center + Vector2(side * 125, -136), center + Vector2(side * 48, -88), center + Vector2(side * 110, -40)]), fur)
	draw_circle(center, 123, fur)
	for side in [-1, 1]:
		draw_circle(center + Vector2(side * 46, -18), 13, Color("#e1a263"))
		draw_circle(center + Vector2(side * 46 + 3, -18), 5, INK)
	draw_colored_polygon(PackedVector2Array([center + Vector2(-64, -95), center + Vector2(-76, -162), center + Vector2(-27, -138), center + Vector2(0, -177), center + Vector2(27, -138), center + Vector2(76, -162), center + Vector2(64, -95)]), GOLD)
	_diamond(center + Vector2(0, -129), 14.0, Color("#5785b9"))
	_diamond(center + Vector2(0, 20), 9.0, INK)
	draw_circle(center + Vector2(0, 128), 17, GOLD)


func _diamond(point: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([point + Vector2.UP * radius, point + Vector2.RIGHT * radius, point + Vector2.DOWN * radius, point + Vector2.LEFT * radius]), color)
