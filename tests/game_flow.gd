extends RefCounted

const Attempt := preload("res://scripts/rings/ring_attempt.gd")
const Catalog := preload("res://scripts/rings/level_catalog.gd")
const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const SaveSchema := preload("res://scripts/autoload/save.gd")
const FakeAds := preload("res://scripts/ads/fake_ads.gd")


static func run(check: Callable, tree: SceneTree) -> void:
	_test_migration(check)
	_test_attempt(check)
	await _test_transactions(check, tree)


static func _test_migration(check: Callable) -> void:
	var migrated := SaveSchema.migrate({"version": 1, "coins": 74, "stars": 3, "settings": {"sound": false}})
	check.call(migrated.version == 6 and migrated.coins == 74 and migrated.stars == 3
			and not migrated.settings.sound, "Migration preserves v1 currency and preferences")
	check.call(migrated.unlocked_level == 1 and migrated.best_moves.is_empty() and migrated.streak == 0
			and migrated.boosters == {"rewind": 1, "key": 1, "hammer": 1}, "Migration initializes v2 progress and stock")
	var data := SaveSchema.migrate({"version": 5, "unlocked_level": 102.0, "streak": 2.0,
		"best_moves": {"1": 0.0, "2": 5.0, "101": 0, "4": -1},
		"boosters": {"rewind": 0.0, "key": -1, "hammer": 9.0},
		"bonus_boosters": {"3": {"key": 1.0, "bad": 3}, "4": "invalid"}, "booster_ad_levels": {"3": true, "4": 1},
		"retry_levels": {"2": true, "3": false}})
	check.call(data.unlocked_level == 100 and data.best_moves == {"1": 0, "2": 5} and data.streak == 2,
			"Reload sanitizes progress and accepts zero-step wins")
	check.call(data.boosters == {"rewind": 0, "key": 1, "hammer": 9}
			and data.bonus_boosters == {"3": {"key": 1}} and data.booster_ad_levels == {"3": true}
			and data.retry_levels == {"2": true}, "Reload preserves valid stock and per-level flags")


static func _test_attempt(check: Callable) -> void:
	var board := Puzzle.new([
		Puzzle.Ring.new(Vector2(154, 253), 108, [Vector2(deg_to_rad(-28), deg_to_rad(70))], 10),
		Puzzle.Ring.new(Vector2(300, 143), 103, [Vector2(deg_to_rad(-36), deg_to_rad(66))], 4),
		Puzzle.Ring.new(Vector2(446, 253), 108, [Vector2(deg_to_rad(-29), deg_to_rad(42))]),
		Puzzle.Ring.new(Vector2(300, 363), 103, [Vector2(deg_to_rad(-25), deg_to_rad(57))], 7),
	], [Vector2i(0, 1)], 3)
	var attempt := Attempt.new(board)
	check.call(not attempt.rewind(), "Rewind needs a player turn")
	attempt.turn(0, 1)
	board.pop_wave()
	check.call(board.remaining == [2, 3], "Gear turn pops both rings in the fixture")
	check.call(attempt.rewind() and board.remaining == [0, 1, 2, 3] and board.rings[0].step == 10
			and board.rings[1].step == 4 and board.moves_left == 3 and attempt.moves_used == 0 and attempt.used_booster,
			"Rewind returns popped rings, both gear rotations and one move")
	check.call(board.key_offset(0) == 1 and attempt.use_key(0) and 0 in board.pending
			and board.rings[1].step == 4 and board.moves_left == 3, "Key finds the closest release without spending a move")
	_settle(board)
	if board.status == Puzzle.Status.PLAYING:
		var chosen := board.remaining[0]
		check.call(attempt.use_hammer(chosen) and board.pending == [chosen] and board.moves_left == 3,
				"Hammer queues a chosen ring in the normal release wave")
		_settle(board)
		check.call(chosen not in board.remaining, "Hammer releases its ring and resolves cascades")
	else:
		check.call(false, "Hammer fixture has live rings after using the key")

	var blocked := Puzzle.new([
		Puzzle.Ring.new(Vector2.ZERO, 5, []), Puzzle.Ring.new(Vector2(6, 0), 5, []),
	], [], 1)
	attempt = Attempt.new(blocked)
	check.call(not attempt.use_key(0) and blocked.rings[0].step == 0 and blocked.moves_left == 1,
			"Key leaves an impossible target unchanged")
	check.call(attempt.turn(0, 1) and blocked.status == Puzzle.Status.LOST and attempt.can_continue(),
			"Continue is offered at loss")
	check.call(attempt.continue_run() and blocked.moves_left == 5 and blocked.status == Puzzle.Status.PLAYING,
			"Continue gives exactly five moves on the same board")
	check.call(attempt.rewind() and blocked.moves_left == 6 and attempt.moves_used == 0,
			"Rewind still returns a move after a continue")
	for index in 6:
		attempt.turn(0, 1)
	check.call(blocked.status == Puzzle.Status.LOST and not attempt.continue_run(), "Only one continue per attempt")
	check.call(attempt.claim_result_exit() and not attempt.claim_result_exit(), "One interstitial request per result exit")
	var retried := Attempt.new(Catalog.create_puzzle(Catalog.load_levels()[0]))
	check.call(not retried.used_continue and retried.moves_used == 0 and retried.puzzle.moves_left == 4,
			"Retry creates a fresh attempt with the original budget")


