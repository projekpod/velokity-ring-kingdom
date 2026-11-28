extends RefCounted

const SaveSchema := preload("res://scripts/autoload/save.gd")
const Collection := preload("res://scripts/meta/collection.gd")


static func run(check: Callable, tree: SceneTree) -> void:
	_test_migration(check)
	var save := tree.root.get_node("Save")
	var economy := tree.root.get_node("Economy")
	save.data = SaveSchema.defaults()
	check.call(not economy.castle_task_ready() and not await economy.build_castle_task("throne_hall", 0),
			"No castle task is affordable at zero stars")
	await _test_legacy_castle_purchase(check, save, economy)
	save.data = SaveSchema.defaults()
	await _test_album(check, save, economy)
	await _test_castle(check, save, economy)


static func _test_migration(check: Callable) -> void:
	var legacy := {
		"version": 2, "stars": 45.0, "coins": 60, "unlocked_level": 46, "streak": 8,
		"boosters": {"rewind": 2, "key": 3, "hammer": 1}, "best_moves": {},
		"settings": {"calm_mode": true}, "retry_levels": {"46": true},
	}
	for level in range(1, 46):
		legacy.best_moves[str(level)] = 2
	var data := SaveSchema.migrate(legacy)
	check.call(data.version == 6 and data.stars == 45 and data.stars_earned == 45 and data.stars_spent == 0
			and data.castle.is_empty(), "V2 migration preserves unspent stars and starts the castle empty")
	check.call(data.best_moves.is_empty() and data.unlocked_level == 1 and data.streak == 0
			and data.settings.calm_mode and data.retry_levels.is_empty(),
			"V2 replaces campaign progress and preserves preferences")
	check.call(data.treasures.size() == 9 and Collection.collected_on_page(data.treasures, 0) == 9
			and Collection.collected_on_page(data.treasures, 1) == 0 and data.coins == 160
			and data.boosters == {"rewind": 2, "key": 4, "hammer": 1},
			"V2 migration backfills recorded milestone wins and pays the full page once")
	check.call(SaveSchema.migrate(JSON.parse_string(JSON.stringify(data))) == data,
			"Reloading the migrated save does not pay the album bonus again")

	legacy.best_moves.erase("45")
	data = SaveSchema.migrate(legacy)
	check.call(data.treasures.size() == 8 and data.coins == 60 and data.boosters.key == 3,
			"Backfilled partial pages do not pay a bonus")

	data = SaveSchema.migrate({
		"version": 3, "stars": 17, "stars_earned": 20, "stars_spent": 200,
		"castle": {"throne_hall": 2.0, "royal_garden": 6, "treasury": 6},
		"treasures": {"1": true, "2": false, "3": 1, "13": true},
	})
	check.call(data.castle == {"throne_hall": 2} and data.stars == 17 and data.stars_spent == 3
			and data.treasures == {"1": true}, "V3 reload keeps valid castle prefixes and treasure IDs")


	var v5 := {
		"version": 5, "stars": 0, "stars_earned": 57, "unlocked_level": 100, "streak": 3,
		"castle": {"throne_hall": 6, "royal_garden": 6, "treasury": 6},
		"treasures": {"10": true, "11": true, "12": true},
		"best_moves": {"65": 7, "70": 7, "75": 7, "80": 7, "85": 7, "90": 7, "100": 7},
		"mechanic_tips": {"ice": true},
	}
	data = SaveSchema.migrate(v5)
	check.call(data.castle == v5.castle and data.castle_legacy_tasks == 18
			and data.stars == 0 and data.stars_spent == 57 and data.stars_earned == 57,
			"V5 migration retains all 18 castle builds and their original Star prices")
	check.call(data.unlocked_level == 101 and data.best_moves == v5.best_moves
			and data.streak == 3 and data.mechanic_tips.ice,
			"V5 migration retains campaign progress and unlocks level 101 after a level 100 win")
	check.call(Collection.page_complete(data.treasures, 1) and data.treasures.has("20")
			and not data.treasures.has("19") and data.coins == 100 and data.boosters.key == 2
			and SaveSchema.migrate(JSON.parse_string(JSON.stringify(data))) == data,
			"V5 migration backfills missing milestone prizes and pays the page bonus once")


static func _test_legacy_castle_purchase(check: Callable, save: Node, economy: Node) -> void:
	save.data = SaveSchema.migrate({
		"version": 5, "stars": 5, "stars_earned": 10, "castle": {"throne_hall": 3},
	})
	check.call(await economy.build_castle_task("throne_hall", 3) and economy.stars() == 0
			and save.data.stars_spent == 10, "The next task uses its new price after the legacy prefix")
	check.call(save.load_game() == OK and save.data.castle == {"throne_hall": 4}
			and save.data.castle_legacy_tasks == 3 and save.data.stars_spent == 10 and economy.stars() == 0,
			"Mixed legacy and new prices survive reload")

