extends SceneTree

const AudioTests := preload("res://tests/audio.gd")
const SaveSchema := preload("res://scripts/autoload/save.gd")
const RingCoreTests := preload("res://tests/ring_core.gd")
const KingJuiceTests := preload("res://tests/king_juice.gd")
const GameFlowTests := preload("res://tests/game_flow.gd")
const CollectionTests := preload("res://tests/collection.gd")
const ShopTests := preload("res://tests/shop.gd")
const PlaytestTests := preload("res://tests/playtest.gd")
const MechanicsTests := preload("res://tests/mechanics.gd")
const RingWeaveTests := preload("res://tests/ring_weave.gd")
const RingFeelTests := preload("res://tests/ring_feel.gd")
const TEST_SAVE := "user://foundation-test-save.json"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save := root.get_node("Save")
	var settings := root.get_node("Settings")
	var economy := root.get_node("Economy")
	var analytics := root.get_node("Analytics")
	var ads := root.get_node("Ads")

	check(SaveSchema.defaults().version == 6, "Save schema version")
	check(SaveSchema.BRIDGE_KEY == "velokity-ring-kingdom-save", "Storage is isolated from the sister game")
	var migrated := SaveSchema.migrate({
		"coins": 31.0, "stars": -1, "settings": {"language": "id", "music_volume": 101, "calm_mode": true},
	})
	check(migrated.coins == 31 and migrated.stars == 0, "Migration sanitizes balances")
	check(migrated.settings.language == "id" and migrated.settings.calm_mode, "Migration retains valid preferences")
	check(migrated.settings.music_volume == 100, "Migration rejects volume overflow")
	check(SaveSchema.migrate({"version": 7}).is_empty(), "Migration rejects future schema")

	var original_path: String = save.storage_path
	var original_data: Dictionary = save.data
	save.storage_path = TEST_SAVE
	save.data = SaveSchema.defaults()
	check(await economy.earn(30), "Coins can be earned")
	check(not await economy.spend(31), "Overspend is rejected")
	check(await economy.spend(5) and economy.balance() == 25, "Valid spend changes balance")
	check(economy.stars() == 0, "Coin operations preserve stars")
	check(await settings.set_value("language", "id"), "Indonesian preference can be set")
	check(TranslationServer.translate("TITLE_TAGLINE") == "Teka-teki cincin kerajaan", "Indonesian translation is loaded")
	check(await settings.set_value("language", "en"), "English preference can be set")
	check(TranslationServer.translate("TITLE_TAGLINE") == "A royal ring puzzle", "English translation is loaded")
	check(save.load_game() == OK and economy.balance() == 25, "Saved balance round-trips")
	check(not await settings.set_value("language", "xx"), "Unsupported locale is rejected")
	check(ads.supports_rewarded(), "Native development uses FakeAds")
	check(not ads.request_interstitial_after_result(1), "FakeAds protects early sessions")
	check(not ads.request_rewarded(&"unknown"), "Unknown ad placements are rejected")
	analytics.record(&"puzzle_started")
	analytics.record(&"unknown")
	check(analytics.count(&"puzzle_started") == 1 and analytics.count(&"unknown") == 0, "Analytics is a local allowlisted counter")
	await AudioTests.run(check, self)
	await GameFlowTests.run(check, self)
	await CollectionTests.run(check, self)
	await ShopTests.run(check, self)
	await PlaytestTests.run(check, self)
	MechanicsTests.run(check)
	RingWeaveTests.run(check, self)
	DirAccess.remove_absolute(TEST_SAVE)
	save.storage_path = original_path
	save.data = original_data
	RingCoreTests.run(check)
	RingFeelTests.run(check, self)
	KingJuiceTests.run(check, self)
	print("Game tests: %d passed, %d failed" % [_checks - _failures, _failures])
	quit(1 if _failures else 0)


func check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)
