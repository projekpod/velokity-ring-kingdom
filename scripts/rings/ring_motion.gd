extends RefCounted
## Drawn ring angles glide to their logical step on a damped spring, so a turn
## reads as a pipe sliding in its groove instead of a jump. Pure helpers.

const STEP_COUNT := 12
const MAX_SUBSTEP := 0.008


## Shortest signed distance in steps, in [-6, 6).
static func wrap_steps(steps: float) -> float:
	return fposmod(steps + STEP_COUNT / 2.0, STEP_COUNT) - STEP_COUNT / 2.0


## Advances one spring. Returns Vector2(position, velocity) in steps.
static func spring(shown: float, speed: float, target: float, omega: float, damping: float, delta: float) -> Vector2:
	var substeps := maxi(1, ceili(delta / MAX_SUBSTEP))
	var h := delta / substeps
	for _i in substeps:
		speed += (omega * omega * (target - shown) - 2.0 * damping * omega * speed) * h
		shown += speed * h
	return Vector2(shown, speed)
