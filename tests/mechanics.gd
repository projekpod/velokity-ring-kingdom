extends RefCounted

const Catalog := preload("res://scripts/rings/level_catalog.gd")
const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Attempt := preload("res://scripts/rings/ring_attempt.gd")
const SaveSchema := preload("res://scripts/autoload/save.gd")


static func settle(puzzle: Puzzle) -> void:
	while puzzle.status == Puzzle.Status.RESOLVING:
		puzzle.pop_wave()


static func run(check: Callable) -> void:
	var levels := Catalog.load_levels()
	check.call(levels.size() == 300, "The campaign contains 300 levels")
	for level: Dictionary in levels:
		var puzzle := Catalog.create_puzzle(level)
		var legal := puzzle.status == Puzzle.Status.PLAYING
		for move: Array in level.solution:
			if not puzzle.turn(int(move[0]), int(move[1])):
				legal = false
				break
			settle(puzzle)
		check.call(legal and puzzle.status == Puzzle.Status.WON
				and puzzle.moves_left == int(level.slack), "Catalog solution reaches WON for level %d" % int(level.id))

	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/mechanic_cases.json"))
	for fixture: Dictionary in cases:
		var puzzle := Catalog.create_puzzle(fixture)
		settle(puzzle)
		for index in fixture.moves.size():
			var move: Array = fixture.moves[index]
			var expected: Variant = fixture.expected[index]
			var legal := puzzle.turn(int(move[0]), int(move[1]))
			check.call(legal == (expected != null), "%s has the same legal actions as Python" % fixture.name)
			if expected == null:
				continue
			settle(puzzle)
			var steps := []
			var frozen := []
			for ring in puzzle.rings.size():
				steps.append(puzzle.rings[ring].step if ring in puzzle.remaining else 0)
				if puzzle.rings[ring].frozen:
					frozen.append(ring)
			check.call(puzzle.remaining == _integers(expected.remaining) and steps == _integers(expected.steps)
					and frozen == _integers(expected.frozen),
					"%s has the same settled state as Python" % fixture.name)

	_test_boosters(check)
	_test_migration(check)


static func _integers(values: Array) -> Array:
	return values.map(func(value: Variant) -> int: return int(value))


static func _test_boosters(check: Callable) -> void:
	var spec := {"rings": [
		{"center": [0, 0], "radius": 5, "gaps": [], "step": 0},
		{"center": [6, 0], "radius": 5, "gaps": [], "step": 0, "ice": true},
		{"center": [12, 0], "radius": 5, "gaps": [], "step": 0, "lock": 0, "chain": [1]},
	], "gear_links": [[0, 1], [0, 2]], "move_limit": 4}
	var puzzle := Catalog.create_puzzle(spec)
	var attempt := Attempt.new(puzzle)
	check.call(attempt.turn(0, 1) and puzzle.rings[1].step == 0 and puzzle.rings[2].step == 0,
			"Frozen and locked gears stay still")
	check.call(attempt.use_key(1) and attempt.use_key(2) and puzzle.moves_left == 3 and not puzzle.is_locked(2),
			"Royal Keys break ice and open locks without using a move")
	check.call(attempt.rewind() and not puzzle.rings[1].frozen and not puzzle.is_locked(2),
			"Rewind preserves ice and lock changes paid for by Royal Keys")
	check.call(attempt.use_hammer(2) and puzzle.pending == [2], "Hammer releases a chained ring")
	puzzle = Catalog.create_puzzle(spec)
	attempt = Attempt.new(puzzle)
	check.call(attempt.use_hammer(1) and puzzle.pending == [1], "Hammer releases a frozen ring")
	puzzle = Catalog.create_puzzle(spec)
	attempt = Attempt.new(puzzle)
	check.call(attempt.use_hammer(2) and puzzle.pending == [2], "Hammer releases a locked ring")


static func _test_migration(check: Callable) -> void:
	var restored := SaveSchema.migrate({
		"version": 4, "unlocked_level": 60, "best_moves": {"1": 1, "60": 5}, "streak": 4,
		"coins": 940, "stars": 7, "stars_earned": 8, "stars_spent": 1, "castle": {"throne_hall": 1},
		"treasures": {"1": true}, "cosmetics_owned": {"lilac": true}, "cosmetics_equipped": {"fur": "lilac"},
	})
	check.call(restored.version == 6 and restored.unlocked_level == 1 and restored.best_moves.is_empty()
			and restored.streak == 0, "V4 migration resets the old campaign once")
	check.call(restored.coins == 940 and restored.stars == 7 and restored.stars_earned == 8
			and restored.castle == {"throne_hall": 1} and restored.treasures == {"1": true}
			and restored.cosmetics_equipped == {"fur": "lilac"} and restored.cosmetics_owned == {"lilac": true},
			"V4 migration preserves the wallet, Castle, Album and cosmetics")
	restored.unlocked_level = 300
	restored.best_moves["300"] = 10
	restored.mechanic_tips["ice"] = true
	var reload := SaveSchema.migrate(restored)
	check.call(reload.unlocked_level == 300 and reload.best_moves["300"] == 10 and reload.mechanic_tips.ice,
			"V6 reload preserves the new campaign and seen mechanic tips")
