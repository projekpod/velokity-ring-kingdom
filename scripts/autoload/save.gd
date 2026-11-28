extends Node

signal startup_finished
signal _bridge_read(ok: bool, value: Variant)
signal _bridge_written(ok: bool)
signal _queue_drained

const Collection := preload("res://scripts/meta/collection.gd")
const Wardrobe := preload("res://scripts/shop/wardrobe.gd")
const VERSION := 6
const FREE_COINS_LIMIT := 5
const LEVEL_COUNT := 300
const CAMPAIGN_START_VERSION := 5
const FIRST_CAMPAIGN_SIZE := 100
const LEGACY_CASTLE_COSTS := [1, 2, 2, 3, 3, 4, 2, 3, 3, 3, 4, 4, 3, 3, 4, 4, 4, 5]
const LEGACY_LEVEL_COUNT := 60
const LEGACY_TREASURE_COUNT := 12
const BOOSTERS := [&"rewind", &"key", &"hammer"]
const VOLUME_SETTINGS := ["music_volume", "effects_volume"]
const PATH := "user://save.json"
const BRIDGE_KEY := "velokity-ring-kingdom-save"

var data := defaults()
var storage_path := PATH
var _future_saves: Dictionary = {}
var _corrupt_saves: Dictionary = {}
var startup_complete := false
var _bridge_storage
var _bridge_set: Callable
var _bridge_key := BRIDGE_KEY
var _bridge_writable := true
var _bridge_write_busy := false
var _pending_writes: Array[WriteRequest] = []


class WriteRequest extends RefCounted:
	signal finished(error: Error)
	var snapshot: Dictionary

	func _init(value: Dictionary) -> void:
		snapshot = value.duplicate(true)


func _ready() -> void:
	if OS.has_feature("web"):
		if OS.has_feature("qa"):
			storage_path = "user://qa-save.json"
			_bridge_key += "-qa"
		_bridge_storage = get_node("/root/Bridge").storage
		if _bridge_storage != null:
			_bridge_set = func(key: String, value: String, callback: Callable) -> void:
				_bridge_storage.set(key, value, callback)
	if _bridge_storage == null:
		load_game()
	else:
		await _load_bridge()
	startup_complete = true
	startup_finished.emit()


func _load_bridge() -> void:
	_bridge_storage.get([_bridge_key], _on_bridge_read)
	var response: Array = await _bridge_read
	if not response[0] or not response[1] is Array or response[1].size() != 1:
		_bridge_writable = false
		return
	var raw: Variant = response[1][0]
	if raw == null:
		if not FileAccess.file_exists(storage_path):
			return
		_bridge_writable = load_game() == OK
		if _bridge_writable:
			_bridge_writable = await _write_bridge(_bridge_key, JSON.stringify(data))
			if _bridge_writable and FileAccess.file_exists(storage_path):
				DirAccess.remove_absolute(storage_path)
		return

	var json := JSON.new()
	if raw is String and json.parse(raw) == OK and json.data is Dictionary:
		var version: Variant = json.data.get("version", 0)
		if _is_version(version):
			if version > VERSION:
				_future_saves[storage_path] = true
			else:
				data = migrate(json.data)
			return
	var archive := "%s-corrupt-%d" % [_bridge_key, int(Time.get_unix_time_from_system() * 1000000.0)]
	_bridge_writable = await _write_bridge(archive, raw if raw is String else JSON.stringify(raw))
	if _bridge_writable:
		_bridge_writable = await _write_bridge(_bridge_key, JSON.stringify(data))


func _on_bridge_read(ok: bool, value: Variant) -> void:
	_bridge_read.emit.call_deferred(ok, value)


func _on_bridge_written(ok: bool) -> void:
	_bridge_written.emit.call_deferred(ok)


func _write_bridge(key: String, value: String) -> bool:
	_bridge_set.call(key, value, _on_bridge_written)
	return await _bridge_written


# Transactions that read the saved state wait before validating or taking their snapshot.
func wait_for_pending_writes() -> void:
	while _bridge_write_busy:
		await _queue_drained


func commit(snapshot: Dictionary) -> Error:
	if not _bridge_set.is_valid():
		return write_game(snapshot)
	if not startup_complete:
		return ERR_BUSY
	if not _bridge_writable or _future_saves.has(storage_path):
		return ERR_FILE_CANT_WRITE
	var request := WriteRequest.new(snapshot)
	_pending_writes.push_back(request)
	if not _bridge_write_busy:
		_bridge_write_busy = true
		_drain_writes()
	return await request.finished


