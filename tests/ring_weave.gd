extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Weave := preload("res://scripts/rings/ring_weave.gd")
const SAMPLES := 144
const ROTATIONS := 24
const RANDOM_WALKS := 20
const DELTA := 1.0 / 60.0


static func run(check: Callable, tree: SceneTree) -> void:
	var game: Control = load("res://scenes/ring_game.tscn").instantiate()
	tree.root.add_child(game)
	game.set_process(false)
	check.call("gap_guides" not in game._ring_surface and not game.has_method("_draw_gap_guides"),
		"The board neither produces nor draws gap guides")
	var samples := 0
	var states := 0
	var popped := 0
	var walk_states := 0
	for index in game._levels.size():
		game._level_index = index
		game._start_level()
		var puzzle: Puzzle = game._puzzle
		var level: Dictionary = game._levels[index]
		var initial := puzzle.snapshot()
		var surface: Control = game._ring_surface
		var weave := Weave.new(puzzle.rings)
		var failure := _check_crossings(puzzle.rings, weave, puzzle.board_scale)
		if failure.is_empty():
			failure = _walk_centerlines(puzzle.rings, weave)
		check.call(failure.is_empty(), "Weave level %d: %s" % [index + 1, failure])
		samples += puzzle.rings.size() * SAMPLES * ROTATIONS

		for turn in level.solution.size() + 1:
			if turn > 0:
				var move: Array = level.solution[turn - 1]
				if not game._turn(int(move[0]), int(move[1])):
					check.call(false, "Level %d rejects solution move %d" % [index + 1, turn])
					break
			while true:
				var label := "Level %d, move %d, %d rings" % [index + 1, turn, puzzle.remaining.size()]
				var pending := puzzle.pending.duplicate()
				check.call(pending == puzzle.remaining.filter(puzzle.is_free), label + " queues exactly the free rings")
				surface.paint(puzzle, game._shown, game._ring_color)
				var moving_order: PackedVector4Array = surface._surface.get_shader_parameter("overlap_order")
				var countdown: float = game._pop_left
				for frame in 60:
					if _settled(game):
						break
					game._process(DELTA)
				check.call(_settled(game) and puzzle.pending == pending and pending.all(func(id: int) -> bool: return id in puzzle.remaining)
					and countdown - game._pop_left <= DELTA + Weave.EPSILON, label + " waits for the springs")
				surface.paint(puzzle, game._shown, game._ring_color)
				check.call(moving_order == surface._surface.get_shader_parameter("overlap_order"),
					label + " keeps logical depth while the springs settle")
				var truth := _check_appearance(game)
				check.call(truth.is_empty(), label + " " + truth)
				states += 1
				if pending.is_empty():
					break
				var old := puzzle.remaining.duplicate()
				for frame in 60:
					if puzzle.remaining != old:
						break
					game._process(DELTA)
				var expected := old.filter(func(id: int) -> bool: return id not in pending)
				check.call(puzzle.remaining == expected, label + " pops exactly the free rings after settling")
				if puzzle.remaining != expected:
					break
				popped += pending.size()
		check.call(puzzle.status == Puzzle.Status.WON, "Animated solution wins level %d" % (index + 1))
		walk_states += _walk_random(game, initial, index + 1, check)
	game.free()

	var mock_rings: Array[Puzzle.Ring] = [
		Puzzle.Ring.new(Vector2(100, 100), 90, []), Puzzle.Ring.new(Vector2(270, 100), 90, []),
	]
	var fallback := Weave.new(mock_rings)
	check.call(fallback.uses_fallback and fallback.over(0, 1, Vector2.ZERO) == 0,
		"An out-of-catalog merged lens falls back to a stable order")
	print("Weave: %d centerline samples, %d solution states, %d verified pops, %d random states"
		% [samples, states, popped, walk_states])


