extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Catalog := preload("res://scripts/rings/level_catalog.gd")
const FIXTURE_MOVE_LIMIT := 3


static func run(check: Callable) -> void:
	_test_crossings(check)
	_test_gaps(check)
	_test_gears(check)
	_test_outcomes(check)
	_test_catalog(check)


static func _test_crossings(check: Callable) -> void:
	var first := Puzzle.Ring.new(Vector2.ZERO, 5, [])
	var second := Puzzle.Ring.new(Vector2(6, 0), 5, [])
	var points := Puzzle.crossing_points(first, second)
	check.call(points.size() == 2, "Intersecting circles have two crossing points")
	for point in points:
		check.call(is_equal_approx(point.x, 3) and is_equal_approx(absf(point.y), 4), "Crossing hits both circles")
	second.radius = 3
	points = Puzzle.crossing_points(first, second)
	check.call(points.size() == 2 and is_equal_approx(points[0].length(), 5)
			and is_equal_approx(points[0].distance_to(second.center), 3), "Unequal radii intersect correctly")
	for offset in [0, 1, 2, 8, 10]:
		second.center.x = offset
		check.call(Puzzle.crossing_points(first, second).is_empty(), "No two crossings at distance %d" % offset)


static func _test_gaps(check: Callable) -> void:
	var middle := Puzzle.Ring.new(Vector2.ZERO, 5, [Vector2(deg_to_rad(45), deg_to_rad(10))])
	var left := Puzzle.Ring.new(Vector2(-6, 0), 5, [])
	var right := Puzzle.Ring.new(Vector2(6, 0), 5, [])
	var puzzle := Puzzle.new([middle, left, right], [], 2)
	check.call(not puzzle.is_free(0), "A gap at a single neighbor cannot release a ring with two neighbors")
	middle.gaps.append(Vector2(deg_to_rad(120), deg_to_rad(12)))
	check.call(puzzle.is_free(0), "One crossing per neighbor is sufficient even when using separate gaps")
	var wrap := Puzzle.Ring.new(Vector2.ZERO, 5, [Vector2(deg_to_rad(350), deg_to_rad(20))])
	check.call(wrap.covers(0) and wrap.covers(deg_to_rad(350)) and wrap.covers(deg_to_rad(10))
			and not wrap.covers(deg_to_rad(12)), "Wrapped gap includes both arc endpoints")
	wrap.step = 1
	check.call(wrap.covers(deg_to_rad(30)) and not wrap.covers(0), "Gaps follow 30-degree ring steps")


static func _test_gears(check: Callable) -> void:
	var rings: Array[Puzzle.Ring] = [
		Puzzle.Ring.new(Vector2.ZERO, 5, [], 11),
		Puzzle.Ring.new(Vector2(6, 0), 5, []),
		Puzzle.Ring.new(Vector2(12, 0), 5, []),
		Puzzle.Ring.new(Vector2(6, 6), 5, []),
	]
	var puzzle := Puzzle.new(rings, [Vector2i(0, 1), Vector2i(1, 2), Vector2i(0, 3)], 3)
	check.call(not puzzle.turn(-1, 1) and not puzzle.turn(0, 2) and puzzle.moves_left == 3,
			"Invalid turns spend no moves")
	check.call(puzzle.turn(0, 1) and rings[0].step == 0 and rings[1].step == 11 and rings[3].step == 11,
			"Clockwise turn wraps and turns each directly linked gear counterclockwise")
	check.call(rings[2].step == 0 and puzzle.moves_left == 2, "Links affect direct neighbors and cost one move")
	check.call(puzzle.turn(1, -1) and rings[1].step == 10 and rings[0].step == 1 and rings[2].step == 1,
			"Turning either end of a gear link drives its partner in the opposite direction")


static func _test_outcomes(check: Callable) -> void:
	var puzzle := _cascade_fixture()
	check.call(puzzle.status == Puzzle.Status.PLAYING and puzzle.pending.is_empty(), "Cascade fixture starts with four locked rings")
	check.call(puzzle.turn(0, 1) and puzzle.pending == [0, 1] and puzzle.remaining.size() == 4,
			"Free rings share a pending wave before disappearing")
	check.call(not puzzle.turn(2, 1) and puzzle.moves_left == 2, "Turns are blocked while a wave is pending")
	puzzle.pop_wave()
	check.call(puzzle.remaining == [2, 3] and not puzzle.turn(0, 1), "Popped rings cannot be turned")
	check.call(puzzle.turn(3, 1) and puzzle.turn(3, 1) and puzzle.moves_left == 0 and puzzle.pending == [3],
			"Last move can start a release instead of losing immediately")
	puzzle.pop_wave()
	check.call(puzzle.pending == [2] and puzzle.status == Puzzle.Status.RESOLVING, "A removal can trigger another wave")
	puzzle.pop_wave()
	check.call(puzzle.status == Puzzle.Status.WON and puzzle.remaining.is_empty() and not puzzle.turn(2, 1),
			"Clearing the board wins on the final move")

	puzzle = _cascade_fixture()
	for step in FIXTURE_MOVE_LIMIT:
		puzzle.turn(2, 1)
	check.call(puzzle.status == Puzzle.Status.LOST and puzzle.remaining.size() == 4 and puzzle.moves_left == 0,
			"Running out of moves with locked rings loses")
	check.call(not puzzle.turn(0, 1), "Lost puzzles reject further turns")

	puzzle = _cascade_fixture()
	puzzle.turn(2, 1)
	puzzle.turn(2, 1)
	check.call(puzzle.turn(0, 1) and puzzle.status == Puzzle.Status.RESOLVING,
			"Last move begins its release even if some rings will stay locked")
	puzzle.pop_wave()
	check.call(puzzle.status == Puzzle.Status.LOST and puzzle.remaining == [2, 3],
			"Loss waits until the last release wave finishes")

	var isolated := Puzzle.Ring.new(Vector2.ZERO, 5, [])
	puzzle = Puzzle.new([isolated], [], 0)
	check.call(puzzle.pending == [0], "An isolated ring is immediately free without a gap or move")
	puzzle.pop_wave()
	check.call(puzzle.status == Puzzle.Status.WON, "An initially free board can resolve to a win")


static func _cascade_fixture() -> Puzzle:
	return Puzzle.new([
		Puzzle.Ring.new(Vector2(154, 253), 108, [Vector2(deg_to_rad(-28), deg_to_rad(70))], 10),
		Puzzle.Ring.new(Vector2(300, 143), 103, [Vector2(deg_to_rad(-36), deg_to_rad(66))], 4),
		Puzzle.Ring.new(Vector2(446, 253), 108, [Vector2(deg_to_rad(-29), deg_to_rad(42))], 0),
		Puzzle.Ring.new(Vector2(300, 363), 103, [Vector2(deg_to_rad(-25), deg_to_rad(57))], 7),
	], [Vector2i(0, 1)], FIXTURE_MOVE_LIMIT)


static func _test_catalog(check: Callable) -> void:
	var levels := Catalog.load_levels()
	check.call(levels.size() == 300, "Catalog contains all 300 levels")
	for level: Dictionary in levels:
		var puzzle := Catalog.create_puzzle(level)
		var played_all := puzzle.status == Puzzle.Status.PLAYING
		for move: Array in level.solution:
			if not puzzle.turn(int(move[0]), int(move[1])):
				played_all = false
				break
			while puzzle.status == Puzzle.Status.RESOLVING:
				puzzle.pop_wave()
		check.call(played_all and puzzle.status == Puzzle.Status.WON and puzzle.moves_left >= 0,
				"Level %d: stored solution wins in Godot" % int(level.id))
