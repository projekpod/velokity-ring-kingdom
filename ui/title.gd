extends Control

const ART_ROOT := "res://art/source/velokity/"
const GOLD := Color("#efc477")
const INK := Color("#171229")
const CREAM := Color("#fff1d9")

var _king: Texture2D
var _cushion: Texture2D
var _halo := GradientTexture2D.new()
var _series: Label
var _title: Label
var _tagline: Label
var _play: Button
var _language: Button
var _settings_button: Button


func _ready() -> void:
	_king = _load_art("king_idle")
	_cushion = _load_art("cushion")
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 0.99, 1.0])
	gradient.colors = PackedColorArray([
		Color("#563650"), Color("#563650"), Color("#352345"), Color("#35234500"),
	])
	_halo.gradient = gradient
	_halo.width = 256
	_halo.height = 256
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(0.5, 0.0)
	_series = _make_label(40, 21, GOLD)
	_title = _make_label(74, 68, CREAM)
	_tagline = _make_label(161, 24, Color("#d9bdda"))
	_play = _make_button(Vector2(296, 108), 32, Color("#9c513f"))
	_play.pressed.connect(_play_levels)
	_language = _make_button(Vector2(232, 108), 24, Color("#332142"))
	_language.pressed.connect(_switch_language)
	_settings_button = _make_button(Vector2(232, 108), 24, Color("#332142"))
	_settings_button.pressed.connect(_open_settings)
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


func _make_button(minimum: Vector2, font_size: int, color: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = minimum
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.13)))
	button.add_theme_stylebox_override("pressed", _button_style(color.darkened(0.15)))
	add_child(button)
	return button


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
	for label: Label in [_series, _title, _tagline]:
		label.size.x = size.x
	_play.position = Vector2((size.x - _play.size.x) / 2.0, top + 845)
	_language.position = Vector2(size.x / 2.0 - 242, top + 974)
	_settings_button.position = Vector2(size.x / 2.0 + 10, top + 974)
	queue_redraw()


func _refresh_text() -> void:
	_series.text = tr("SERIES_TITLE")
	_title.text = tr("GAME_TITLE")
	_tagline.text = tr("TITLE_TAGLINE")
	_play.text = tr("PLAY_GAME")
	_settings_button.text = tr("SETTINGS_TITLE")
	var is_indonesian := TranslationServer.get_locale().get_slice("_", 0) == "id"
	_language.text = "English" if is_indonesian else "Indonesia"
	_language.tooltip_text = tr("LANGUAGE_SWITCH")
	_language.accessibility_name = _language.tooltip_text
	if OS.has_feature("web") and OS.has_feature("qa"):
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-locale", "id" if is_indonesian else "en")


func _play_levels() -> void:
	Audio.play_effect(&"button")
	get_tree().change_scene_to_file("res://scenes/kingdom_map.tscn")


func _open_settings() -> void:
	Audio.play_effect(&"button")
	get_tree().set_meta(&"settings_return", "res://scenes/main.tscn")
	get_tree().change_scene_to_file("res://scenes/settings_screen.tscn")


func _switch_language() -> void:
	var is_indonesian := TranslationServer.get_locale().get_slice("_", 0) == "id"
	if await Settings.set_value("language", "en" if is_indonesian else "id"):
		Audio.play_effect(&"button")


func _first_screen_ready() -> void:
	if not Save.startup_complete:
		await Save.startup_finished
	if OS.has_feature("web") and OS.has_feature("qa"):
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-screen", "title")
		html.removeAttribute("data-velokity-qa-status")
		html.removeAttribute("data-velokity-qa-moves")
		html.removeAttribute("data-velokity-qa-level")
	Ads.notify_game_ready()


func _load_art(name: String) -> Texture2D:
	var path := ART_ROOT + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_set_transform(Vector2(size.x / 2.0, (size.y - 1080.0) / 2.0))
	var center := Vector2(0, 540)
	draw_texture_rect(_halo, Rect2(center - Vector2(410, 410), Vector2(820, 820)), false)
	for radius in [311.0, 288.0]:
		draw_arc(center, radius, 0.25, TAU - 0.25, 128, Color("#98627b"), 1.5, true)
	for point in [Vector2(-268, 330), Vector2(242, 324), Vector2(-187, 276), Vector2(149, 283), Vector2(252, 690), Vector2(-258, 711)]:
		_diamond(point, 7.0, GOLD)
	_draw_castle(Vector2(-350, 793))
	var crown_scale := 0.64
	var king_top := Vector2(-345 * crown_scale, 270)
	var seat := king_top + Vector2(345, 687) * crown_scale
	if _cushion:
		draw_texture_rect(_cushion, Rect2(seat - Vector2(195, 140), Vector2(390, 260)), false)
	else:
		draw_circle(seat, 138, Color("#744983"))
	if _king:
		draw_texture_rect(_king, Rect2(king_top, Vector2(720, 719) * crown_scale), false)
	else:
		_draw_king_placeholder(center + Vector2(0, 10))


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
