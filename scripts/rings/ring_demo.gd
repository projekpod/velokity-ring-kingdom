extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const MOVE_LIMIT := 3


static func create() -> Puzzle:
	var gap := Vector2(deg_to_rad(-38.0), deg_to_rad(76.0))
	return Puzzle.new([
		Puzzle.Ring.new(Vector2(154, 253), 108, [gap], 10),
		Puzzle.Ring.new(Vector2(300, 143), 103, [gap], 4),
		Puzzle.Ring.new(Vector2(446, 253), 108, [gap], 0),
		Puzzle.Ring.new(Vector2(300, 363), 103, [gap], 7),
	], [Vector2i(0, 1)], MOVE_LIMIT)
