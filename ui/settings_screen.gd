extends "res://ui/flow_screen.gd"

const ROWS := [
	["sound", "SETTINGS_SOUND"], ["effects_volume", "SETTINGS_EFFECTS_VOLUME"],
	["music", "SETTINGS_MUSIC"], ["music_volume", "SETTINGS_MUSIC_VOLUME"],
	["vibration", "SETTINGS_VIBRATION"], ["calm_mode", "SETTINGS_CALM"], ["language", "SETTINGS_LANGUAGE"],
]

var _back: Button
var _heading: Label
var _status: Label
var _fields := {}
var _names := {}
var _descriptions := {}
var _saving := false
var _return_path: String


func _ready() -> void:
	super()
	_return_path = get_tree().get_meta(&"settings_return", "res://scenes/main.tscn")
	get_tree().remove_meta(&"settings_return")
	_back = button("", Rect2(44, 38, 174, 108), _go_back)
	_heading = label("", Rect2(44, 152, 632, 86), 47)
	_status = label("", Rect2(44, 1130, 632, 70), 23, GOLD)
	for index in ROWS.size():
		var key: String = ROWS[index][0]
		var top := 259.0 + index * 117.0
		_names[key] = label("", Rect2(62, top, 322, 108), 25)
		_names[key].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if key in ["vibration", "calm_mode"]:
			_names[key].size.y = 70
			var help := label("", Rect2(62, top + 60, 326, 43), 17, MUTED)
			help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_descriptions[key] = help
		if key.ends_with("_volume"):
			var slider := HSlider.new()
			slider.max_value = 100
			slider.step = 5
			slider.position = Vector2(414, top)
			slider.size = Vector2(222, 108)
			slider.drag_ended.connect(_save_volume.bind(key, slider))
			slider.gui_input.connect(_save_keyboard_volume.bind(key, slider))
			content.add_child(slider)
			_fields[key] = slider
		else:
			_fields[key] = button("", Rect2(396, top, 246, 108), _toggle.bind(key))
	Events.settings_changed.connect(_refresh)
	_refresh()
	qa_screen("settings")


func _refresh() -> void:
	_back.text = tr("FLOW_BACK")
	_heading.text = tr("SETTINGS_TITLE")
	for row in ROWS:
		var key: String = row[0]
		var value: Variant = Settings.get_value(key)
		_names[key].text = tr(row[1])
		if _descriptions.has(key):
			_descriptions[key].text = tr(row[1] + "_HELP")
		var field: Control = _fields[key]
		field.accessibility_name = _names[key].text
		if field is Slider:
			field.set_value_no_signal(value)
		elif key == "language":
			field.text = "Indonesia" if TranslationServer.get_locale().begins_with("id") else "English"
		else:
			field.text = tr("SETTINGS_ON" if value else "SETTINGS_OFF")


func _toggle(key: String) -> void:
	if key == "language":
		await _set_value(key, "en" if TranslationServer.get_locale().begins_with("id") else "id")
	else:
		await _set_value(key, not Settings.get_value(key))


func _save_volume(changed: bool, key: String, slider: HSlider) -> void:
	if changed:
		await _set_value(key, int(slider.value))


func _save_keyboard_volume(event: InputEvent, key: String, slider: HSlider) -> void:
	if event is InputEventKey and not event.pressed and int(slider.value) != Settings.get_value(key):
		await _set_value(key, int(slider.value))


func _set_value(key: String, value: Variant) -> void:
	if _saving:
		return
	_saving = true
	var saved := await Settings.set_value(key, value)
	_saving = false
	if saved and key == "vibration" and value == true:
		Settings.vibrate(&"preview")
	_status.text = "" if saved else tr("FLOW_SAVE_FAILED")
	_refresh()


func _go_back() -> void:
	if not _saving:
		go(_return_path)