static func _walk_random(game: Control, initial: Dictionary, level_id: int, check: Callable) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 104_000 + level_id
	var puzzle: Puzzle = game._puzzle
	var surface: Control = game._ring_surface
	var steps: Array[float] = []
	steps.resize(puzzle.rings.size())
	var checked := 0
	var failure := ""
	for walk in RANDOM_WALKS:
		puzzle.restore(initial)
		for move in int(initial.moves_left) + 1:
			while true:
				for id in puzzle.remaining:
					steps[id] = float(puzzle.rings[id].step)
				surface.paint(puzzle, steps, game._ring_color)
				var appearance := _check_appearance(game)
				var pending := puzzle.remaining.filter(puzzle.is_free)
				checked += 1
				if not appearance.is_empty() or pending != puzzle.pending:
					failure = "walk %d move %d: %s" % [walk + 1, move, appearance if
						not appearance.is_empty() else "free rings did not queue"]
					break
				if pending.is_empty():
					break
				var expected := puzzle.remaining.filter(func(id: int) -> bool: return id not in pending)
				puzzle.pop_wave()
				if puzzle.remaining != expected:
					failure = "walk %d move %d: wave did not remove the free rings" % [walk + 1, move]
					break
			if not failure.is_empty() or puzzle.status != Puzzle.Status.PLAYING:
				break
			var available := puzzle.remaining.filter(func(id: int) -> bool: return not puzzle.is_locked(id))
			if available.is_empty():
				break
			var id: int = available[rng.randi_range(0, available.size() - 1)]
			var direction := -1 if rng.randi_range(0, 1) == 0 else 1
			if not puzzle.turn(id, direction):
				failure = "walk %d rejected a legal move" % (walk + 1)
				break
		if not failure.is_empty():
			break
	check.call(failure.is_empty(), "Level %d random walks: %s" % [level_id, failure])
	return checked


static func _settled(game: Control) -> bool:
	for id in game._puzzle.remaining:
		if absf(game._speed[id]) > Weave.EPSILON or absf(fposmod(
				game._shown[id] - game._puzzle.rings[id].step + 6.0, 12.0) - 6.0) > Weave.EPSILON:
			return false
	return true


static func _check_appearance(game: Control) -> String:
	var puzzle: Puzzle = game._puzzle
	var surface: Control = game._ring_surface
	var gaps: PackedVector4Array = surface._surface.get_shader_parameter("gaps")
	var order: PackedVector4Array = surface._surface.get_shader_parameter("overlap_order")
	var rings: Array[Puzzle.Ring] = []
	var caps: Array[PackedVector4Array] = []
	var under := PackedByteArray()
	under.resize(surface._visible.size())
	for id in surface._visible:
		var ring := puzzle.rings[id]
		var start := 2 * rings.size()
		rings.append(ring)
		caps.append(gaps.slice(start, start + mini(2, ring.gaps.size())))
	for first in surface._visible.size():
		var a: int = surface._visible[first]
		for second in range(first + 1, surface._visible.size()):
			var b: int = surface._visible[second]
			var points := Puzzle.crossing_points(rings[first], rings[second])
			if points.is_empty():
				continue
			var free_a := puzzle.frees(a, b)
			var free_b := puzzle.frees(b, a)
			var plane := order[Weave.pair_index(first, second)]
			var a_over := 0
			var b_over := 0
			for point in points:
				var ranks := _compositing_ranks(point, rings, caps, order)
				if ranks[first] < 0 or ranks[second] < 0:
					continue
				if ranks[first] > ranks[second]:
					a_over += 1
				else:
					b_over += 1
			if not free_a and not free_b and (a_over != 1 or b_over != 1):
				return "pair %d/%d does not weave while both rings are blocked" % [a + 1, b + 1]
			under[first] |= int(b_over > 0)
			under[second] |= int(a_over > 0)
			if not free_a and b_over == 0:
				return "ring %d is blocked by %d but never visibly passes under it" % [a + 1, b + 1]
			if not free_b and a_over == 0:
				return "ring %d is blocked by %d but never visibly passes under it" % [b + 1, a + 1]
			if free_a != free_b and plane != Vector4(0.0, 0.0, 1.0 if free_a else -1.0, 0.0):
				return "pair %d/%d does not consistently put the released ring above" % [a + 1, b + 1]
	for slot in surface._visible.size():
		var id: int = surface._visible[slot]
		var ring := puzzle.rings[id]
		if ring.frozen or puzzle.is_locked(id) or ring.chain.any(
				func(required: int) -> bool: return required in puzzle.remaining):
			continue
		if under[slot] == 0 and not puzzle.is_free(id):
			return "ring %d has no visible underpass or mechanic blocking its release" % (id + 1)
	return ""


