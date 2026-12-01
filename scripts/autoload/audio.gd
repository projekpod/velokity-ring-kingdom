extends Node

const EFFECTS := &"SFX"
const MUSIC := &"Music"
const CUES := [&"coin", &"button", &"ring_turn", &"ring_tick", &"ring_pop", &"ring_combo",
	&"win_1", &"win_2", &"win_3", &"win_4", &"level_loss", &"king_mrrp"]
# Keep the short drag tick and King vocal response in the background of the mix.
const CUE_TRIM_DB := {&"ring_tick": -2.0, &"king_mrrp": -7.0}
const SCRAPE_TRIM_DB := -1.0
const MUSIC_FADE := 1.0
const SCRAPE_FADE := 10.0  # level units per second

@onready var _settings := get_node("/root/Settings")
@onready var _events := get_node("/root/Events")
var _effects: Dictionary = {}
var _input_received := false
var _scrape := AudioStreamPlayer.new()
var _scrape_level := 0.0
var _scrape_target := 0.0
var _music_players: Dictionary = {}
var _music_requested := &"menu"
var _music_fade: Tween
var _music_destination := &""


func _ready() -> void:
	for theme: StringName in [&"menu", &"level"]:
		var music_player := AudioStreamPlayer.new()
		music_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		music_player.bus = MUSIC
		music_player.stream = load("res://audio/music_%s.wav" % theme)
		music_player.volume_linear = 0.0
		add_child(music_player)
		_music_players[theme] = music_player
	if not OS.has_feature("web"):
		_start_music_transition()
	for effect: StringName in CUES:
		var player := AudioStreamPlayer.new()
		# Web sample playback bypasses mixer effects, including the Master limiter.
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.bus = EFFECTS
		player.stream = load("res://audio/%s.wav" % effect)
		player.volume_db = CUE_TRIM_DB.get(effect, 0.0)
		player.max_polyphony = 3
		_effects[effect] = player
		add_child(player)
	# Looping pipe scrape for dragged rings; volume and pitch follow drag speed.
	_scrape.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	_scrape.bus = EFFECTS
	_scrape.stream = load("res://audio/ring_scrape.wav")
	add_child(_scrape)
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
	_start_music_transition()
	set_process_input(false)


func select_music(theme: StringName) -> void:
	_music_requested = theme
	if _input_received or not OS.has_feature("web"):
		_start_music_transition()


func _start_music_transition() -> void:
	if DisplayServer.get_name() == "headless" or _music_destination == _music_requested:
		return
	_music_destination = _music_requested
	if _music_fade != null and _music_fade.is_valid():
		_music_fade.kill()
	var next: AudioStreamPlayer = _music_players[_music_destination]
	if not next.playing:
		next.play()
	_music_fade = create_tween().set_parallel()
	for theme in _music_players:
		var player: AudioStreamPlayer = _music_players[theme]
		_music_fade.tween_property(player, "volume_linear", 1.0 if player == next else 0.0, MUSIC_FADE)
	_music_fade.finished.connect(_stop_faded_music)


func _stop_faded_music() -> void:
	for theme in _music_players:
		if theme != _music_destination:
			_music_players[theme].stop()


func play_effect(effect: StringName, pitch := 1.0) -> void:
	if _can_play():
		var player: AudioStreamPlayer = _effects.get(effect)
		if player != null:
			player.pitch_scale = pitch
			player.play()


## level 0..1 sets the scrape loudness; pitch follows speed. Call every frame while dragging.
func set_scrape(level: float, pitch := 1.0) -> void:
	_scrape_target = clampf(level, 0.0, 1.0) if _can_play() else 0.0
	_scrape.pitch_scale = clampf(pitch, 0.5, 2.0)


func _process(delta: float) -> void:
	_scrape_level = move_toward(_scrape_level, _scrape_target, delta * SCRAPE_FADE)
	if _scrape_level > 0.01:
		_scrape.volume_db = SCRAPE_TRIM_DB + linear_to_db(_scrape_level)
		if not _scrape.playing:
			_scrape.play()
	elif _scrape.playing:
		_scrape.stop()


func _can_play() -> bool:
	return _input_received and not get_tree().paused and _settings.get_value("sound")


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
