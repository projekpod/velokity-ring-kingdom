extends RefCounted

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const PATH := "res://data/levels/catalog.json"


static func load_levels() -> Array:
	if not FileAccess.file_exists(PATH):
		push_error("Ring level catalog is missing")
		return []
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not catalog is Dictionary or catalog.get("version") != 2 or not catalog.get("levels") is Array:
		push_error("Ring level catalog must use schema 2")
		return []
	return catalog.levels


static func create_puzzle(level: Dictionary) -> Puzzle:
	var rings: Array[Puzzle.Ring] = []
	for ring: Dictionary in level.rings:
		var center := Vector2(ring.center[0], ring.center[1])
		var gap := Vector2(deg_to_rad(ring.gap[0]), deg_to_rad(ring.gap[1]))
		rings.append(Puzzle.Ring.new(center, ring.radius, [gap], int(ring.step)))
	var links: Array[Vector2i] = []
	for link: Array in level.gear_links:
		links.append(Vector2i(int(link[0]), int(link[1])))
	return Puzzle.new(rings, links, int(level.move_limit))
