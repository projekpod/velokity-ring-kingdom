extends RefCounted

const Rules := preload("res://scripts/juice/juice_rules.gd")
const Actor := preload("res://ui/king_actor.gd")
const Juice := preload("res://ui/board_juice.gd")


static func run(check: Callable, tree: SceneTree) -> void:
	check.call(Rules.turn_pose(3, 3.99, true) == &"idle" and Rules.turn_pose(3, 4.0, true) == &"thinking"
			and Rules.turn_pose(3, 8.0, false) == &"idle", "Turn glances respect the four-second cooldown")
	check.call(Rules.turn_pose(2, 0.0, false) == &"panic" and Rules.turn_pose(0, 8.0, true) == &"panic",
			"Two or fewer moves take priority over a turn glance")
	check.call(Rules.idle_pose(6.0) == &"idle" and Rules.idle_pose(6.1) == &"thinking"
			and Rules.idle_pose(15.0) == &"thinking" and Rules.idle_pose(15.1) == &"sleepy",
			"Idle thresholds advance from thinking to sleepy")
	check.call(Rules.pop_pose(1) == &"happy" and Rules.pop_pose(2) == &"surprised"
			and Rules.loss_pose() == &"sad" and Rules.TAP_POSES == [&"thinking", &"laughing", &"sleepy"],
			"Pop, cascade, loss and tap use their intended poses")
	check.call(Rules.win_tier(0, 5, 2, false, 3) == 1 and Rules.win_tier(0, 2, 2, false, 3) == 1,
			"Last-move wins take tier one, including an optimum tie")
	check.call(Rules.win_tier(1, 4, 3, false, 5) == 2 and Rules.win_tier(1, 3, 3, false, 2) == 3,
			"Moves left and optimum wins distinguish tiers two and three")
	check.call(Rules.win_tier(1, 3, 3, false, 3) == 4 and Rules.win_tier(1, 3, 3, true, 9) == 3,
			"Only unboosted optimum wins with a streak of three reach tier four")
	check.call(Rules.win_pose(1) == &"proud" and Rules.win_pose(2) == &"cheer"
			and Rules.win_pose(3) == &"cheer" and Rules.win_pose(4) == &"celebrate", "Win poses follow their tiers")

	var length := Rules.win_length(4, false)
	check.call(length >= 2.0 and Rules.blocks_exit(length, 0.99) and not Rules.can_skip(length, 0.99)
			and Rules.can_skip(length, 1.0) and not Rules.blocks_exit(length, 1.0)
			and not Rules.can_skip(length, length), "Long celebrations can be skipped starting after one second")
	check.call(Rules.win_length(4, true) < length and not Rules.blocks_exit(Rules.win_length(4, true), 0.0)
			and Rules.pop_particles(true).length() < Rules.pop_particles(false).length(),
			"Calm Mode shortens celebrations and reduces each pop burst")
	check.call(not Rules.permits_vibration(true, true) and not Rules.permits_vibration(false, false)
			and Rules.permits_vibration(false, true), "Calm Mode and the vibration setting suppress vibration")
	check.call(not Rules.permits_flash(0.34) and Rules.permits_flash(0.35) and Rules.FLASH_INTERVAL * 3 > 1.0,
			"Accent cadence allows at most three flashes within a second")

	var save := tree.root.get_node("Save")
	var previous: bool = save.data.settings.calm_mode
	save.data.settings.calm_mode = false
	var king := Actor.new()
	tree.root.add_child(king)
	king.set_process(false)
	king.on_pop(2, 0)
	check.call(king.pose == &"surprised" and king.combo_showing(), "The actor starts a cascade with surprise")
	king._process(0.70)
	check.call(king.pose == &"laughing" and king.combo_showing(), "The actor follows surprise with laughter")
	king._process(0.85)
	check.call(king.pose == &"idle" and not king.combo_showing(), "The actor returns to idle after the cascade")
	king.react(&"sad")
	king._process(1.21)
	check.call(king.pose == &"idle", "A normal reaction expires after 1.2 seconds")
	king.free()
	_check_particles(check, tree, false)
	_check_performance_budget(check, tree)
	save.data.settings.calm_mode = true
	_check_particles(check, tree, true)
	save.data.settings.calm_mode = previous


static func _check_particles(check: Callable, tree: SceneTree, calm: bool) -> void:
	var juice := Juice.new()
	tree.root.add_child(juice)
	juice.set_process(false)
	for index in 12:
		juice.pop_ring(Vector2.ZERO, 75.0, 0.0, TAU)
	juice._process(0.04)
	check.call(juice.particle_count() == Rules.particle_cap(calm), "CPU particle cap applies to a burst")
	check.call(juice.punch.is_zero_approx() == calm, "Only normal mode punches the screen")
	juice.free()


static func _check_performance_budget(check: Callable, tree: SceneTree) -> void:
	var juice := Juice.new()
	tree.root.add_child(juice)
	juice.set_process(false)
	juice._process(1.0)
	for frame in 60:
		juice._process(1.0 / 60)
	check.call(not juice._under_pressure, "A single stalled frame keeps full effects")
	for frame in 34:
		juice.pop_ring(Vector2.ZERO, 75.0, 0.0, TAU)
		juice._process(1.0 / 30)
	check.call(juice._under_pressure and juice.particle_count() <= Rules.particle_cap(true)
			and juice.punch.is_zero_approx(), "Sustained low FPS trims live particles and suppresses punch")
	for frame in 100:
		juice._process(1.0 / 50)
	check.call(juice._under_pressure, "Middling FPS does not toggle effects back on")
	for frame in 242:
		juice._process(1.0 / 60)
	check.call(not juice._under_pressure, "Stable FPS restores full effects")
	juice.free()
