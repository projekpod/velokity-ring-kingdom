extends RefCounted

const Catalog := preload("res://scripts/rings/level_catalog.gd")
const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Weave := preload("res://scripts/rings/ring_weave.gd")
const SAMPLES := 144
const ROTATIONS := 24
const VISIBLE_EDGE := 0.85


static func run(check: Callable) -> void:
	var samples := 0
	var triples := 0
	var merged := 0
	var cycles := 0
	var reversed := 0
	for level: Dictionary in Catalog.load_levels():
		var rings := Catalog.create_puzzle(level).rings
		var weave := Weave.new(rings)
		var failure := _check_crossings(rings, weave)
		if failure.is_empty():
			failure = _walk_centerlines(rings, weave)
		check.call(failure.is_empty(), "Weave level %s: %s" % [level.id, failure])
		samples += rings.size() * SAMPLES * ROTATIONS
		triples += weave.overlap_triples
		merged += weave.merged_crossings
		cycles += weave.preferred_cycles
		reversed += weave.reversed_crossings
	print("Weave: %d centerline samples, %d merged crossings, %d overlapping triples, %d cyclic preferences, %d reversed split pairs"
		% [samples, merged, triples, cycles, reversed])


static func _check_crossings(rings: Array[Puzzle.Ring], weave: Weave) -> String:
	var merged := 0
	for first in rings.size():
		for second in range(first + 1, rings.size()):
			var points := Puzzle.crossing_points(rings[first], rings[second])
			if points.size() != 2:
				continue
			var reversed := Puzzle.crossing_points(rings[second], rings[first])
			var near := weave.over(first, second, points[0])
			var far := weave.over(first, second, points[1])
			if near != weave.over(second, first, reversed[1]) or far != weave.over(second, first, reversed[0]):
				return "crossing order depends on argument order"
			merged += int(near == far)
	return "" if merged == weave.merged_crossings else "a split pair lost its alternating weave"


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
							if absf(split.distance_to(rings[a].center) - rings[a].radius) < VISIBLE_EDGE + Weave.TUBE \
									and absf(split.distance_to(rings[b].center) - rings[b].radius) < VISIBLE_EDGE + Weave.TUBE:
								return "a pair exchanges order inside a shared lens"
			previous_covers = covers
			previous_orders = orders
			for state in ROTATIONS:
				var mask := 0
				for id in candidates:
					if Weave.tube_edge(point, rings[id], gaps[state * rings.size() + id]) < VISIBLE_EDGE:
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
