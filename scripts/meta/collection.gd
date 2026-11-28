extends RefCounted

const CASTLE_PATH := "res://data/castle.json"
const TREASURE_INTERVAL := 5
const TREASURE_COUNT := 60
const PAGE_SIZE := 9
const PAGE_COUNT := ceili(float(TREASURE_COUNT) / PAGE_SIZE)
const PAGE_COINS := 100
const PAGE_KEYS := 1
const BALANCE_LIMIT := 2147483647

static var _areas: Array


static func areas() -> Array:
	if _areas.is_empty():
		var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(CASTLE_PATH))
		if not catalog is Dictionary or not catalog.get("areas") is Array:
			push_error("Castle catalog is missing or invalid")
			return []
		_areas = catalog.areas
	return _areas


static func treasure_for_level(level: int) -> int:
	if level < TREASURE_INTERVAL or level > TREASURE_COUNT * TREASURE_INTERVAL or level % TREASURE_INTERVAL != 0:
		return 0
	@warning_ignore("integer_division")
	return level / TREASURE_INTERVAL


static func page_for_treasure(treasure: int) -> int:
	@warning_ignore("integer_division")
	return (treasure - 1) / PAGE_SIZE


static func collected_on_page(treasures: Dictionary, page: int) -> int:
	var first := page * PAGE_SIZE + 1
	var count := 0
	for treasure in range(first, mini(first + PAGE_SIZE, TREASURE_COUNT + 1)):
		count += int(treasures.has(str(treasure)))
	return count


static func treasures_on_page(page: int) -> int:
	return mini(PAGE_SIZE, TREASURE_COUNT - page * PAGE_SIZE)


static func page_complete(treasures: Dictionary, page: int) -> bool:
	return collected_on_page(treasures, page) == treasures_on_page(page)


static func grant_page_bonus(snapshot: Dictionary) -> void:
	snapshot.coins = mini(snapshot.coins + PAGE_COINS, BALANCE_LIMIT)
	snapshot.boosters.key = mini(snapshot.boosters.key + PAGE_KEYS, BALANCE_LIMIT)
