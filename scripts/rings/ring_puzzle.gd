extends RefCounted

const STEP_COUNT := 12
const STEP_ANGLE := TAU / STEP_COUNT

enum Status { PLAYING, RESOLVING, WON, LOST }


class Ring:
	var center: Vector2
	var radius: float
	# Each arc stores its starting angle and sweep in radians at rotation zero.
	var gaps: Array[Vector2]
	var step: int

	func _init(at: Vector2, ring_radius: float, gap_arcs: Array[Vector2], initial_step := 0) -> void:
		center = at
		radius = ring_radius
		gaps = gap_arcs
		step = posmod(initial_step, STEP_COUNT)

	func covers(angle: float) -> bool:
		for gap in gaps:
			var middle := gap.x + gap.y / 2.0 + step * STEP_ANGLE
			if absf(angle_difference(middle, angle)) <= gap.y / 2.0 + 0.000001:
				return true
		return false


var rings: Array[Ring]
var gear_links: Array[Vector2i]
var remaining: Array[int] = []
var pending: Array[int] = []
var moves_left: int
var status: Status

var _crossings: Array[Dictionary] = []


func _init(initial_rings: Array[Ring], links: Array[Vector2i], move_limit: int) -> void:
	rings = initial_rings
	gear_links = links
	moves_left = move_limit
	for ring_id in rings.size():
		remaining.append(ring_id)
		_crossings.append({})
	for first in rings.size():
		for second in range(first + 1, rings.size()):
			var points := crossing_points(rings[first], rings[second])
			if not points.is_empty():
				_crossings[first][second] = _angles_at(rings[first], points)
				_crossings[second][first] = _angles_at(rings[second], points)
	_find_pending()


static func crossing_points(first: Ring, second: Ring) -> PackedVector2Array:
	var offset := second.center - first.center
	var distance := offset.length()
	if distance <= absf(first.radius - second.radius) or distance >= first.radius + second.radius:
		return []
	var direction := offset / distance
	var along := (first.radius ** 2 - second.radius ** 2 + distance ** 2) / (2.0 * distance)
	var midpoint := first.center + direction * along
	var normal := direction.orthogonal() * sqrt(maxf(0.0, first.radius ** 2 - along ** 2))
	return [midpoint + normal, midpoint - normal]


static func _angles_at(ring: Ring, points: PackedVector2Array) -> Vector2:
	return Vector2((points[0] - ring.center).angle(), (points[1] - ring.center).angle())


func is_free(ring_id: int) -> bool:
	if ring_id not in remaining:
		return false
	var ring := rings[ring_id]
	for neighbor: int in _crossings[ring_id]:
		if neighbor in remaining:
			var angles: Vector2 = _crossings[ring_id][neighbor]
			if not (ring.covers(angles.x) or ring.covers(angles.y)):
				return false
	return true


func turn(ring_id: int, direction: int) -> bool:
	if status != Status.PLAYING or ring_id not in remaining or absi(direction) != 1:
		return false
	_rotate(ring_id, direction)
	for link in gear_links:
		if link.x == ring_id and link.y in remaining:
			_rotate(link.y, -direction)
		elif link.y == ring_id and link.x in remaining:
			_rotate(link.x, -direction)
	moves_left -= 1
	_find_pending()
	return true


func _rotate(ring_id: int, direction: int) -> void:
	rings[ring_id].step = posmod(rings[ring_id].step + direction, STEP_COUNT)


func pop_wave() -> void:
	if status != Status.RESOLVING:
		return
	for ring_id in pending:
		remaining.erase(ring_id)
	_find_pending()


func _find_pending() -> void:
	pending.clear()
	for ring_id in remaining:
		if is_free(ring_id):
			pending.append(ring_id)
	if not pending.is_empty():
		status = Status.RESOLVING
	elif remaining.is_empty():
		status = Status.WON
	elif moves_left == 0:
		status = Status.LOST
	else:
		status = Status.PLAYING