static func _compositing_ranks(point: Vector2, rings: Array[Puzzle.Ring], gaps: Array[PackedVector4Array],
		order: PackedVector4Array) -> PackedInt32Array:
	var ranks := PackedInt32Array()
	ranks.resize(rings.size())
	ranks.fill(-1)
	var hits: Array[int] = []
	var distances := PackedFloat32Array()
	distances.resize(rings.size())
	for slot in rings.size():
		var ring := rings[slot]
		if Weave.tube_edge(point, ring, gaps[slot]) < Weave.EDGE:
			hits.append(slot)
			ranks[slot] = slot
			distances[slot] = absf(point.distance_to(ring.center) - ring.radius)
	for first in hits.size():
		for second in range(first + 1, hits.size()):
			var over := _over(hits[first], hits[second], point, order)
			# Match the shader's depth count followed by its slot tie-break.
			ranks[over] += Weave.MAX_RINGS
	if hits.size() > 2:
		hits.sort_custom(func(a: int, b: int) -> bool:
			return distances[a] < distances[b] or (distances[a] == distances[b] and a < b))
		var first := mini(hits[0], hits[1])
		var second := maxi(hits[0], hits[1])
		var over := _over(first, second, point, order)
		var under := second if over == first else first
		if ranks[over] < ranks[under]:
			var rank := ranks[over]
			ranks[over] = ranks[under]
			ranks[under] = rank
	return ranks


static func _over(first: int, second: int, point: Vector2, order: PackedVector4Array) -> int:
	var plane := order[Weave.pair_index(first, second)]
	return first if Vector2(plane.x, plane.y).dot(point) + plane.z >= 0.0 else second


static func _check_crossings(rings: Array[Puzzle.Ring], weave: Weave, board_scale: float) -> String:
	if weave.uses_fallback:
		return "catalog board requires fallback depth"
	for first in rings.size():
		for second in range(first + 1, rings.size()):
			var points := Puzzle.crossing_points(rings[first], rings[second])
			if points.is_empty():
				continue
			var reversed := Puzzle.crossing_points(rings[second], rings[first])
			var near := weave.over(first, second, points[0])
			var far := weave.over(first, second, points[1])
			if near != weave.over(second, first, reversed[1]) or far != weave.over(second, first, reversed[0]):
				return "crossing order depends on argument order"
			if Weave.lens_clearance(rings[first], rings[second]) <= 2.0 * Weave.EXTENT + Weave.VISIBLE_MARGIN * board_scale:
				return "crossing lenses have less than five visible pixels of room"
			if near != first or far != second:
				return "crossing pair does not alternate in the preferred order"
	return ""


