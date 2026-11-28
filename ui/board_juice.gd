extends Node2D

const Rules := preload("res://scripts/juice/juice_rules.gd")
const GOLD := Color("#efc477")
const COLORS := [Color("#efc477"), Color("#f28e95"), Color("#80c6ec"), Color("#bb9bed"), Color("#7cdbc1")]

var punch := Vector2.ZERO
var combo := 0
var _parts: Array[Particle] = []
var _combo_label := Label.new()
var _combo_left := 0.0
var _punch_left := 0.0
var _pulse_left := 0.0
var _since_flash := Rules.FLASH_INTERVAL
var _flash_center := Vector2.ZERO
var _flash_radius := 0.0
var _calm := false


class Particle extends RefCounted:
	var point: Vector2
	var velocity: Vector2
	var life: float
	var total: float
	var spin: float
	var angle: float
	var size: float
	var color: Color
	var spark: bool

@onready var _settings := get_node("/root/Settings")
@onready var _events := get_node("/root/Events")


func _ready() -> void:
	_combo_label.position = Vector2(155, 448)
	_combo_label.size = Vector2(410, 56)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_label.add_theme_font_size_override("font_size", 35)
	_combo_label.add_theme_color_override("font_color", GOLD)
	_combo_label.add_theme_color_override("font_outline_color", Color("#20152e"))
	_combo_label.add_theme_constant_override("outline_size", 8)
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label.hide()
	add_child(_combo_label)
	_events.settings_changed.connect(_read_calm)
	_read_calm()


func _read_calm() -> void:
	_calm = _settings.get_value("calm_mode")
	_punch_left = 0.0
	punch = Vector2.ZERO
	while _parts.size() > Rules.particle_cap(_calm):
		_parts.pop_front()


func clear() -> void:
	_parts.clear()
	_punch_left = 0.0
	punch = Vector2.ZERO
	_pulse_left = 0.0
	_combo_left = 0.0
	combo = 0
	_combo_label.hide()
	queue_redraw()


func pop_ring(center: Vector2, radius: float, start: float, sweep: float) -> void:
	var counts := Rules.pop_particles(_calm)
	for index in counts.x:
		var angle := start + sweep * (index + randf_range(0.18, 0.82)) / counts.x
		var radial := Vector2.from_angle(angle)
		var velocity := radial * randf_range(42, 135) + Vector2(0, -27)
		_spawn(center + radial * radius, velocity, GOLD, randf_range(0.46, 0.76), true)
	_scatter(center, counts.y, 0.65)
	if Rules.permits_flash(_since_flash):
		_since_flash = 0.0
		_pulse_left = 0.20
		_flash_center = center
		_flash_radius = radius
	if not _calm:
		_punch_left = 0.18


func sparkle(center: Vector2) -> void:
	for index in (7 if _calm else 18):
		var direction := Vector2.from_angle(randf() * TAU)
		_spawn(center + direction * randf_range(18, 67), direction * randf_range(75, 170),
				GOLD, randf_range(0.42, 0.69), true)


func show_combo(count: int) -> void:
	combo = count
	_combo_label.text = tr("JUICE_COMBO") % count
	_combo_label.modulate.a = 1.0
	_combo_label.show()
	_combo_left = 0.95 if _calm else 1.38


func cheer(tier: int) -> void:
	var count: int = [8, 18, 32, 54][tier - 1]
	if _calm:
		count = ceili(count * 0.32)
	_scatter(Vector2(187, 648), ceili(count * 0.5), 1.7)
	_scatter(Vector2(533, 648), floori(count * 0.5), 1.7)
	if tier == 4:
		_scatter(Vector2(360, 555), 5 if _calm else 18, 1.8)


func encore(tier: int) -> void:
	var count := 18 if tier == 4 else 8
	if _calm:
		count = ceili(count * 0.30)
	_scatter(Vector2(137, 455), count, 1.5)
	_scatter(Vector2(583, 455), count, 1.5)


func particle_count() -> int:
	return _parts.size()


func _scatter(center: Vector2, count: int, life: float) -> void:
	for index in count:
		var velocity := Vector2(randf_range(-145, 145), randf_range(-196, -48))
		_spawn(center + Vector2(randf_range(-30, 30), randf_range(-18, 18)), velocity,
				COLORS[index % COLORS.size()], life * randf_range(0.72, 1.14), false)


func _spawn(point: Vector2, velocity: Vector2, color: Color, life: float, spark: bool) -> void:
	if _parts.size() >= Rules.particle_cap(_calm):
		return
	var part := Particle.new()
	part.point = point
	part.velocity = velocity
	part.color = color
	part.total = life * (0.65 if _calm else 1.0)
	part.life = part.total
	part.angle = randf_range(0, TAU)
	part.spin = randf_range(-5, 5)
	part.spark = spark
	part.size = randf_range(3.2, 7.2) if spark else randf_range(4, 9)
	_parts.append(part)


func _process(delta: float) -> void:
	_since_flash += delta
	_punch_left = maxf(0.0, _punch_left - delta)
	var envelope := _punch_left / 0.18
	punch = Vector2(sin(envelope * TAU * 1.25) * 0.71, -sin(envelope * PI)) * envelope * Rules.punch_strength(_calm)
	if _combo_left > 0.0:
		_combo_left = maxf(0.0, _combo_left - delta)
		_combo_label.modulate.a = minf(1.0, _combo_left / 0.28)
		if _combo_left == 0.0:
			_combo_label.hide()
			combo = 0
	var was_drawing := not _parts.is_empty() or _pulse_left > 0.0
	_pulse_left = maxf(0.0, _pulse_left - delta)
	for index in range(_parts.size() - 1, -1, -1):
		var part := _parts[index]
		part.life -= delta
		if part.life <= 0.0:
			_parts.remove_at(index)
			continue
		part.velocity.y += (94.0 if part.spark else 162.0) * delta
		part.point += part.velocity * delta
		part.angle += part.spin * delta
	if was_drawing:
		queue_redraw()


func _draw() -> void:
	if _pulse_left > 0.0:
		var progress := 1.0 - _pulse_left / 0.20
		var opacity := (0.10 if _calm else 0.23) * (1.0 - progress)
		draw_arc(_flash_center, _flash_radius + 12.0 * progress, 0, TAU, 48, Color(GOLD, opacity), 3.0, true)
	for part in _parts:
		var color := Color(part.color, minf(1.0, part.life / minf(part.total, 0.3)))
		var axis := Vector2.from_angle(part.angle)
		if part.spark:
			var tail := part.velocity.normalized() * part.size * 1.65
			draw_line(part.point - tail, part.point, color, 2.1, true)
			draw_circle(part.point, 1.55, color)
		else:
			var half_axis := axis * (part.size * 0.5)
			var width := axis.orthogonal() * (part.size * 0.30)
			draw_colored_polygon(PackedVector2Array([
				part.point - half_axis - width, part.point + half_axis - width,
				part.point + half_axis + width, part.point - half_axis + width,
			]), color)
