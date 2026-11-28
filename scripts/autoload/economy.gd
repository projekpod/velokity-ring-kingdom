extends Node

const SaveSchema := preload("res://scripts/autoload/save.gd")
const Collection := preload("res://scripts/meta/collection.gd")
const Wardrobe := preload("res://scripts/shop/wardrobe.gd")
const FREE_COINS_AMOUNT := 25
const MAX_COINS := Collection.BALANCE_LIMIT
const CONTINUE_COST := 60
const BOOSTER_COSTS := {&"rewind": 40, &"key": 80, &"hammer": 120}

class WinBonus extends RefCounted:
	var amount := 0
	var rewarded := false
	var claimed := false


@onready var _save := get_node("/root/Save")
@onready var _events := get_node("/root/Events")


func balance() -> int:
	return _save.data.coins


func stars() -> int:
	return _save.data.stars


func castle_built(area: Dictionary) -> int:
	return _save.data.castle.get(area.id, 0)


func castle_area_index() -> int:
	var areas := Collection.areas()
	for index in areas.size():
		var area: Dictionary = areas[index]
		if castle_built(area) < area.tasks.size():
			return index
	return areas.size()


func castle_task_ready() -> bool:
	var areas := Collection.areas()
	var index := castle_area_index()
	if index == areas.size():
		return false
	var area: Dictionary = areas[index]
	return stars() >= int(area.tasks[castle_built(area)].cost)


func build_castle_task(area_id: String, task: int) -> bool:
	await _save.wait_for_pending_writes()
	var areas := Collection.areas()
	var index := castle_area_index()
	if index == areas.size() or not castle_task_ready():
		return false
	var area: Dictionary = areas[index]
	if area.id != area_id or castle_built(area) != task:
		return false
	var next: Dictionary = _save.data.duplicate(true)
	var cost := int(area.tasks[task].cost)
	next.stars -= cost
	next.stars_spent += cost
	next.castle[area_id] = task + 1
	return await _commit(next)


func treasures() -> Dictionary:
	return _save.data.treasures.duplicate()


func outfit() -> Dictionary:
	return _save.data.cosmetics_equipped.duplicate()


func owns_cosmetic(slot: String, id: String) -> bool:
	var row := Wardrobe.item(slot, id)
	return not row.is_empty() and (row[1] == 0 or _save.data.cosmetics_owned.has(id))


func buy_cosmetic(slot: String, id: String) -> bool:
	await _save.wait_for_pending_writes()
	var row := Wardrobe.item(slot, id)
	if row.is_empty() or owns_cosmetic(slot, id) or row[1] > balance():
		return false
	var next: Dictionary = _save.data.duplicate(true)
	next.coins -= row[1]
	next.cosmetics_owned[id] = true
	return await _commit(next)


func equip_cosmetic(slot: String, id: String) -> bool:
	await _save.wait_for_pending_writes()
	if slot not in Wardrobe.SLOTS or (id != "" and not owns_cosmetic(slot, id)):
		return false
	var next: Dictionary = _save.data.duplicate(true)
	if id.is_empty() or Wardrobe.item(slot, id)[1] == 0:
		next.cosmetics_equipped.erase(slot)
	else:
		next.cosmetics_equipped[slot] = id
	if not await _commit(next):
		return false
	_events.cosmetics_changed.emit()
	return true


func no_ads() -> bool:
	return _save.data.no_ads


func free_coins_remaining(day := "") -> int:
	if day.is_empty():
		day = _local_date()
	var used: int = _save.data.free_coins_claimed if _save.data.free_coins_date == day else 0
	return SaveSchema.FREE_COINS_LIMIT - used


func _local_date() -> String:
	if OS.has_feature("web"):
		var date: Variant = JavaScriptBridge.eval("window.velokityLocalDate?.()", true)
		if date is String:
			return date
	return Time.get_date_string_from_system()


func can_claim_free_coins() -> bool:
	return free_coins_remaining() > 0 and FREE_COINS_AMOUNT <= MAX_COINS - balance()


func claim_free_coins(granted: bool, day := "") -> bool:
	if not granted:
		return false
	await _save.wait_for_pending_writes()
	if day.is_empty():
		day = _local_date()
	var remaining := free_coins_remaining(day)
	if not SaveSchema.is_local_date(day) or remaining <= 0 or FREE_COINS_AMOUNT > MAX_COINS - balance():
		return false
	var next: Dictionary = _save.data.duplicate(true)
	next.coins += FREE_COINS_AMOUNT
	next.free_coins_date = day
	next.free_coins_claimed = SaveSchema.FREE_COINS_LIMIT - remaining + 1
	return await _commit(next)


func can_claim_win_bonus(win: WinBonus) -> bool:
	return win.amount > 0 and not win.claimed and win.amount <= MAX_COINS - balance()


func claim_win_bonus(win: WinBonus, granted: bool) -> bool:
	await _save.wait_for_pending_writes()
	if not can_claim_win_bonus(win):
		return false
	win.rewarded = win.rewarded or granted
	if not win.rewarded:
		return false
	# Reserve the claim while persistence is in flight. A failed write can be retried.
	win.claimed = true
	if not await _set_balance(balance() + win.amount):
		win.claimed = false
		return false
	return true


func earn(amount: int) -> bool:
	await _save.wait_for_pending_writes()
	return amount > 0 and amount <= MAX_COINS - balance() and await _set_balance(balance() + amount)


