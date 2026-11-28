extends RefCounted

const TAP_SLOP := 12.0
const WHEEL_STEP := 104.0
const DECELERATION := 2300.0
const MAX_SPEED := 1900.0

var offset := 0.0
var limit := 0.0
var velocity := 0.0
var dragging := false
var _start := Vector2.ZERO
var _last := Vector2.ZERO


func jump(value: float) -> void:
	offset = clampf(value, 0.0, limit)


func begin(point: Vector2) -> void:
	_start = point
	_last = point
	dragging = false
	velocity = 0.0


func move(point: Vector2, seconds: float) -> void:
	if not dragging:
		if point.distance_to(_start) < TAP_SLOP:
			return
		dragging = true
	var distance := _last.y - point.y
	jump(offset + distance)
	_last = point
	velocity = clampf(distance / maxf(seconds, 1.0 / 90.0), -MAX_SPEED, MAX_SPEED)


func finish(point: Vector2, since_move: float) -> bool:
	var tap := not dragging and point.distance_to(_start) < TAP_SLOP
	if tap or since_move > 0.16:
		velocity = 0.0
	return tap


func wheel(direction: float) -> void:
	velocity = 0.0
	jump(offset + WHEEL_STEP * direction)


func coast(delta: float) -> void:
	if is_zero_approx(velocity):
		return
	var before := offset
	jump(offset + velocity * delta)
	velocity = 0.0 if offset == before else move_toward(velocity, 0.0, DECELERATION * delta)
