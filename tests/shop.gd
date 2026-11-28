extends RefCounted

const Schema := preload("res://scripts/autoload/save.gd")
const Wardrobe := preload("res://scripts/shop/wardrobe.gd")
const Purchases := preload("res://scripts/shop/purchases.gd")
const Monetization := preload("res://scripts/ads/monetization_config.gd")
const EconomyScript := preload("res://scripts/autoload/economy.gd")
const BridgeAds := preload("res://scripts/ads/bridge_ads.gd")
const KingActor := preload("res://ui/king_actor.gd")


class Advertisement extends RefCounted:
	@warning_ignore("unused_signal")
	signal banner_state_changed(state: String)
	signal rewarded_state_changed(state: String)
	@warning_ignore("unused_signal")
	signal interstitial_state_changed(state: String)

	var is_rewarded_supported := true
	var is_interstitial_supported := true
	var delay := 0
	var placement := ""

	func set_minimum_delay_between_interstitial(seconds: int) -> void:
		delay = seconds

	func show_rewarded(id: String) -> void:
		placement = id
		rewarded_state_changed.emit("opened")


static func run(check: Callable, tree: SceneTree) -> void:
	_test_migration(check)
	_test_host_and_purchases(check)
	var save := tree.root.get_node("Save")
	var economy := tree.root.get_node("Economy")
	await _test_cosmetics(check, tree, save, economy)
	await _test_rewards(check, tree.root.get_node("Ads"), economy, save)


static func _test_migration(check: Callable) -> void:
	var raw := {
		"version": 3, "coins": 122, "stars": 6, "stars_earned": 7, "stars_spent": 1,
		"castle": {"throne_hall": 1}, "treasures": {"1": true}, "best_moves": {"5": 2},
		"boosters": {"rewind": 2, "key": 3, "hammer": 1},
		"settings": {"language": "id", "calm_mode": true},
	}
	var data := Schema.migrate(raw)
	check.call(data.version == 5 and data.coins == 122 and data.stars == 6 and data.stars_earned == 7
			and data.stars_spent == 1 and data.castle == raw.castle and data.treasures == raw.treasures,
			"V3 to V5 preserves castle and album without paying an old prize again")
	check.call(data.best_moves.is_empty() and data.boosters == raw.boosters
			and data.settings.language == "id" and data.settings.calm_mode,
			"V5 clears old wins and preserves boosters and preferences")
	check.call(data.cosmetics_owned.is_empty() and data.cosmetics_equipped.is_empty()
			and data.free_coins_date.is_empty() and data.free_coins_claimed == 0 and not data.no_ads,
			"Legacy saves start in the default outfit with the full ad quota and no entitlement")
	data = Schema.migrate({
		"version": 4,
		"cosmetics_owned": {"sapphire": true, "silver": true, "cream": 1, "bad": true},
		"cosmetics_equipped": {"cape": "sapphire", "crown": "diamond", "fur": "cream"},
		"free_coins_date": "2028-02-29", "free_coins_claimed": 8, "no_ads": true,
	})
	check.call(data.cosmetics_owned == {"sapphire": true, "silver": true}
			and data.cosmetics_equipped == {"cape": "sapphire"} and data.no_ads,
			"V4 validates ownership, compatible equipped items and the No Ads flag")
	check.call(data.free_coins_date == "2028-02-29" and data.free_coins_claimed == 5
			and not Schema.is_local_date("2026-02-29") and not Schema.is_local_date("2026-11-00"),
			"Stored local dates and quotas are validated")


static func _test_host_and_purchases(check: Callable) -> void:
	check.call(Monetization.support_url() == "https://trakteer.id/velokity_project"
			and Monetization.support_link_allowed("mock", "game.example", [], false)
			and Monetization.support_link_allowed("", "game.example", [], false),
			"Direct web exposes the configured Trakteer URL, including without Bridge")
	check.call(Monetization.support_link_allowed("mock", "html-classic.itch.zone", ["oz.itch.io"], true),
			"An embedded itch.io export may show the support link")
	check.call(not Monetization.support_link_allowed("crazy_games", "assets.example", [], true)
			and not Monetization.support_link_allowed("playgama", "assets.example", [], false)
			and not Monetization.support_link_allowed("mock", "cdn.example", ["www.crazygames.com"], true)
			and not Monetization.support_link_allowed("", "www.playgama.com", [], false)
			and not Monetization.support_link_allowed("", "game.example", ["other.example"], true),
			"Known portals and unknown embedded hosts hide support links")
	check.call(Monetization.banner_fits_viewport(600, 500) and not Monetization.banner_fits_viewport(599, 300)
			and not Monetization.banner_fits_viewport(720, 1280) and not Monetization.banner_fits_viewport(600, 600),
			"Banners require landscape and at least 600 CSS pixels")
	var iap := Purchases.new()
	for product in [Purchases.COIN_PACK, Purchases.NO_ADS, &"unknown"]:
		check.call(not iap.is_available(product) and not iap.request(product),
				"The purchase interface does not charge or activate %s" % product)


