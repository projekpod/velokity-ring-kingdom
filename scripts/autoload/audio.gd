extends Node

const EFFECTS := &"SFX"
const MUSIC := &"Music"
const CUES := [&"coin", &"button"]

@onready var _settings := get_node("/root/Settings")
@onready var _events := get_node("/root/Events")
var _effects: Dictionary = {}
var _input_received := false


func _ready() -> void:
	for effect: StringName in CUES:
		var player := AudioStreamPlayer.new()
		# Web sample playback bypasses mixer effects, including the Master limiter.
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.bus = EFFECTS
		player.stream = load("res://audio/%s.wav" % effect)
		_effects[effect] = player
		add_child(player)
	_events.settings_changed.connect(_apply_settings)
	_events.coins_earned.connect(play_effect.bind(&"coin"))
	_apply_settings()


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		if event.button_index > MOUSE_BUTTON_MIDDLE:
			return
	elif not (event is InputEventScreenTouch or event is InputEventKey or event is InputEventJoypadButton):
		return
	_input_received = true
	set_process_input(false)


func play_effect(effect: StringName) -> void:
	if _input_received and not get_tree().paused and _settings.get_value("sound"):
		var player: AudioStreamPlayer = _effects.get(effect)
		if player != null:
			player.play()


func _apply_settings() -> void:
	var calm: bool = _settings.get_value("calm_mode")
	var effects := AudioServer.get_bus_index(EFFECTS)
	var music := AudioServer.get_bus_index(MUSIC)
	var effects_volume: int = _settings.get_value("effects_volume")
	var music_volume: int = _settings.get_value("music_volume")
	AudioServer.set_bus_mute(effects, effects_volume == 0 or not _settings.get_value("sound"))
	AudioServer.set_bus_mute(music, music_volume == 0 or not _settings.get_value("music"))
	AudioServer.set_bus_volume_db(effects, (-6.0 if calm else 0.0) + linear_to_db(maxi(1, effects_volume) / 100.0))
	AudioServer.set_bus_volume_db(music, (-6.0 if calm else -3.0) + linear_to_db(maxi(1, music_volume) / 100.0))