static func _test_album(check: Callable, save: Node, economy: Node) -> void:
	for level in range(1, 301):
		var coins: int = economy.balance()
		var keys: int = save.data.boosters.key
		if level == 45:
			var path: String = save.storage_path
			save.storage_path = "user://missing-t06-test-dir/save.json"
			check.call((await economy.record_win(level, 2, 1, false)).is_empty()
					and economy.balance() == coins and save.data.boosters.key == keys
					and economy.best_moves(level) < 0 and not economy.treasures().has("9"),
					"A failed milestone save leaves the level, treasure and page bonus unchanged")
			save.storage_path = path
		var reward: Dictionary = await economy.record_win(level, 2, 1, false)
		@warning_ignore("integer_division")
		var treasure := level / 5 if level % 5 == 0 else 0
		check.call(reward.get("treasure", 0) == treasure and reward.stars == 1,
				"First win at level %d awards one star and the expected fixed treasure" % level)
		var page := Collection.page_for_treasure(treasure) if treasure > 0 else -1
		var completes := level % 45 == 0 or level == 300
		var bonus_coins := 100 if completes else 0
		var bonus_keys := 1 if completes else 0
		check.call(economy.balance() - coins == 13 + bonus_coins and save.data.boosters.key - keys == bonus_keys
				and reward.get("album_page", 0) == (page + 1 if completes else 0), "Album bonus is paid once when a page fills")
	check.call(Collection.collected_on_page(economy.treasures(), 0) == 9
			and Collection.collected_on_page(economy.treasures(), 6) == 6 and economy.treasures().size() == 60,
			"The album stores sixty treasures with six on the final page")
	check.call(save.load_game() == OK and economy.treasures().size() == 60 and save.data.boosters.key == 8,
			"The album and page prize survive reload")
	for level in [5, 45, 60, 270, 300]:
		var coins: int = economy.balance()
		var replay: Dictionary = await economy.record_win(level, 2, 1, false)
		check.call(not replay.has("treasure") and not replay.has("album_page") and replay.stars == 0
				and economy.balance() == coins + 3 and save.data.boosters.key == 8,
				"Replays keep the normal coin reward and never duplicate a treasure or page bonus")


static func _test_castle(check: Callable, save: Node, economy: Node) -> void:
	var expected := {
		"throne_hall": [1, 2, 3, 5, 7, 9],
		"royal_garden": [8, 10, 12, 14, 16, 18],
		"treasury": [18, 22, 26, 30, 34, 40],
	}
	var areas := Collection.areas()
	check.call(areas.map(func(area: Dictionary) -> String: return area.id) == expected.keys(),
			"Castle areas have a stable unlock order")
	var layout_ok := true
	for area: Dictionary in areas:
		for task: Dictionary in area.tasks:
			var z: Variant = task.get("z", 0)
			layout_ok = layout_ok and (z is float or z is int) and int(z) == z and z >= 0 \
					and task.y >= 0.19 and task.y <= 0.83 and task.scale > 0.0 and task.scale <= 1.0
	check.call(layout_ok, "Castle items sit in the visible band with whole-number layers")
	for area_id in ["throne_hall", "royal_garden", "treasury"]:
		for index in range(1, 7):
			check.call(ResourceLoader.exists("res://art/source/castle/%s/item_%d.png" % [area_id, index]),
					"%s item %d art is present" % [area_id, index])
		check.call(ResourceLoader.exists("res://art/source/castle/%s/background.png" % area_id),
				"%s background art is present" % area_id)
	check.call(not await economy.build_castle_task("royal_garden", 0)
			and not await economy.build_castle_task("throne_hall", 1), "Later areas and tasks cannot be purchased early")
	var spent := 0
	var coins: int = economy.balance()
	for index in areas.size():
		var area: Dictionary = areas[index]
		check.call(area.tasks.map(func(task: Dictionary) -> int: return int(task.cost)) == expected[area.id],
				"Castle prices for %s match the task list" % area.id)
		for task in area.tasks.size():
			check.call(economy.castle_area_index() == index and economy.castle_task_ready()
					and await economy.build_castle_task(area.id, task), "Next castle task is available in order")
			spent += expected[area.id][task]
			check.call(economy.stars() == 300 - spent and save.data.stars_spent == spent
					and save.data.stars_earned == 300 and economy.castle_built(area) == task + 1,
					"A task spends only its price and preserves lifetime stars")
			check.call(not await economy.build_castle_task(area.id, task), "Submitting an already built task is rejected")
	check.call(spent == 275 and economy.stars() == 25 and economy.balance() == coins
			and not economy.castle_task_ready(), "Restoring the castle costs 275 stars and leaves 25")
	check.call(save.load_game() == OK and economy.castle_area_index() == 3 and economy.stars() == 25
			and save.data.stars_earned == 300 and save.data.stars_spent == 275, "Castle and star balances survive reload")
