extends Node

const Haptics := preload("res://scripts/juice/haptics.gd")

var _haptic: Tween
const SaveSchema := preload("res://scripts/autoload/save.gd")

@onready var _save := get_node("/root/Save")
@onready var _events := get_node("/root/Events")
var _device_locale := TranslationServer.get_locale()


func _ready() -> void:
	for language in ["en", "id"]:
		var path := "res://i18n/strings.%s.translation" % language
		if ResourceLoader.exists(path):
			TranslationServer.add_translation(load(path))
	if OS.has_feature("web"):
		var platform: Object = get_node("/root/Bridge").platform
		if platform != null and platform.language is String and not platform.language.is_empty():
			_device_locale = platform.language
	if _save.startup_complete:
		_apply_locale()
	else:
		_save.startup_finished.connect(_apply_loaded_settings)


func _apply_loaded_settings() -> void:
	_apply_locale()
	_events.settings_changed.emit()


func get_value(key: String) -> Variant:
	return _save.data.settings.get(key)


func set_value(key: String, value: Variant) -> bool:
	await _save.wait_for_pending_writes()
	var previous: Variant = get_value(key)
	if previous == null or typeof(previous) != typeof(value):
		return false
	if key == "language" and value not in ["", "en", "id"]:
		return false
	if key in SaveSchema.VOLUME_SETTINGS and (value < 0 or value > 100):
		return false
	if previous == value:
		return true
	var snapshot: Dictionary = _save.data.duplicate(true)
	snapshot.settings[key] = value
	if await _save.commit(snapshot) != OK:
		return false
	_apply_locale()
	_events.settings_changed.emit()
	return true


func _apply_locale() -> void:
	var locale: String = get_value("language")
	TranslationServer.set_locale(_device_locale if locale.is_empty() else locale)


func vibrate_tick() -> void:
	vibrate(&"tick")


func vibrate_for_mistake() -> void:
	vibrate(&"mistake")


func vibrate(event: StringName) -> void:
	var pattern := Haptics.pattern(event, get_value("calm_mode"), get_value("vibration"))
	if pattern.is_empty() or get_tree().paused:
		return
	if OS.has_feature("web"):
		JavaScriptBridge.eval("navigator.vibrate?.(%s)" % JSON.stringify(pattern), true)
		return
	if _haptic != null and _haptic.is_valid():
		_haptic.kill()
	Input.vibrate_handheld(pattern[0])
	if pattern.size() > 1:
		_haptic = create_tween()
		var index := 1
		while index + 1 < pattern.size():
			_haptic.tween_interval((pattern[index - 1] + pattern[index]) / 1000.0)
			_haptic.tween_callback(_native_pulse.bind(pattern[index + 1]))
			index += 2


func _native_pulse(milliseconds: int) -> void:
	if get_value("vibration") and not get_value("calm_mode"):
		Input.vibrate_handheld(milliseconds)
