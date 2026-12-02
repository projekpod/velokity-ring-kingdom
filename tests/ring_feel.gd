extends RefCounted

const Motion := preload("res://scripts/rings/ring_motion.gd")
const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")


static func run(check: Callable, tree: SceneTree) -> void:
	var scrape: AudioStreamWAV = load("res://audio/ring_scrape.wav")
	check.call(scrape != null and scrape.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Drag scrape loops seamlessly")
	for cue in ["ring_turn", "ring_tick"]:
		var stream: AudioStreamWAV = load("res://audio/%s.wav" % cue)
		check.call(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % cue)
	check.call(Motion.STEP_COUNT == Puzzle.STEP_COUNT, "Animation and rules share 12 steps")
	check.call(is_equal_approx(Motion.wrap_steps(11.0), -1.0), "Ring animation takes the short way across step 0")
	check.call(is_equal_approx(Motion.wrap_steps(-7.0), 5.0), "Ring animation wraps backwards turns")
	check.call(is_equal_approx(Motion.wrap_steps(0.4), 0.4), "Ring animation keeps small offsets")

	# A committed step glides: visibly slow at first, settled within half a second, tiny bounce.
	var state := Vector2.ZERO
	var peak := 0.0
	var at_100ms := 0.0
	for frame in 30:
		state = Motion.spring(state.x, state.y, 1.0, 14.0, 0.78, 1.0 / 60.0)
		peak = maxf(peak, state.x)
		if frame == 5:
			at_100ms = state.x
	check.call(at_100ms > 0.15 and at_100ms < 0.75, "Ring is mid-slide 0.1 s after a detent")
	check.call(absf(state.x - 1.0) < 0.02, "Ring settles within 0.5 s")
	check.call(peak < 1.05, "Detent bounce stays small")
	var long_frame := Motion.spring(0.0, 0.0, 1.0, 30.0, 0.78, 0.5)
	check.call(is_finite(long_frame.x) and absf(long_frame.x - 1.0) < 0.05, "A long frame stays stable")


	_test_gestures(check, tree)


static func _test_gestures(check: Callable, tree: SceneTree) -> void:
	var game: Control = load("res://scenes/ring_game.tscn").instantiate()
	tree.root.add_child(game)
	var puzzle: Puzzle = game._puzzle
	var ring := puzzle.rings[1]
	var center: Vector2 = game._ring_center(1)
	var radius: float = ring.radius / puzzle.board_scale * game._stage_scale
	var initial := ring.step
	var moves := puzzle.moves_left
	var touch := InputEventScreenTouch.new()
	touch.position = center + Vector2.RIGHT * radius
	touch.pressed = true
	game._gui_input(touch)
	check.call(game._pressed_ring == 1, "The test presses the red ring")
	touch.pressed = false
	game._gui_input(touch)
	check.call(ring.step == initial and puzzle.moves_left == moves and game._attempt.moves_used == 0,
		"Tapping a ring changes neither its angle nor its move count")

	for detents in [0.83, 1.0, -1.08]:
		touch.pressed = true
		game._gui_input(touch)
		var drag := InputEventScreenDrag.new()
		drag.position = center + Vector2.from_angle(detents * Puzzle.STEP_ANGLE) * radius
		game._gui_input(drag)
		var release := InputEventScreenTouch.new()
		release.position = drag.position
		game._gui_input(release)
		if detents == 0.83:
			check.call(ring.step == initial and puzzle.moves_left == moves,
				"A drag just short of one detent costs no move")
		elif detents > 0:
			check.call(ring.step == posmod(initial + 1, 12) and puzzle.moves_left == moves - 1,
				"A complete clockwise detent turns once")
		else:
			check.call(ring.step == initial and puzzle.moves_left == moves - 2,
				"A complete counterclockwise detent turns back and costs one move")
	game.free()
