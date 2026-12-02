extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const INTRO := {8: "gear", 16: "double_gap", 31: "chain", 46: "ice", 61: "key_lock"}
const PATH := "res://data/levels/catalog.json"


static func load_levels() -> Array:
	if not FileAccess.file_exists(PATH):
		push_error("Ring level catalog is missing")
		return []
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not catalog is Dictionary or catalog.get("version") != 3 or not catalog.get("levels") is Array:
		push_error("Ring level catalog must use schema 3")
		return []
	return catalog.levels


static func create_puzzle(level: Dictionary) -> Puzzle:
	var rings: Array[Puzzle.Ring] = []
	for ring: Dictionary in level.rings:
		var center := Vector2(ring.center[0], ring.center[1])
		var gaps: Array[Vector2] = []
		for gap: Array in ring.gaps:
			gaps.append(Vector2(deg_to_rad(gap[0]), deg_to_rad(gap[1])))
		var model := Puzzle.Ring.new(center, ring.radius, gaps, int(ring.step))
		for required in ring.get("chain", []):
			model.chain.append(int(required))
		model.frozen = ring.get("ice", false)
		model.lock = int(ring.get("lock", -1))
		rings.append(model)
	var links: Array[Vector2i] = []
	for link: Array in level.gear_links:
		links.append(Vector2i(int(link[0]), int(link[1])))
	return Puzzle.new(rings, links, int(level.move_limit), float(level.get("board_scale", 1.0)))
