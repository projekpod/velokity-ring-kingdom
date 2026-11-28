extends Node2D

signal tapped
signal pose_changed(pose: StringName)

const FurRamp := preload("res://scripts/shop/fur_ramp.gd")
const INNER_EARS := {
	&"celebrate": Vector4(0.354, 0.137, 0.593, 0.103),
	&"sad": Vector4(0.422, 0.15, 0.660, 0.155),
	&"sleepy": Vector4(0.522, 0.144, 0.735, 0.260),
	&"panic": Vector4(0.354, 0.19, 0.601, 0.153),
}
const Wardrobe := preload("res://scripts/shop/wardrobe.gd")
const RECOLOR := preload("res://ui/king_recolor.gdshader")
const RAISED_PADS := {
	&"celebrate": Vector4(0.246, 0.251, 0.790, 0.158),
	&"cheer": Vector4(-1, -1, 0.786, 0.158),
	&"panic": Vector4(0.253, 0.255, 0.707, 0.151),
}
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
var _preview := false
var _recolor := ShaderMaterial.new()
var _tints := {}
var _auras := {}

@onready var _save := get_node("/root/Save")
@onready var _economy := get_node("/root/Economy")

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
	_recolor.shader = RECOLOR
	_recolor.set_shader_parameter("white_threshold", Vector2(FurRamp.WHITE_VALUE, FurRamp.WHITE_SATURATION))
	_events.settings_changed.connect(_read_calm)
	_events.cosmetics_changed.connect(_read_outfit)
	_save.startup_finished.connect(_read_outfit)
	_read_outfit()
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


func preview_outfit(outfit: Dictionary) -> void:
	_preview = true
	_apply_outfit(outfit)


func _read_outfit() -> void:
	if not _preview:
		_apply_outfit(_economy.outfit())


func _apply_outfit(outfit: Dictionary) -> void:
	_tints.clear()
	_auras.clear()
	for slot in Wardrobe.SLOTS:
		var id: String = outfit.get(slot, "")
		var row := Wardrobe.item(slot, id)
		var active: bool = not row.is_empty() and row[1] > 0
		var tint: Color = row[2] if active else Color.TRANSPARENT
		_tints[slot] = tint
		if slot != "fur":
			_recolor.set_shader_parameter(slot + "_tint", tint)
		if active and Wardrobe.has_aura(slot, id):
			_auras[slot] = tint
	var ramp := FurRamp.texture(outfit.get("fur", ""))
	_recolor.set_shader_parameter("fur_enabled", ramp != null)
	_recolor.set_shader_parameter("fur_ramp", ramp)
	_sprite.material = _recolor if not outfit.is_empty() else null
	queue_redraw()


func _read_calm() -> void:
	_calm = _settings.get_value("calm_mode")
	queue_redraw()


func _set_pose(next: StringName) -> void:
	if next != pose:
		_transition = 0.0
	pose = next
	_sprite.texture = _art.get(pose)
	_recolor.set_shader_parameter("crown_bottom", 0.27 if pose == &"sleepy" else 0.19)
	_recolor.set_shader_parameter("raised_pads", RAISED_PADS.get(pose, Vector4(-1, -1, -1, -1)))
	_recolor.set_shader_parameter("inner_ears", INNER_EARS.get(pose, Vector4(0.353, 0.160, 0.593, 0.118)))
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
	if _sprite.texture == null or (not _auras.is_empty() and not _calm):
		queue_redraw()


func _draw() -> void:
	_draw_auras()
	if _sprite.texture != null:
		return
	# Placeholder uses the same canvas and seat anchor as the art.
	draw_set_transform(_sprite.position, _sprite.rotation, _sprite.scale)
	var face := Vector2(350, 335) - SEAT
	draw_circle(face + Vector2(0, 155), 175, _fallback_tint("cape", Color("#9f384e")))
	draw_circle(face, 188, _fallback_tint("fur", Color("#818ba4")))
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
	]), _fallback_tint("crown", Color("#efc477")))


func _fallback_tint(slot: String, standard: Color) -> Color:
	var tint: Color = _tints.get(slot, Color.TRANSPARENT)
	return tint if tint.a > 0.0 else standard


func _draw_auras() -> void:
	var center := Vector2(360, 384) - SEAT
	var time := 0.0 if _calm else _clock
	for index in Wardrobe.SLOTS.size():
		var slot: String = Wardrobe.SLOTS[index]
		if not _auras.has(slot):
			continue
		var tint: Color = _auras[slot]
		var orbit := Vector2(307.0 + index * 23.0, 266.0 + index * 21.0)
		var angle := index * 2.2 + time * (0.28 + index * 0.08)
		var arc := PackedVector2Array()
		for step in 41:
			var point := center + Vector2.from_angle(angle + float(step) * TAU / 40.0) * orbit
			arc.append(point)
		draw_polyline(arc, Color(tint, 0.085 if _calm else 0.14), 14.0, true)
		draw_polyline(arc, Color(tint, 0.28 if _calm else 0.48), 2.2, true)
		for step in 7:
			var theta := angle + float(step) * TAU / 7.0
			var point := center + Vector2.from_angle(theta) * orbit
			var length := 6.0 + (float(step % 3) * 2.0 if _calm else 3.0 + 3.0 * sin(time * 1.8 + theta))
			draw_line(point - Vector2(length, 0), point + Vector2(length, 0), Color(tint, 0.8), 2.25, true)
			draw_line(point - Vector2(0, length), point + Vector2(0, length), tint, 2.25, true)
