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
	var chain: Array[int] = []
	var frozen := false
	var lock := -1
	var unsealed := false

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
var board_scale: float
var moves_left: int
var status: Status

var _crossings: Array[Dictionary] = []


func _init(initial_rings: Array[Ring], links: Array[Vector2i], move_limit: int, layout_scale := 1.0) -> void:
	rings = initial_rings
	gear_links = links
	board_scale = layout_scale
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


# A crossing cannot hold either ring if one ring has no tube at either point.
func frees(ring_id: int, neighbor_id: int) -> bool:
	if not _crossings[ring_id].has(neighbor_id):
		return false
	var angles: Vector2 = _crossings[ring_id][neighbor_id]
	var ring := rings[ring_id]
	if ring.covers(angles.x) or ring.covers(angles.y):
		return true
	var neighbor := rings[neighbor_id]
	var other: Vector2 = _crossings[neighbor_id][ring_id]
	return neighbor.covers(other.x) and neighbor.covers(other.y)


func is_free(ring_id: int) -> bool:
	if ring_id not in remaining:
		return false
	var ring := rings[ring_id]
	if ring.frozen or is_locked(ring_id):
		return false
	for required in ring.chain:
		if required in remaining:
			return false
	for neighbor: int in _crossings[ring_id]:
		if neighbor in remaining and not frees(ring_id, neighbor):
			return false
	return true


func is_locked(ring_id: int) -> bool:
	var ring := rings[ring_id]
	return not ring.unsealed and ring.lock in remaining


func can_rotate(ring_id: int) -> bool:
	return ring_id in remaining and not rings[ring_id].frozen and not is_locked(ring_id)


func turn(ring_id: int, direction: int) -> bool:
	if status != Status.PLAYING or ring_id not in remaining or absi(direction) != 1 or is_locked(ring_id):
		return false
	if rings[ring_id].frozen:
		rings[ring_id].frozen = false
	else:
		_rotate(ring_id, direction)
		for link in gear_links:
			if link.x == ring_id and can_rotate(link.y):
				_rotate(link.y, -direction)
			elif link.y == ring_id and can_rotate(link.x):
				_rotate(link.x, -direction)
	moves_left -= 1
	_find_pending()
	return true


func _rotate(ring_id: int, direction: int) -> void:
	rings[ring_id].step = posmod(rings[ring_id].step + direction, STEP_COUNT)


func snapshot() -> Dictionary:
	var steps := PackedInt32Array()
	var frozen := PackedByteArray()
	var unsealed := PackedByteArray()
	for ring in rings:
		steps.append(ring.step)
		frozen.append(int(ring.frozen))
		unsealed.append(int(ring.unsealed))
	return {"steps": steps, "frozen": frozen, "unsealed": unsealed,
		"remaining": remaining.duplicate(), "moves_left": moves_left}


func restore(previous: Dictionary) -> void:
	for ring_id in rings.size():
		rings[ring_id].step = previous.steps[ring_id]
		rings[ring_id].frozen = bool(previous.frozen[ring_id])
		rings[ring_id].unsealed = bool(previous.unsealed[ring_id])
	remaining.assign(previous.remaining)
	moves_left = previous.moves_left
	_find_pending()


func add_moves(amount: int) -> void:
	moves_left += amount
	_find_pending()


func key_offset(ring_id: int) -> int:
	if status != Status.PLAYING or ring_id not in remaining:
		return 0
	var ring := rings[ring_id]
	var original := ring.step
	for distance in range(1, ceili(STEP_COUNT * 0.5) + 1):
		for direction in [1, -1]:
			ring.step = posmod(original + distance * direction, STEP_COUNT)
			if is_free(ring_id):
				ring.step = original
				return distance * direction
	ring.step = original
	return 0


func can_use_key(ring_id: int) -> bool:
	return status == Status.PLAYING and ring_id in remaining and (
		rings[ring_id].frozen or is_locked(ring_id) or key_offset(ring_id) != 0)


func align_key(ring_id: int) -> bool:
	if status != Status.PLAYING or ring_id not in remaining:
		return false
	if rings[ring_id].frozen or is_locked(ring_id):
		rings[ring_id].frozen = false
		if is_locked(ring_id):
			rings[ring_id].unsealed = true
		_find_pending()
		return true
	var offset := key_offset(ring_id)
	if offset == 0:
		return false
	# A key unlocks the chosen ring directly, independently of its gears.
	_rotate(ring_id, offset)
	_find_pending()
	return true


func break_ring(ring_id: int) -> bool:
	if status != Status.PLAYING or ring_id not in remaining:
		return false
	# Keep the broken ring visible until the normal release animation ends.
	pending.assign([ring_id])
	status = Status.RESOLVING
	return true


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