func spend(amount: int) -> bool:
	await _save.wait_for_pending_writes()
	return amount > 0 and amount <= balance() and await _set_balance(balance() - amount)


func _set_balance(value: int) -> bool:
	var snapshot: Dictionary = _save.data.duplicate(true)
	snapshot.coins = value
	return await _commit(snapshot)


func _commit(snapshot: Dictionary) -> bool:
	var previous := balance()
	if await _save.commit(snapshot) != OK:
		return false
	if snapshot.coins != previous:
		_events.coins_changed.emit(snapshot.coins)
	if snapshot.coins > previous:
		_events.coins_earned.emit()
	return true


func unlocked_level() -> int:
	return _save.data.unlocked_level


func best_moves(level: int) -> int:
	return _save.data.best_moves.get(str(level), -1)


func streak() -> int:
	return _save.data.streak


func stock(booster: StringName, level: int) -> int:
	var bonus: Dictionary = _save.data.bonus_boosters.get(str(level), {})
	return _save.data.boosters.get(String(booster), 0) + bonus.get(String(booster), 0)


func can_claim_booster_ad(level: int) -> bool:
	return not _save.data.booster_ad_levels.has(str(level))


func buy_booster(booster: StringName) -> bool:
	await _save.wait_for_pending_writes()
	var price: int = BOOSTER_COSTS[booster]
	if balance() < price or _save.data.boosters[String(booster)] == MAX_COINS:
		return false
	var next: Dictionary = _save.data.duplicate(true)
	next.coins -= price
	next.boosters[String(booster)] += 1
	return await _commit(next)


func use_booster(booster: StringName, level: int) -> bool:
	await _save.wait_for_pending_writes()
	if stock(booster, level) <= 0:
		return false
	var next: Dictionary = _save.data.duplicate(true)
	var id := str(level)
	var kind := String(booster)
	var bonus: Dictionary = next.bonus_boosters.get(id, {})
	if bonus.has(kind):
		bonus[kind] -= 1
		if bonus[kind] == 0:
			bonus.erase(kind)
		if bonus.is_empty():
			next.bonus_boosters.erase(id)
	else:
		next.boosters[kind] -= 1
	return await _commit(next)


func grant_booster_ad(booster: StringName, level: int, granted: bool) -> bool:
	await _save.wait_for_pending_writes()
	if not granted or not can_claim_booster_ad(level) or _save.data.boosters[String(booster)] == MAX_COINS:
		return false
	var next: Dictionary = _save.data.duplicate(true)
	next.boosters[String(booster)] += 1
	next.booster_ad_levels[str(level)] = true
	return await _commit(next)


func mark_retry(level: int) -> bool:
	await _save.wait_for_pending_writes()
	if _save.data.retry_levels.has(str(level)):
		return true
	var next: Dictionary = _save.data.duplicate(true)
	next.retry_levels[str(level)] = true
	return await _commit(next)


func record_loss(level: int) -> bool:
	await _save.wait_for_pending_writes()
	return await _break_streak(level, 0)


func purchase_continue(level: int) -> bool:
	await _save.wait_for_pending_writes()
	return balance() >= CONTINUE_COST and await _break_streak(level, CONTINUE_COST)


func _break_streak(level: int, price: int) -> bool:
	if price == 0 and streak() == 0 and _save.data.retry_levels.has(str(level)):
		return true
	var next: Dictionary = _save.data.duplicate(true)
	next.coins -= price
	next.streak = 0
	next.retry_levels[str(level)] = true
	return await _commit(next)


func record_win(level: int, used: int, left: int, clean: bool, win_bonus: WinBonus = null) -> Dictionary:
	await _save.wait_for_pending_writes()
	var id := str(level)
	var first := best_moves(level) < 0
	var next: Dictionary = _save.data.duplicate(true)
	var coins := mini(10 + 3 * left if first else 3, MAX_COINS - balance())
	var new_stars := int(first and next.stars_earned < Collection.BALANCE_LIMIT)
	next.coins += coins
	next.stars += new_stars
	next.stars_earned += new_stars
	next.best_moves[id] = used if first else mini(best_moves(level), used)
	next.unlocked_level = maxi(unlocked_level(), mini(level + 1, SaveSchema.LEVEL_COUNT))
	var bonus := &""
	if clean and not next.retry_levels.has(id):
		next.streak = mini(streak() + 1, MAX_COINS)
		if level < SaveSchema.LEVEL_COUNT:
			bonus = SaveSchema.BOOSTERS[mini(next.streak, 3) - 1]
			var next_id := str(level + 1)
			var pending: Dictionary = next.bonus_boosters.get(next_id, {})
			var kind := String(bonus)
			pending[kind] = mini(pending.get(kind, 0) + 1, MAX_COINS)
			next.bonus_boosters[next_id] = pending
	next.retry_levels.erase(id)
	var rewards := {"coins": coins, "stars": new_stars, "bonus": bonus}
	var treasure := Collection.treasure_for_level(level) if first else 0
	if treasure > 0 and not next.treasures.has(str(treasure)):
		next.treasures[str(treasure)] = true
		rewards["treasure"] = treasure
		var page := Collection.page_for_treasure(treasure)
		if Collection.collected_on_page(next.treasures, page) == Collection.PAGE_SIZE:
			Collection.grant_page_bonus(next)
			rewards["album_page"] = page + 1
	if not await _commit(next):
		return {}
	if win_bonus != null:
		win_bonus.amount = coins
	return rewards
