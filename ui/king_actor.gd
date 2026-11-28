extends Node2D

signal tapped
signal pose_changed(pose: StringName)

const Rules := preload("res://scripts/juice/juice_rules.gd")
const ART_ROOT := "res://art/source/velokity/"
const SEAT := Vector2(345, 687)
const CANVAS := Vector2(720, 719)
const POSES := [&"idle", &"idle_blink", &"happy", &"laughing", &"surprised", &"panic",
	&"proud", &"thinking", &"sad", &"celebrate", &"cheer", &"sleepy"]

var pose := &"idle"
var idle_reactions_enabled := true
var _sprite := Sprite2D.new()
var _art: Dictionary = {}
var _hit := Button.new()
var _clock := 0.0
var _time_left := 0.0
var _transition := 1.0
var _blink_left := 0.0
var _last_glance := -Rules.GLANCE_INTERVAL
var _last_activity := 0.0
var _idle_stage := &"idle"
var _after_surprise := false
var _followup := &""
var _calm := false

@onready var _settings := get_node("/root/Settings")
@onready var _events := get_node("/root/Events")
@onready var _audio := get_node("/root/Audio")


func _ready() -> void:
	for name: StringName in POSES:
		var path := ART_ROOT + "king_%s.png" % name
		if ResourceLoader.exists(path):
			_art[name] = load(path)
	_sprite.centered = false
	_sprite.offset = -SEAT
	add_child(_sprite)
	_hit.position = Vector2(72, 45) - SEAT
	_hit.size = Vector2(580, 650)
	_hit.flat = true
	_hit.tooltip_text = tr("KING_TAP")
	_hit.accessibility_name = _hit.tooltip_text
	for state: String in ["normal", "hover", "pressed", "focus"]:
		_hit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_hit.pressed.connect(_on_tap)
	add_child(_hit)
	_events.settings_changed.connect(_read_calm)
	_read_calm()
	reset()


func reset() -> void:
	_followup = &""
	_after_surprise = false
	_idle_stage = &"idle"
	_last_activity = _clock
	_last_glance = _clock - Rules.GLANCE_INTERVAL
	_blink_left = randf_range(3.0, 6.0)
	_set_pose(&"idle")
	_transition = 1.0


func activity() -> void:
	var was_idle_reaction := _idle_stage != &"idle" and pose == _idle_stage
	_last_activity = _clock
	_idle_stage = &"idle"
	if was_idle_reaction:
		_set_pose(&"idle")


func on_turn(moves_left: int) -> void:
	activity()
	var next := Rules.turn_pose(moves_left, _clock - _last_glance, randf() < 0.42)
	if next == &"thinking" and pose == &"idle":
		_last_glance = _clock
		react(next)
	elif next == &"panic":
		react(next)


func on_pop(combo: int, previous: int) -> void:
	if combo == 1:
		react(Rules.pop_pose(combo))
	elif previous < 2:
		react(Rules.pop_pose(combo), 0.66, &"laughing")
		_after_surprise = true


func react(next: StringName, duration := Rules.REACTION_TIME, followup := &"") -> void:
	_after_surprise = false
	_followup = followup
	_time_left = duration * (0.65 if _calm else 1.0)
	_set_pose(next)


func combo_showing() -> bool:
	return _after_surprise and pose in [&"surprised", &"laughing"]


func _on_tap() -> void:
	activity()
	react(Rules.TAP_POSES[randi_range(0, Rules.TAP_POSES.size() - 1)])
	_audio.play_effect(&"king_mrrp")
	tapped.emit()


func _read_calm() -> void:
	_calm = _settings.get_value("calm_mode")


func _set_pose(next: StringName) -> void:
	if next != pose:
		_transition = 0.0
	pose = next
	_sprite.texture = _art.get(pose)
	pose_changed.emit(next)
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if pose != &"idle":
		_time_left -= delta
		if _time_left <= 0.0:
			if _followup != &"":
				var combo := _after_surprise
				react(_followup, 0.82)
				_after_surprise = combo
			else:
				_after_surprise = false
				_set_pose(&"idle")
				_blink_left = randf_range(3.0, 6.0)
	else:
		var next := Rules.idle_pose(_clock - _last_activity)
		if idle_reactions_enabled and next != &"idle" and next != _idle_stage:
			_idle_stage = next
			react(next)
		else:
			_blink_left -= delta
			if _blink_left <= -0.12:
				_blink_left = randf_range(3.0, 6.0)
			var texture: Texture2D = _art.get(&"idle_blink" if _blink_left <= 0.0 else &"idle")
			if texture != _sprite.texture:
				_sprite.texture = texture
				queue_redraw()

	_transition = minf(1.0, _transition + delta / (0.22 if _calm else 0.36))
	var pulse := sin(_transition * TAU) * (1.0 - _transition)
	var breath := 1.0 + 0.015 * (0.5 - cos(_clock * TAU / 4.0) * 0.5)
	var stretch := pulse * (0.035 if _calm else 0.11)
	_sprite.scale = Vector2(breath + stretch, breath - stretch)
	_sprite.rotation = sin(_clock * TAU / 3.7) * (0.004 if _calm else 0.013) + stretch * 0.09
	var hopping := pose in [&"celebrate", &"panic"]
	_sprite.position.y = -sin(_transition * PI) * (13.0 if _calm else 36.0) if hopping else 0.0
	if _sprite.texture == null:
		queue_redraw()


func _draw() -> void:
	if _sprite.texture != null:
		return
	# Placeholder uses the same canvas and seat anchor as the art.
	draw_set_transform(_sprite.position, _sprite.rotation, _sprite.scale)
	var face := Vector2(350, 335) - SEAT
	draw_circle(face + Vector2(0, 155), 175, Color("#9f384e"))
	draw_circle(face, 188, Color("#818ba4"))
	var eyes_closed := pose in [&"sleepy", &"laughing"] or (pose == &"idle" and _blink_left <= 0.0)
	var wide := pose in [&"surprised", &"panic"]
	for side: int in [-1, 1]:
		var eye := face + Vector2(side * 68, -15)
		if eyes_closed:
			draw_line(eye - Vector2(21, 0), eye + Vector2(21, 0), Color("#171229"), 9.0, true)
		else:
			draw_circle(eye, 30 if wide else 22, Color("#e1a263"))
			draw_circle(eye + Vector2(4, 0), 8, Color("#171229"))
		if pose == &"sad":
			draw_circle(eye + Vector2(side * 10, 37), 9, Color("#80c6ec"))
	var mouth := face + Vector2(0, 66)
	if wide:
		draw_circle(mouth, 24, Color("#342340"))
	else:
		draw_arc(mouth + Vector2(0, 5 if pose == &"sad" else -8), 34,
				PI if pose == &"sad" else 0.0, TAU if pose == &"sad" else PI, 14, Color("#342340"), 10, true)
	draw_colored_polygon(PackedVector2Array([
		face + Vector2(-103, -137), face + Vector2(-123, -244), face + Vector2(-44, -220),
		face + Vector2(0, -274), face + Vector2(44, -220), face + Vector2(123, -244),
		face + Vector2(103, -137),
	]), Color("#efc477"))