static func _settle(board: Puzzle) -> void:
	while board.status == Puzzle.Status.RESOLVING:
		board.pop_wave()


static func _test_transactions(check: Callable, tree: SceneTree) -> void:
	var save := tree.root.get_node("Save")
	var economy := tree.root.get_node("Economy")
	var ads := tree.root.get_node("Ads")
	save.data = SaveSchema.defaults()
	var reward: Dictionary = await economy.record_win(1, 1, 3, true)
	check.call(reward == {"coins": 19, "stars": 1, "bonus": &"rewind"} and economy.balance() == 19
			and economy.stars() == 1 and economy.best_moves(1) == 1 and economy.unlocked_level() == 2,
			"First clear awards the formula, star, best moves and next unlock")
	check.call(economy.stock(&"rewind", 1) == 1 and economy.stock(&"rewind", 2) == 2,
			"Streak bonus is scoped to the next level")
	check.call(await economy.use_booster(&"rewind", 2) and economy.stock(&"rewind", 2) == 1
			and economy.stock(&"rewind", 1) == 1, "Use consumes the level bonus before regular stock")
	reward = await economy.record_win(2, 2, 2, true)
	check.call(reward.bonus == &"key" and economy.streak() == 2, "Second first-try win grants a key")
	reward = await economy.record_win(3, 2, 0, true)
	check.call(reward.bonus == &"hammer" and economy.streak() == 3, "Third first-try win grants a hammer")
	reward = await economy.record_win(4, 2, 0, true)
	check.call(reward.bonus == &"hammer" and economy.streak() == 4, "Longer streaks keep granting hammers")
	reward = await economy.record_win(1, 0, 4, true)
	check.call(reward.coins == 3 and reward.stars == 0 and economy.best_moves(1) == 0 and economy.streak() == 5,
			"A clean replay pays three coins, improves best moves and advances streak")
	check.call(economy.stock(&"hammer", 2) == 2, "A clean replay grants its bonus to the following level")
	check.call(await economy.record_loss(5) and economy.streak() == 0, "Loss resets the streak")
	reward = await economy.record_win(5, 2, 0, true)
	check.call(reward.stars == 1 and reward.bonus == &"" and economy.streak() == 0,
			"A first clear after Retry pays the first-clear reward without advancing streak")
	check.call(await economy.mark_retry(6), "An early restart marks the level as retried")
	reward = await economy.record_win(6, 2, 0, true)
	check.call(reward.bonus == &"" and economy.streak() == 0, "Early restart also disqualifies streak")
	await economy.record_win(7, 2, 0, true)

	var coins: int = economy.balance()
	check.call(await economy.purchase_continue(8) and economy.balance() == coins - 60 and economy.streak() == 0,
			"Coin continue charges sixty and breaks the streak in one transaction")
	await economy.spend(economy.balance())
	check.call(not await economy.purchase_continue(8) and not await economy.buy_booster(&"rewind"),
			"Insufficient funds block continue and purchases")
	await economy.earn(240)
	for kind in [&"rewind", &"key", &"hammer"]:
		var price: int = economy.BOOSTER_COSTS[kind]
		coins = economy.balance()
		var stock: int = economy.stock(kind, 1)
		check.call(await economy.buy_booster(kind) and economy.balance() == coins - price
				and economy.stock(kind, 1) == stock + 1, "Price and stock change together for %s" % kind)

	var provider := FakeAds.new()
	var original_provider = ads._provider
	ads.set_provider(provider)
	provider.grant_rewards = false
	check.call(ads.request_rewarded(&"booster"), "Rewarded booster can be requested through Ads")
	var outcome: Array = await ads.rewarded_finished
	check.call(not await economy.grant_booster_ad(&"key", 1, outcome[1]), "Unrewarded ad gives no booster")
	provider.grant_rewards = true
	ads.request_rewarded(&"booster")
	outcome = await ads.rewarded_finished
	check.call(await economy.grant_booster_ad(&"key", 1, outcome[1])
			and not await economy.grant_booster_ad(&"key", 1, true),
			"A rewarded booster is granted only once per level")
	var before: int = economy.balance()
	ads.request_rewarded(&"continue")
	outcome = await ads.rewarded_finished
	var blocked := Puzzle.new([Puzzle.Ring.new(Vector2.ZERO, 5, []), Puzzle.Ring.new(Vector2(6, 0), 5, [])], [], 0)
	var attempt := Attempt.new(blocked)
	check.call(outcome[0] == &"continue" and outcome[1] and await economy.record_loss(8)
			and attempt.continue_run() and blocked.moves_left == 5 and economy.balance() == before,
			"Rewarded continue gives five moves without a coin charge")
	ads.set_provider(original_provider)
	check.call(save.load_game() == OK and economy.unlocked_level() == 8 and economy.best_moves(1) == 0
			and not economy.can_claim_booster_ad(1), "Progress, best moves and ad caps survive reload")
