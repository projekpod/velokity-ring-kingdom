extends ColorRect

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Weave := preload("res://scripts/rings/ring_weave.gd")
const MAX_RINGS := Weave.MAX_RINGS
const SURFACE := preload("res://ui/ring_surface.gdshader")

var _surface := ShaderMaterial.new()
var _rings := PackedVector4Array()
var _enamel := PackedColorArray()
var _frozen := PackedFloat32Array()
var _gaps := PackedVector4Array()
var _order := PackedVector4Array()
var _visible: Array[int] = []
var _woven_puzzle: Puzzle
var _weave: Weave
var _steps := PackedInt32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.shader = SURFACE
	material = _surface
	_rings.resize(MAX_RINGS)
	_enamel.resize(MAX_RINGS)
	_frozen.resize(MAX_RINGS)
	_gaps.resize(MAX_RINGS * 2)
	_order.resize(Weave.PAIR_COUNT)


func paint(puzzle: Puzzle, shown: Array[float], ring_color: Callable) -> void:
	var update_order := puzzle != _woven_puzzle or _visible != puzzle.remaining
	if puzzle != _woven_puzzle:
		_woven_puzzle = puzzle
		_surface.set_shader_parameter("board_size", size * puzzle.board_scale)
		_weave = Weave.new(puzzle.rings)
	if update_order:
		_visible.assign(puzzle.remaining)
		_visible.sort()
		_steps.resize(_visible.size())
	var total := _visible.size()
	for first in total:
		var id := _visible[first]
		var ring := puzzle.rings[id]
		var gap_count := mini(2, ring.gaps.size())
		if _steps[first] != ring.step:
			_steps[first] = ring.step
			update_order = true
		_rings[first] = Vector4(ring.center.x, ring.center.y, ring.radius, gap_count)
		_enamel[first] = ring_color.call(id)
		_frozen[first] = float(ring.frozen)
		for slot in gap_count:
			_gaps[first * 2 + slot] = Weave.rounded_gap(ring.gaps[slot], ring.radius, shown[id])
	if update_order:
		for first in total:
			for second in range(first + 1, total):
				_order[Weave.pair_index(first, second)] = _weave.pair_plane(puzzle, _visible[first], _visible[second])
		_surface.set_shader_parameter("overlap_order", _order)
	_surface.set_shader_parameter("ring_count", total)
	_surface.set_shader_parameter("rings", _rings)
	_surface.set_shader_parameter("enamel", _enamel)
	_surface.set_shader_parameter("frozen", _frozen)
	_surface.set_shader_parameter("gaps", _gaps)