static func _walk_centerlines(rings: Array[Puzzle.Ring], weave: Weave) -> String:
	var gaps: Array[PackedVector4Array] = []
	gaps.resize(rings.size() * ROTATIONS)
	for state in ROTATIONS:
		for id in rings.size():
			var ring := rings[id]
			var angle := float(ring.step)
			if state > 0:
				# Mix detents and fractional turns independently for every ring.
				angle += fposmod(state * (1.25 + 0.5 * id) + id * 1.375, 12.0)
			var arcs := PackedVector4Array()
			for slot in mini(ring.gaps.size(), 2):
				arcs.append(Weave.rounded_gap(ring.gaps[slot], ring.radius, angle))
			gaps[state * rings.size() + id] = arcs

	for owner in rings.size():
		var ring := rings[owner]
		var previous_masks := PackedInt32Array()
		var previous_tops := PackedInt32Array()
		previous_masks.resize(ROTATIONS)
		previous_tops.resize(ROTATIONS)
		var previous_covers := 0
		var previous_orders := 0
		# Repeat the first point so the sweep also checks the wrap at TAU.
		for sample in SAMPLES + 1:
			var point := ring.center + Vector2.from_angle(TAU * (sample % SAMPLES) / SAMPLES) * ring.radius
			var candidates: Array[int] = []
			for id in rings.size():
				if absf(point.distance_to(rings[id].center) - rings[id].radius) < Weave.EXTENT:
					candidates.append(id)
			var above := PackedInt32Array()
			above.resize(rings.size())
			var covers := 0
			var orders := 0
			for i in candidates.size():
				for j in range(i + 1, candidates.size()):
					var a := candidates[i]
					var b := candidates[j]
					var top := weave.over(a, b, point)
					var bit := 1 << Weave.pair_index(a, b)
					covers |= bit
					if top == a:
						orders |= bit
						above[b] |= 1 << a
					else:
						above[a] |= 1 << b
			var ranks := 0
			for id in candidates:
				var stronger := above[id]
				var rank := 0
				while stronger:
					stronger &= stronger - 1
					rank += 1
				if ranks & (1 << rank):
					return "overlapping tubes have a cyclic depth order"
				ranks |= 1 << rank
			var changed_orders := (previous_orders ^ orders) & (previous_covers & covers)
			if changed_orders:
				# Dense sampling can step over a tiny empty span between distinct
				# lenses. The exact segment must leave shared tube coverage there.
				for i in candidates.size():
					for j in range(i + 1, candidates.size()):
						var a := candidates[i]
						var b := candidates[j]
						var bit := 1 << Weave.pair_index(a, b)
						if not (bit & changed_orders):
							continue
						var plane := weave.planes[Weave.pair_index(a, b)]
						var normal := Vector2(plane.x, plane.y)
						var distance := normal.dot(ring.center) + plane.z
						var foot := ring.center - normal * distance
						var tangent := normal.orthogonal() * sqrt(maxf(0.0, ring.radius ** 2 - distance ** 2))
						for split in [foot + tangent, foot - tangent]:
							if absf(split.distance_to(rings[a].center) - rings[a].radius) < Weave.EDGE + Weave.TUBE \
									and absf(split.distance_to(rings[b].center) - rings[b].radius) < Weave.EDGE + Weave.TUBE:
								return "a pair exchanges order inside a shared lens"
			previous_covers = covers
			previous_orders = orders
			for state in ROTATIONS:
				var mask := 0
				for id in candidates:
					if Weave.tube_edge(point, rings[id], gaps[state * rings.size() + id]) < Weave.EDGE:
						mask |= 1 << id
				var top := -1
				for id in candidates:
					if mask & (1 << id) and (mask & above[id]) == 0:
						if top != -1:
							return "more than one top layer"
						top = id
				if mask != 0 and top < 0:
					return "cyclic depth with visible tubes"
				if top >= 0 and previous_masks[state] & (1 << top) and previous_tops[state] != top:
					var old := previous_tops[state]
					if old >= 0 and mask & (1 << old):
						# If endpoints straddle a disjoint-lens boundary, the
						# shared-tube test above already checks the intervening edge.
						var pair := Weave.pair_index(mini(old, top), maxi(old, top))
						if not ((1 << pair) & changed_orders):
							return "top changed without a tube entering or leaving"
				previous_masks[state] = mask
				previous_tops[state] = top
	return ""
