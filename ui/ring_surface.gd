extends ColorRect

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const MAX_RINGS := 8
const TUBE := 17.0
const SURFACE := preload("res://ui/ring_surface.gdshader")

var _surface := ShaderMaterial.new()
var _rings := PackedVector4Array()
var _enamel := PackedColorArray()
var _frozen := PackedFloat32Array()
var _gaps := PackedVector4Array()
var _crossings := PackedVector4Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.shader = SURFACE
	_surface.set_shader_parameter("board_size", size)
	material = _surface
	_rings.resize(MAX_RINGS)
	_enamel.resize(MAX_RINGS)
	_frozen.resize(MAX_RINGS)
	_gaps.resize(MAX_RINGS * 2)
	_crossings.resize(28)


func paint(puzzle: Puzzle, shown: Array[float], ring_color: Callable) -> void:
	var total := mini(MAX_RINGS, puzzle.remaining.size())
	var visible: Array[int] = []
	visible.assign(puzzle.remaining)
	visible.sort()
	for first in total:
		var id := visible[first]
		var ring := puzzle.rings[id]
		var gap_count := mini(2, ring.gaps.size())
		_rings[first] = Vector4(ring.center.x, ring.center.y, ring.radius, gap_count)
		_enamel[first] = ring_color.call(id)
		_frozen[first] = float(ring.frozen)
		for slot in gap_count:
			var gap: Vector2 = ring.gaps[slot]
			var angle := gap.x + gap.y * 0.5 + shown[id] * Puzzle.STEP_ANGLE
			var trim := asin(minf(TUBE / ring.radius, 0.98))
			var half_span := minf(PI - 0.001, gap.y * 0.5 + trim)
			_gaps[first * 2 + slot] = Vector4(cos(angle), sin(angle), cos(half_span), sin(half_span))
		for second in range(first + 1, total):
			var crossing := Puzzle.crossing_points(ring, puzzle.rings[visible[second]])
			var a := crossing[0] if crossing.size() == 2 else Vector2(-10000, -10000)
			var b := crossing[1] if crossing.size() == 2 else a
			@warning_ignore("integer_division")
			var pair := first * (2 * MAX_RINGS - first - 1) / 2 + second - first - 1
			_crossings[pair] = Vector4(a.x, a.y, b.x, b.y)
	_surface.set_shader_parameter("ring_count", total)
	_surface.set_shader_parameter("rings", _rings)
	_surface.set_shader_parameter("enamel", _enamel)
	_surface.set_shader_parameter("frozen", _frozen)
	_surface.set_shader_parameter("gaps", _gaps)
	_surface.set_shader_parameter("crossings", _crossings)
