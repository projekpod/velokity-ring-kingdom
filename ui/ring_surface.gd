extends ColorRect

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Weave := preload("res://scripts/rings/ring_weave.gd")
const MAX_RINGS := Weave.MAX_RINGS
const SURFACE := preload("res://ui/ring_surface.gdshader")

class GapGuide:
	var ring: int
	var neighbor: int
	var point: Vector2

	func _init(owner: int, other: int, crossing: Vector2) -> void:
		ring = owner
		neighbor = other
		point = crossing


var gap_guides: Array[GapGuide] = []

var _surface := ShaderMaterial.new()
var _rings := PackedVector4Array()
var _enamel := PackedColorArray()
var _frozen := PackedFloat32Array()
var _gaps := PackedVector4Array()
var _order := PackedVector4Array()
var _visible: Array[int] = []
var _woven_puzzle: Puzzle
var _weave: Weave
var _crossings: Dictionary[Vector2i, PackedVector2Array] = {}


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
	if puzzle != _woven_puzzle:
		_woven_puzzle = puzzle
		_surface.set_shader_parameter("board_size", size * puzzle.board_scale)
		_weave = Weave.new(puzzle.rings)
		_visible.clear()
		_crossings.clear()
		for first in puzzle.rings.size():
			for second in range(first + 1, puzzle.rings.size()):
				var points := Puzzle.crossing_points(puzzle.rings[first], puzzle.rings[second])
				if not points.is_empty():
					_crossings[Vector2i(first, second)] = points
	if _visible != puzzle.remaining:
		_visible.assign(puzzle.remaining)
		_visible.sort()
		for first in _visible.size():
			for second in range(first + 1, _visible.size()):
				var original := Weave.pair_index(_visible[first], _visible[second])
				_order[Weave.pair_index(first, second)] = _weave.planes[original]
		_surface.set_shader_parameter("overlap_order", _order)
	var total := _visible.size()
	for first in total:
		var id := _visible[first]
		var ring := puzzle.rings[id]
		var gap_count := mini(2, ring.gaps.size())
		_rings[first] = Vector4(ring.center.x, ring.center.y, ring.radius, gap_count)
		_enamel[first] = ring_color.call(id)
		_frozen[first] = float(ring.frozen)
		for slot in gap_count:
			_gaps[first * 2 + slot] = Weave.rounded_gap(ring.gaps[slot], ring.radius, shown[id])
	_update_gap_guides(puzzle)
	_surface.set_shader_parameter("ring_count", total)
	_surface.set_shader_parameter("rings", _rings)
	_surface.set_shader_parameter("enamel", _enamel)
	_surface.set_shader_parameter("frozen", _frozen)
	_surface.set_shader_parameter("gaps", _gaps)


func _update_gap_guides(puzzle: Puzzle) -> void:
	gap_guides.clear()
	for first in _visible.size():
		var a := _visible[first]
		var a_caps := _caps(first)
		for second in range(first + 1, _visible.size()):
			var b := _visible[second]
			var pair := Vector2i(a, b)
			if not _crossings.has(pair):
				continue
			var b_caps := _caps(second)
			for point in _crossings[pair]:
				if Weave.tube_edge(point, puzzle.rings[a], a_caps) >= Weave.EDGE:
					gap_guides.append(GapGuide.new(a, b, point))
				if Weave.tube_edge(point, puzzle.rings[b], b_caps) >= Weave.EDGE:
					gap_guides.append(GapGuide.new(b, a, point))


func _caps(slot: int) -> PackedVector4Array:
	return _gaps.slice(2 * slot, 2 * slot + int(_rings[slot].w))
