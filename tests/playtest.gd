extends RefCounted

const Schema := preload("res://scripts/autoload/save.gd")
const Haptics := preload("res://scripts/juice/haptics.gd")
const MapScroll := preload("res://ui/map_scroll.gd")
const FurRamp := preload("res://scripts/shop/fur_ramp.gd")
const King := preload("res://ui/king_actor.gd")


static func run(check: Callable, tree: SceneTree) -> void:
	_test_scroll(check)
	_test_haptics(check)
	_test_fur(check, tree)
	await _test_boosters(check, tree)


static func _test_boosters(check: Callable, tree: SceneTree) -> void:
	var save := tree.root.get_node("Save")
	var economy := tree.root.get_node("Economy")
	save.data = Schema.defaults()
	await economy.earn(300)
	var game: Control = load("res://scenes/ring_game.tscn").instantiate()
	tree.root.add_child(game)
	check.call(game._use_buttons.size() == 3 and game._use_buttons[&"rewind"].stock == 1
			and game._use_buttons[&"key"].stock == 1 and game._use_buttons[&"hammer"].stock == 1,
			"One stocked button per booster")
	await game._press_booster(&"key")
	check.call(game._selected_booster == &"key" and game._tip_left > 0 and game._hint.text == game._booster_tip
			and economy.stock(&"key", 1) == 1, "First tap describes the key and arms it without spending")
	await game._press_booster(&"key")
	check.call(game._selected_booster == &"" and economy.stock(&"key", 1) == 1, "Second tap cancels the key")
	for kind in Schema.BOOSTERS:
		await economy.use_booster(kind, 1)
	game._refresh_interface()
	for kind in Schema.BOOSTERS:
		var price: int = economy.BOOSTER_COSTS[kind]
		var balance: int = economy.balance()
		check.call(game._use_buttons[kind].stock == 0 and game._use_buttons[kind].buy_text.contains(str(price)),
				"Depleted button displays its exact purchase price")
		await game._press_booster(kind)
		check.call(economy.balance() == balance - price and economy.stock(kind, 1) == 1 and game._use_buttons[kind].stock == 1,
				"The same button buys one without consuming it")
	game.free()


static func _test_scroll(check: Callable) -> void:
	var scroll := MapScroll.new()
	scroll.limit = 900
	scroll.jump(400)
	scroll.begin(Vector2(40, 40))
	scroll.move(Vector2(40, 51), 0.02)
	check.call(scroll.finish(Vector2(40, 51), 0.0) and scroll.offset == 400, "Movement under twelve pixels remains a tap")
	scroll.begin(Vector2(40, 40))
	scroll.move(Vector2(40, 52), 0.02)
	check.call(not scroll.finish(Vector2(40, 52), 0.0) and scroll.offset == 388, "At twelve pixels the map scrolls instead of opening a level")
	scroll.coast(0.1)
	check.call(scroll.offset < 388 and scroll.velocity < 0.0, "A fast release continues scrolling")
	scroll.wheel(-1)
	check.call(scroll.offset < 300 and scroll.velocity == 0.0, "The mouse wheel moves the map and stops a fling")
	scroll.wheel(-20)
	check.call(scroll.offset == 0.0, "The top of the map clamps cleanly")
	scroll.begin(Vector2.ZERO)
	scroll.move(Vector2(0, -20), 0.02)
	scroll.finish(Vector2(0, -20), 0.20)
	check.call(scroll.velocity == 0.0 and scroll.offset == 20.0, "Holding still before release prevents a fling")


static func _test_haptics(check: Callable) -> void:
	check.call(Haptics.pattern(&"tick", false, true) == [25] and Haptics.pattern(&"pop", false, true) == [40],
			"Turn and pop use distinct haptic durations")
	check.call(Haptics.pattern(&"win", false, true) == [60, 40, 60], "Win is a pulse, pause, and pulse")
	check.call(Haptics.pattern(&"preview", true, true) == [60] and Haptics.pattern(&"preview", false, false).is_empty(),
			"Enabling vibration gives a sixty-millisecond preview even in Calm Mode")
	check.call(Haptics.pattern(&"win", true, true).is_empty() and Haptics.pattern(&"tick", false, false).is_empty(),
			"Calm Mode and the vibration setting suppress gameplay pulses")


static func _test_fur(check: Callable, tree: SceneTree) -> void:
	var source: Image = load("res://art/source/velokity/king_idle.png").get_image()
	var white := source.get_pixel(498, 254)
	var iris := source.get_pixel(323, 164)
	var fur := source.get_pixel(414, 410)
	var king := King.new()
	tree.root.add_child(king)
	king.preview_outfit({"fur": "golden_shaded"})
	var shader: ShaderMaterial = king._sprite.material
	var threshold: Vector2 = shader.get_shader_parameter("white_threshold")
	check.call(white.v > threshold.x and white.s < threshold.y,
			"The real ermine sample meets the shader's white protection")
	check.call(iris.h < 0.17 and iris.s > 0.25, "The real iris sample is copper rather than blue fur")
	var luminance := fur.r * 0.2126 + fur.g * 0.7152 + fur.b * 0.0722
	var ramp: Texture2D = shader.get_shader_parameter("fur_ramp")
	var recolored := ramp.get_image().get_pixel(roundi(luminance * 255.0), 0)
	check.call(shader.get_shader_parameter("fur_enabled") and recolored.h * 360.0 >= 30.0 and recolored.h * 360.0 <= 45.0,
			"The uploaded Golden Shaded ramp maps a real fur sample to 30–45 degrees")
	check.call(FurRamp.sample("golden_shaded", 0.16) == Color8(96, 66, 34)
			and FurRamp.sample("golden_shaded", 0.55) == Color8(206, 158, 88)
			and FurRamp.sample("golden_shaded", 0.88) == Color8(250, 226, 170),
			"Golden Shaded uses the intended dark, mid and light stops")
	king.free()
