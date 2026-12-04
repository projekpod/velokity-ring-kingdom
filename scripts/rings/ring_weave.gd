extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const MAX_RINGS := 8
const PAIR_COUNT := 28
const TUBE := 17.0
# Include the shader's 0.85 px antialias fringe with a small numerical margin.
const EXTENT := TUBE + 0.86
const VISIBLE_MARGIN := 5.0
const EDGE := 0.85
const EPSILON := 0.001

var planes := PackedVector4Array()
var uses_fallback := false


func _init(rings: Array[Puzzle.Ring]) -> void:
	planes.resize(PAIR_COUNT)
	for first in rings.size():
		for second in range(first + 1, rings.size()):
			var a := rings[first]
			var b := rings[second]
			var axis := b.center - a.center
			var distance := axis.length()
			if distance <= EPSILON or absf(lens_clearance(a, b)) <= 2.0 * EXTENT:
				_use_fallback()
				return
			var normal := axis.orthogonal() / distance
			planes[pair_index(first, second)] = Vector4(normal.x, normal.y, -normal.dot(a.center), 0.0)
	if _has_cycle(rings):
		_use_fallback()


static func lens_clearance(a: Puzzle.Ring, b: Puzzle.Ring) -> float:
	var distance := a.center.distance_to(b.center)
	# Lenses can meet only on the center axis, where the annuli span two extents.
	return minf(distance - absf(a.radius - b.radius), a.radius + b.radius - distance)


func _use_fallback() -> void:
	# Keep authoring and other out-of-catalog boards drawable with a total order.
	uses_fallback = true
	planes.fill(Vector4(0.0, 0.0, 1.0, 0.0))


static func pair_index(first: int, second: int) -> int:
	@warning_ignore("integer_division")
	return first * (2 * MAX_RINGS - first - 1) / 2 + second - first - 1


func pair_plane(puzzle: Puzzle, first: int, second: int) -> Vector4:
	if not uses_fallback:
		# If either tube is absent at both crossings, both directions are free.
		var first_free := puzzle.frees(first, second)
		var second_free := puzzle.frees(second, first)
		if first_free != second_free:
			return Vector4(0.0, 0.0, 1.0 if first_free else -1.0, 0.0)
	return planes[pair_index(first, second)]


func over(first: int, second: int, point: Vector2) -> int:
	var lower := mini(first, second)
	var upper := maxi(first, second)
	return upper if _on_second_side(pair_index(lower, upper), point) else lower


func _on_second_side(pair: int, point: Vector2) -> bool:
	var plane := planes[pair]
	return Vector2(plane.x, plane.y).dot(point) + plane.z < 0.0


func _has_cycle(rings: Array[Puzzle.Ring]) -> bool:
	var boundaries: Array[Vector3] = []
	for ring in rings:
		for edge in [maxf(0.0, ring.radius - EXTENT), ring.radius + EXTENT]:
			boundaries.append(Vector3(ring.center.x, ring.center.y, edge))
	# Each component of three closed annuli has a boundary vertex, or an
	# entire boundary circle. Intersections and one point per circle cover both.
	for first in boundaries.size():
		var circle := boundaries[first]
		if _cyclic_at(Vector2(circle.x + circle.z, circle.y), rings):
			return true
		for second in range(first + 1, boundaries.size()):
			for point in _intersections(circle, boundaries[second]):
				if _cyclic_at(point, rings):
					return true
	return false


static func _intersections(a: Vector3, b: Vector3) -> PackedVector2Array:
	var first := Vector2(a.x, a.y)
	var offset := Vector2(b.x, b.y) - first
	var distance := offset.length()
	if distance <= EPSILON or distance < absf(a.z - b.z) - EPSILON or distance > a.z + b.z + EPSILON:
		return []
	var axis := offset / distance
	var along := (a.z * a.z - b.z * b.z + distance * distance) / (2.0 * distance)
	var midpoint := first + axis * along
	var half_chord := axis.orthogonal() * sqrt(maxf(0.0, a.z * a.z - along * along))
	return [midpoint + half_chord, midpoint - half_chord]


func _cyclic_at(point: Vector2, rings: Array[Puzzle.Ring]) -> bool:
	var hits: Array[int] = []
	for index in rings.size():
		var ring := rings[index]
		if absf(point.distance_to(ring.center) - ring.radius) <= EXTENT + EPSILON:
			hits.append(index)
	for first in hits.size() - 2:
		for second in range(first + 1, hits.size() - 1):
			for third in range(second + 1, hits.size()):
				var a := hits[first]
				var b := hits[second]
				var c := hits[third]
				var first_side := _on_second_side(pair_index(a, b), point)
				if first_side == _on_second_side(pair_index(b, c), point) \
						and first_side != _on_second_side(pair_index(a, c), point):
					return true
	return false


static func rounded_gap(gap: Vector2, radius: float, shown: float) -> Vector4:
	var angle := gap.x + gap.y * 0.5 + shown * Puzzle.STEP_ANGLE
	var trim := asin(minf(TUBE / radius, 0.98))
	var half_span := minf(PI - 0.001, gap.y * 0.5 + trim)
	return Vector4(cos(angle), sin(angle), cos(half_span), sin(half_span))


static func tube_edge(point: Vector2, ring: Puzzle.Ring, gaps: PackedVector4Array) -> float:
	var local := point - ring.center
	var distance := local.length()
	if absf(distance - ring.radius) > EXTENT:
		return absf(distance - ring.radius) - TUBE
	var direction := local / maxf(distance, 0.001)
	for gap in gaps:
		var axis := Vector2(gap.x, gap.y)
		if direction.dot(axis) > gap.z:
			var tangent := axis.orthogonal()
			var side := 1.0 if direction.dot(tangent) >= 0.0 else -1.0
			return (local - (axis * gap.z + tangent * gap.w * side) * ring.radius).length() - TUBE
	return absf(distance - ring.radius) - TUBE
