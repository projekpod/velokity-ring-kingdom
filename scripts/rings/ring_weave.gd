extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const MAX_RINGS := 8
const PAIR_COUNT := 28
const TUBE := 17.0
# Include the shader's 0.85 px antialias fringe with a small numerical margin.
const EXTENT := TUBE + 0.86
const EPSILON := 0.001

var planes := PackedVector4Array()
var merged_crossings := 0
var overlap_triples := 0
var preferred_cycles := 0
var reversed_crossings := 0

var _split := 0
var _constraints: Array[Vector2i] = []


func _init(rings: Array[Puzzle.Ring]) -> void:
	planes.resize(PAIR_COUNT)
	for first in rings.size():
		for second in range(first + 1, rings.size()):
			var pair := pair_index(first, second)
			var a := rings[first]
			var b := rings[second]
			var axis := b.center - a.center
			var distance := axis.length()
			var inside := absf(a.radius - b.radius)
			var outside := a.radius + b.radius
			var crossing := inside < distance and distance < outside
			# The two lenses can meet only on the center axis. On that axis the
			# tube intervals meet within two extents of internal or external tangency.
			var separate := crossing and minf(distance - inside, outside - distance) > 2.0 * EXTENT
			if separate:
				var normal := axis.orthogonal() / distance
				planes[pair] = Vector4(normal.x, normal.y, -normal.dot(a.center), 0.0)
				_split |= 1 << pair
			else:
				planes[pair] = Vector4(0.0, 0.0, 1.0, 0.0)
				merged_crossings += int(crossing)
	_collect_constraints(rings)
	var reversed := _solve(0, 0)
	# An out-of-catalog layout may have no acyclic assignment with every
	# lens alternating. Its stable fallback is one common order everywhere.
	if reversed < 0:
		for first in rings.size():
			for second in range(first + 1, rings.size()):
				planes[pair_index(first, second)] = Vector4(0.0, 0.0, 1.0, 0.0)
		return
	for pair in PAIR_COUNT:
		if reversed & (1 << pair):
			planes[pair] = -planes[pair]
			reversed_crossings += int((_split & (1 << pair)) != 0)


static func pair_index(first: int, second: int) -> int:
	@warning_ignore("integer_division")
	return first * (2 * MAX_RINGS - first - 1) / 2 + second - first - 1


func over(first: int, second: int, point: Vector2) -> int:
	var lower := mini(first, second)
	var upper := maxi(first, second)
	return upper if _on_second_side(pair_index(lower, upper), point) else lower


func _on_second_side(pair: int, point: Vector2) -> bool:
	var plane := planes[pair]
	return Vector2(plane.x, plane.y).dot(point) + plane.z < 0.0


func _collect_constraints(rings: Array[Puzzle.Ring]) -> void:
	var boundaries: Array[Vector3] = []
	for ring in rings:
		for edge in [maxf(0.0, ring.radius - EXTENT), ring.radius + EXTENT]:
			boundaries.append(Vector3(ring.center.x, ring.center.y, edge))
	var seen := {}
	var triples := {}
	# Each component of three closed annuli has a boundary vertex, or an
	# entire boundary circle. Intersections and one point per circle cover both.
	for first in boundaries.size():
		var circle := boundaries[first]
		_add_constraints(Vector2(circle.x + circle.z, circle.y), rings, seen, triples)
		for second in range(first + 1, boundaries.size()):
			for point in _intersections(circle, boundaries[second]):
				_add_constraints(point, rings, seen, triples)
	overlap_triples = triples.size()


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


func _add_constraints(point: Vector2, rings: Array[Puzzle.Ring], seen: Dictionary, triples: Dictionary) -> void:
	var hits: Array[int] = []
	for index in rings.size():
		var ring := rings[index]
		if absf(point.distance_to(ring.center) - ring.radius) <= EXTENT + EPSILON:
			hits.append(index)
	if hits.size() < 3:
		return
	for first in hits.size() - 2:
		for second in range(first + 1, hits.size() - 1):
			for third in range(second + 1, hits.size()):
				var a := pair_index(hits[first], hits[second])
				var b := pair_index(hits[first], hits[third])
				var c := pair_index(hits[second], hits[third])
				var mask := (1 << a) | (1 << b) | (1 << c)
				var cycle := 1 << b
				for pair in [a, b, c]:
					if _on_second_side(pair, point):
						cycle ^= 1 << pair
				# Both directed cycles are forbidden. Store the two complementary
				# assignments as one mask/value entry.
				cycle = mini(cycle, mask ^ cycle)
				var constraint := Vector2i(mask, cycle)
				if not seen.has(constraint):
					_constraints.append(constraint)
					seen[constraint] = true
					preferred_cycles += int(cycle == 0)
				triples[mask] = true


func _solve(assigned: int, reversed: int) -> int:
	while true:
		var pending := 0
		var propagated := false
		for constraint in _constraints:
			var mask := constraint.x
			var mismatch := (reversed ^ constraint.y) & mask & assigned
			if mismatch != 0 and mismatch != (mask & assigned):
				continue  # Both cycles already have a differing bit.
			var unknown := mask & ~assigned
			if unknown == 0:
				return -1
			if (unknown & (unknown - 1)) == 0:
				var banned := constraint.y if mismatch == 0 else mask ^ constraint.y
				reversed |= unknown & ~banned
				assigned |= unknown
				propagated = true
			else:
				pending |= unknown
		if propagated:
			continue
		if pending == 0:
			return reversed
		# Prefer the existing first-crossing convention before choosing the
		# depth of merged lenses. Pair IDs supply a stable tie break.
		var choices := pending & _split
		if choices == 0:
			choices = pending
		var bit := choices & -choices
		var keep := _solve(assigned | bit, reversed)
		return keep if keep >= 0 else _solve(assigned | bit, reversed | bit)
	return -1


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