static func _test_cosmetics(check: Callable, tree: SceneTree, save: Node, economy: Node) -> void:
	save.data = Schema.defaults()
	var prices := {"cape": [0, 300, 600, 1000, 1800],
		"crown": [0, 250, 500, 1000, 2000], "fur": [0, 400, 800, 1400, 2500]}
	check.call(not await economy.buy_cosmetic("cape", "sapphire")
			and not await economy.equip_cosmetic("cape", "sapphire")
			and not await economy.equip_cosmetic("crown", "royal_red"),
			"Insufficient funds, unearned items and items for other slots are rejected")
	await economy.earn(20_000)
	for slot in Wardrobe.SLOTS:
		var rows: Array = Wardrobe.ITEMS[slot]
		check.call(rows.map(func(row: Array) -> int: return row[1]) == prices[slot], "Exact prices for %s" % slot)
		for index in rows.size():
			var id: String = rows[index][0]
			var before: int = economy.balance()
			check.call(Wardrobe.has_aura(slot, id) == (index == rows.size() - 1), "Only the top %s item has an aura" % slot)
			if index == 0:
				check.call(economy.owns_cosmetic(slot, id) and not await economy.buy_cosmetic(slot, id)
						and economy.balance() == before, "Default %s is available without charge" % slot)
			else:
				check.call(await economy.buy_cosmetic(slot, id) and economy.owns_cosmetic(slot, id)
						and economy.balance() == before - rows[index][1]
						and not await economy.buy_cosmetic(slot, id), "Each %s purchase charges once" % id)
				check.call(await economy.equip_cosmetic(slot, id) and economy.outfit().get(slot) == id,
						"An owned cosmetic equips on its slot")
	var full := {"cape": "golden_silk", "crown": "sun_crown", "fur": "golden_shaded"}
	check.call(save.load_game() == OK and economy.outfit() == full, "All three equipped cosmetics survive reload")
	var actor := KingActor.new()
	tree.root.add_child(actor)
	check.call(actor._auras.size() == 3 and actor._sprite.material != null, "The shared King actor loads all three premium pieces")
	actor.preview_outfit({"fur": "lilac"})
	check.call(actor._auras.is_empty() and economy.outfit() == full, "Preview changes visuals without saving")
	check.call(await economy.equip_cosmetic("cape", "") and not economy.outfit().has("cape")
			and economy.owns_cosmetic("cape", "golden_silk"), "Unequipping restores the default and retains ownership")
	actor.free()


static func _test_rewards(check: Callable, ads: Node, economy: Node, save: Node) -> void:
	save.data = Schema.defaults()
	var ad := Advertisement.new()
	var previous = ads._provider
	var adapter := BridgeAds.new(ad, null)
	ads.set_provider(adapter)
	check.call(ad.delay == 90, "Bridge owns a minimum 90-second interstitial delay")

	var win := EconomyScript.WinBonus.new()
	var reward: Dictionary = await economy.record_win(5, 1, 3, true, win)
	var earned: int = economy.balance()
	check.call(win.amount == 19 and reward.get("treasure") == 1 and earned == 19,
			"A saved victory prepares a bonus for its base coins")
	check.call(ads.request_rewarded(ads.DOUBLE_COINS) and ad.placement == "double_coins", "Double coins routes through Bridge")
	ad.rewarded_state_changed.emit("closed")
	var result: Array = await ads.rewarded_finished
	check.call(not await economy.claim_win_bonus(win, result[1]) and economy.balance() == earned,
			"Closing without rewarded pays nothing")
	ads.request_rewarded(ads.DOUBLE_COINS)
	ad.rewarded_state_changed.emit("rewarded")
	check.call(economy.balance() == earned and not win.claimed, "No coins are paid while the ad is open")
	ad.rewarded_state_changed.emit("closed")
	result = await ads.rewarded_finished
	check.call(result == [ads.DOUBLE_COINS, true] and await economy.claim_win_bonus(win, result[1])
			and economy.balance() == earned * 2 and economy.stars() == 1 and economy.treasures().size() == 1,
			"Bridge reward doubles only the win coins")
	check.call(not await economy.claim_win_bonus(win, true) and economy.balance() == earned * 2,
			"A victory cannot pay the double bonus again")

	save.data.no_ads = true
	check.call(not ads.request_interstitial_after_result(30) and ads.supports_rewarded(),
			"No Ads disables interstitials while keeping optional rewards")
	ads.set_provider(previous)
	var day := "2026-11-30"
	check.call(economy.free_coins_remaining(day) == 5 and not await economy.claim_free_coins(false, day),
			"A failed Free Coins ad preserves the full quota")
	var before: int = economy.balance()
	for count in range(1, 6):
		check.call(await economy.claim_free_coins(true, day) and economy.free_coins_remaining(day) == 5 - count
				and economy.balance() == before + count * 25, "Rewarded Free Coins pays exactly 25 and consumes one chance")
	check.call(not await economy.claim_free_coins(true, day) and save.load_game() == OK
			and economy.free_coins_remaining(day) == 0 and save.data.no_ads, "Daily cap and entitlement survive save and reload")
	check.call(economy.free_coins_remaining("2026-12-01") == 5
			and await economy.claim_free_coins(true, "2026-12-01") and save.data.free_coins_claimed == 1
			and save.data.free_coins_date == "2026-12-01", "A new local date resets the daily cap")