func _drain_writes() -> void:
	while not _pending_writes.is_empty():
		var request: WriteRequest = _pending_writes.pop_front()
		var saved := await _write_bridge(_bridge_key, JSON.stringify(request.snapshot))
		if saved:
			data = request.snapshot
		request.finished.emit(OK if saved else ERR_FILE_CANT_WRITE)
	_bridge_write_busy = false
	_queue_drained.emit.call_deferred()


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"coins": 0,
		"stars": 0,
		"stars_earned": 0,
		"stars_spent": 0,
		"castle": {},
		"castle_legacy_tasks": 0,
		"treasures": {},
		"cosmetics_owned": {},
		"cosmetics_equipped": {},
		"free_coins_date": "",
		"free_coins_claimed": 0,
		"no_ads": false,
		"unlocked_level": 1,
		"best_moves": {},
		"streak": 0,
		"boosters": {"rewind": 1, "key": 1, "hammer": 1},
		"bonus_boosters": {},
		"booster_ad_levels": {},
		"retry_levels": {},
		"mechanic_tips": {},
		"settings": {"sound": true, "music": true, "music_volume": 100, "effects_volume": 100, "vibration": true, "calm_mode": false, "language": ""},
	}


static func migrate(raw: Dictionary) -> Dictionary:
	var version: Variant = raw.get("version", 0)
	if not _is_version(version) or version > VERSION:
		return {}
	var result := defaults()
	for currency in ["coins", "stars"]:
		var amount: Variant = raw.get(currency)
		if _is_version(amount) and amount <= 2147483647:
			result[currency] = int(amount)
	var stored_settings: Variant = raw.get("settings")
	if stored_settings is Dictionary:
		for key: String in result.settings:
			var value: Variant = stored_settings.get(key)
			if key in VOLUME_SETTINGS:
				if _is_version(value) and value <= 100:
					result.settings[key] = int(value)
			elif typeof(value) == typeof(result.settings[key]):
				result.settings[key] = value
		if result.settings.language not in ["", "en", "id"]:
			result.settings.language = ""
	var level_count := LEVEL_COUNT
	if version < VERSION:
		level_count = FIRST_CAMPAIGN_SIZE if version >= CAMPAIGN_START_VERSION else LEGACY_LEVEL_COUNT
	if version >= 2:
		for key in ["unlocked_level", "streak"]:
			var value: Variant = raw.get(key)
			if _is_version(value):
				result[key] = clampi(int(minf(value, 2147483647)), 1 if key == "unlocked_level" else 0,
						level_count if key == "unlocked_level" else 2147483647)
		var stock: Variant = raw.get("boosters")
		if stock is Dictionary:
			for booster in BOOSTERS:
				var amount: Variant = stock.get(String(booster))
				if _is_version(amount) and amount <= 2147483647:
					result.boosters[String(booster)] = int(amount)
		for key in ["best_moves", "bonus_boosters", "booster_ad_levels", "retry_levels"]:
			var stored: Variant = raw.get(key)
			if not stored is Dictionary:
				continue
			for level in range(1, level_count + 1):
				var id := str(level)
				var value: Variant = stored.get(id)
				match key:
					"best_moves":
						if _is_version(value) and value <= 2147483647:
							result[key][id] = int(value)
					"bonus_boosters":
						if value is Dictionary:
							var bonus := {}
							for booster in BOOSTERS:
								var amount: Variant = value.get(String(booster))
								if _is_version(amount) and amount > 0 and amount <= 2147483647:
									bonus[String(booster)] = int(amount)
							if not bonus.is_empty():
								result[key][id] = bonus
					_:
						if value is bool and value:
							result[key][id] = true
	if version >= 3:
		if raw.get("treasures") is Dictionary:
			var treasure_count := LEGACY_TREASURE_COUNT if version < VERSION else Collection.TREASURE_COUNT
			for treasure in range(1, treasure_count + 1):
				var id := str(treasure)
				var collected: Variant = raw.treasures.get(id)
				if collected is bool and collected:
					result.treasures[id] = true
		_restore_castle(raw, result, version < VERSION)
	else:
		result.stars_earned = result.stars
		if version == 2:
			for id: String in result.best_moves:
				var treasure := Collection.treasure_for_level(int(id))
				if treasure > 0:
					result.treasures[str(treasure)] = true
			for page in Collection.PAGE_COUNT:
				if Collection.page_complete(result.treasures, page):
					Collection.grant_page_bonus(result)
	if version >= 4:
		_restore_shop(raw, result)
	if version == CAMPAIGN_START_VERSION:
		if result.best_moves.has(str(FIRST_CAMPAIGN_SIZE)):
			result.unlocked_level = FIRST_CAMPAIGN_SIZE + 1
		# The old Album stopped at level 60 even though these levels were playable.
		for level in range(65, FIRST_CAMPAIGN_SIZE + 1, Collection.TREASURE_INTERVAL):
			var treasure := Collection.treasure_for_level(level)
			if result.best_moves.has(str(level)) and not result.treasures.has(str(treasure)):
				result.treasures[str(treasure)] = true
				if Collection.page_complete(result.treasures, Collection.page_for_treasure(treasure)):
					Collection.grant_page_bonus(result)
	if version < CAMPAIGN_START_VERSION:
		result.unlocked_level = 1
		result.streak = 0
		for key in ["best_moves", "bonus_boosters", "booster_ad_levels", "retry_levels"]:
			result[key].clear()
	else:
		var tips: Variant = raw.get("mechanic_tips")
		if tips is Dictionary:
			for key in ["gear", "double_gap", "chain", "ice", "key_lock"]:
				if tips.get(key) is bool and tips[key]:
					result.mechanic_tips[key] = true
	return result


