extends RefCounted

const GLANCE_INTERVAL := 4.0
const REACTION_TIME := 1.2
const FLASH_INTERVAL := 0.35
const SKIP_AFTER := 1.0
const WIN_POSES := [&"proud", &"cheer", &"cheer", &"celebrate"]
const WIN_LENGTHS := [1.2, 1.55, 2.25, 2.85]
const TAP_POSES := [&"thinking", &"laughing", &"sleepy"]


static func turn_pose(moves_left: int, since_glance: float, glance: bool) -> StringName:
	if moves_left <= 2:
		return &"panic"
	return &"thinking" if since_glance >= GLANCE_INTERVAL and glance else &"idle"


static func idle_pose(inactive_for: float) -> StringName:
	if inactive_for > 15.0:
		return &"sleepy"
	return &"thinking" if inactive_for > 6.0 else &"idle"


static func pop_pose(combo: int) -> StringName:
	return &"surprised" if combo >= 2 else &"happy"


static func loss_pose() -> StringName:
	return &"sad"


static func win_tier(moves_left: int, moves_used: int, optimum: int, used_booster: bool, streak: int) -> int:
	if moves_left == 0:
		return 1
	if moves_used == optimum:
		return 4 if not used_booster and streak >= 3 else 3
	return 2


static func win_pose(tier: int) -> StringName:
	return WIN_POSES[tier - 1]


static func win_length(tier: int, calm: bool) -> float:
	return WIN_LENGTHS[tier - 1] * (0.62 if calm else 1.0)


static func can_skip(length: float, elapsed: float) -> bool:
	return length >= 2.0 and elapsed >= SKIP_AFTER and elapsed < length


static func blocks_exit(length: float, elapsed: float) -> bool:
	return length >= 2.0 and elapsed < SKIP_AFTER


static func particle_cap(calm: bool) -> int:
	return 24 if calm else 96


static func pop_particles(calm: bool) -> Vector2i:
	return Vector2i(7, 2) if calm else Vector2i(16, 5)


static func punch_strength(calm: bool) -> float:
	return 0.0 if calm else 7.0


static func permits_vibration(calm: bool, enabled: bool) -> bool:
	return enabled and not calm


static func permits_flash(since_last: float) -> bool:
	return since_last >= FLASH_INTERVAL