static func _restore_shop(raw: Dictionary, result: Dictionary) -> void:
	var owns: Variant = raw.get("cosmetics_owned")
	var equipped: Variant = raw.get("cosmetics_equipped")
	for slot in Wardrobe.SLOTS:
		for row: Array in Wardrobe.ITEMS[slot]:
			var id: String = row[0]
			if row[1] > 0 and owns is Dictionary and owns.get(id) is bool and owns[id]:
				result.cosmetics_owned[id] = true
				if equipped is Dictionary and equipped.get(slot) == id:
					result.cosmetics_equipped[slot] = id
	var day: Variant = raw.get("free_coins_date")
	var count: Variant = raw.get("free_coins_claimed")
	if day is String and is_local_date(day) and _is_version(count):
		result.free_coins_date = day
		result.free_coins_claimed = int(minf(count, FREE_COINS_LIMIT))
	var no_ads: Variant = raw.get("no_ads")
	if no_ads is bool:
		result.no_ads = no_ads


static func is_local_date(day: String) -> bool:
	var parts := day.split("-")
	if day.length() != 10 or parts.size() != 3 or not parts[0].is_valid_int() \
			or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return false
	var year := int(parts[0])
	var month := int(parts[1])
	var date := int(parts[2])
	if year < 1 or month < 1 or month > 12 or day != "%04d-%02d-%02d" % [year, month, date]:
		return false
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	var lengths := [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return date >= 1 and date <= lengths[month - 1]


static func _restore_castle(raw: Dictionary, result: Dictionary, legacy: bool) -> void:
	var earned: Variant = raw.get("stars_earned")
	result.stars_earned = int(earned) if _is_version(earned) and earned <= Collection.BALANCE_LIMIT else result.stars
	var legacy_count: Variant = LEGACY_CASTLE_COSTS.size() if legacy else raw.get("castle_legacy_tasks")
	var grandfathered := int(minf(legacy_count, LEGACY_CASTLE_COSTS.size())) if _is_version(legacy_count) else 0
	var task_index := 0
	var saved_castle: Variant = raw.get("castle")
	if saved_castle is Dictionary:
		for area: Dictionary in Collection.areas():
			var count: Variant = saved_castle.get(area.id, 0)
			if not _is_version(count):
				break
			var built := 0
			for index in int(minf(count, area.tasks.size())):
				var cost: int = LEGACY_CASTLE_COSTS[task_index] if task_index < grandfathered else int(area.tasks[index].cost)
				if cost > result.stars_earned - result.stars_spent:
					break
				built += 1
				task_index += 1
				result.stars_spent += cost
			if built > 0:
				result.castle[area.id] = built
			if built < area.tasks.size():
				break
	result.castle_legacy_tasks = mini(task_index, grandfathered)
	result.stars = result.stars_earned - result.stars_spent


static func _is_version(version: Variant) -> bool:
	return (version is int or version is float) and is_finite(version) and version >= 0 and version == floor(version)


func load_game(path := "") -> Error:
	if path.is_empty():
		path = storage_path
	if not FileAccess.file_exists(path):
		data = defaults()
		_future_saves.erase(path)
		_corrupt_saves.erase(path)
		return OK
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var json := JSON.new()
	var parsed := json.parse(file.get_as_text())
	file.close()
	_future_saves.erase(path)
	_corrupt_saves.erase(path)
	if parsed == OK and json.data is Dictionary:
		var version: Variant = json.data.get("version", 0)
		if _is_version(version):
			if version > VERSION:
				_future_saves[path] = true
				return ERR_FILE_UNRECOGNIZED
			data = migrate(json.data)
			return OK
	data = defaults()
	_corrupt_saves[path] = true
	return _archive_corrupt(path)


func _archive_corrupt(path: String) -> Error:
	if not FileAccess.file_exists(path):
		_corrupt_saves.erase(path)
		return OK
	var prefix := "%s.corrupt-%d" % [path.get_basename(), int(Time.get_unix_time_from_system())]
	var archive := prefix + ".json"
	var suffix := 1
	while FileAccess.file_exists(archive) or DirAccess.dir_exists_absolute(archive):
		archive = "%s-%d.json" % [prefix, suffix]
		suffix += 1
	var error := DirAccess.rename_absolute(path, archive)
	if error == OK:
		_corrupt_saves.erase(path)
	return error


func write_game(snapshot: Dictionary, path := "") -> Error:
	if path.is_empty():
		path = storage_path
	if _future_saves.has(path):
		return ERR_FILE_UNRECOGNIZED
	if _corrupt_saves.has(path):
		var error := _archive_corrupt(path)
		if error != OK:
			return error
	var staged := path + ".tmp"
	var file := FileAccess.open(staged, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(snapshot))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(staged, path)
	if error == OK:
		data = snapshot
	else:
		DirAccess.remove_absolute(staged)
	return error
