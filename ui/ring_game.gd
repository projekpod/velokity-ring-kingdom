extends Control

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Catalog := preload("res://scripts/rings/level_catalog.gd")
const Attempt := preload("res://scripts/rings/ring_attempt.gd")
const Flow := preload("res://ui/flow_screen.gd")
const Motion := preload("res://scripts/rings/ring_motion.gd")
const KING_IDLE := preload("res://art/source/velokity/king_idle.png")
const KING_BLINK := preload("res://art/source/velokity/king_idle_blink.png")

const PAGE_SIZE := Vector2(720, 1280)
const BOARD := Rect2(60, 430, 600, 530)
const INK := Color("#171229")
const GOLD := Color("#efc477")
const CREAM := Color("#fff1d9")
const RING_COLORS := [Color("#e7ab53"), Color("#e86875"), Color("#69b8ee"), Color("#b389e3"), Color("#6dd5b2")]
const BOOSTER_NAMES := {&"rewind": "BOOST_REWIND", &"key": "BOOST_KEY", &"hammer": "BOOST_HAMMER"}
const HIT_RADIUS := 54.0
const DRAG_SLOP := 12.0
const POP_DELAY := 0.30
# Rings glide like a metal pipe in a groove: a spring eases the drawn angle to
# the logical step. Slightly underdamped for a small detent bounce.
const SPRING := 14.0
const SPRING_DRAG := 30.0
const DAMPING := 0.78
const SETTLED_STEPS := 0.02
const DRAG_RESIST := 0.45
const MOUSE_POINTER := -1
const NO_POINTER := -2

var _puzzle: Puzzle
var _levels: Array
var _level_index := 0
var _level_label: Label
var _coin_label: Label
var _streak_label: Label
var _back_button: Button
var _result_detail: Label
var _result_bonus: Label
var _continue_coins: Button
var _continue_ad: Button
var _booster_ad: Button
var _attempt: Attempt
var _busy := false
var _result_saved := false
var _rewards: Dictionary = {}
var _message := ""
var _selected_booster := &""
var _use_buttons: Dictionary = {}
var _buy_buttons: Dictionary = {}
var _appearing: Dictionary = {}
var _hammered := -1
var _restart_button: Button
var _result_button: Button
var _origin := Vector2.ZERO
var _layout := Control.new()
var _king := TextureRect.new()
var _background := GradientTexture2D.new()
var _moves: Label
var _result: Label
var _detail: Label
var _hint: Label
var _pop_left := 0.0
var _blink_left := 0.0

var _pointer := NO_POINTER
var _pressed_ring := -1
var _press_position: Vector2
var _previous_angle: float
var _drag_angle: float
var _drag_steps: int
var _dragging: bool
var _shown: Array[float] = []
var _speed: Array[float] = []
var _live: Array[float] = []


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	gradient.colors = PackedColorArray([Color("#432a4b"), Color("#432a4b"), INK])
	_background.gradient = gradient
	_background.width = 256
	_background.height = 256
	_background.fill = GradientTexture2D.FILL_RADIAL
	_background.fill_from = Vector2(0.5, 0.5)
	_background.fill_to = Vector2(0.5, 0.0)
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout)
	_back_button = _add_button("FLOW_MAP", Rect2(36, 31, 202, 108), _go_back)
	_restart_button = _add_button("PUZZLE_RESTART", Rect2(482, 31, 202, 108), _restart)
	_add_label(tr("PUZZLE_TITLE"), Rect2(38, 148, 644, 76), 44, CREAM)
	_level_label = _add_label("", Rect2(49, 278, 177, 58), 25, GOLD)
	_moves = _add_label("", Rect2(438, 278, 233, 58), 25, CREAM)
	_coin_label = _add_label("", Rect2(438, 344, 233, 42), 23, GOLD)
	_streak_label = _add_label("", Rect2(49, 337, 177, 48), 23, GOLD)
	_result = _add_label("", Rect2(128, 580, 464, 72), 46, CREAM)
	_result_detail = _add_label("", Rect2(122, 652, 476, 58), 26, CREAM)
	_result_bonus = _add_label("", Rect2(122, 721, 476, 75), 25, GOLD)
	_detail = _add_label("", Rect2(38, 961, 644, 48), 24, CREAM)
	_hint = _add_label("", Rect2(38, 1006, 644, 53), 20, GOLD)
	_result_button = _add_button("LEVEL_NEXT", Rect2(217, 1072, 286, 108), _continue_from_result)
	_continue_coins = _add_button("", Rect2(135, 719, 450, 98), _claim_continue.bind(false))
	_continue_coins.text = tr("CONTINUE_COINS") % Economy.CONTINUE_COST
	_continue_ad = _add_button("CONTINUE_AD", Rect2(135, 827, 450, 98), _claim_continue.bind(true))
	_booster_ad = _add_button("", Rect2(249, 31, 222, 108), _claim_booster_ad)
	_booster_ad.add_theme_font_size_override("font_size", 20)
	_booster_ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for index in Save.BOOSTERS.size():
		var kind: StringName = Save.BOOSTERS[index]
		var x := 36.0 + index * 220.0
		var use := _add_button("", Rect2(x, 1062, 208, 96), _select_booster.bind(kind))
		_use_buttons[kind] = use
		var buy := _add_button("", Rect2(x, 1164, 208, 96), _buy_booster.bind(kind))
		buy.text = tr("BOOST_PRICE") % Economy.BOOSTER_COSTS[kind]
		_buy_buttons[kind] = buy

	_king.texture = KING_IDLE
	_king.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_king.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_king.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_king.position = Vector2(255, 226)
	_king.size = Vector2(210, 210)
	_layout.add_child(_king)
	_blink_left = randf_range(3.0, 6.0)

	resized.connect(_place_layout)
	_place_layout()
	_levels = Catalog.load_levels()
	if _levels.is_empty():
		for child in _layout.get_children():
			if child not in [_back_button, _detail]:
				child.hide()
		_detail.text = tr("LEVEL_UNAVAILABLE")
		return
	var requested: int = get_tree().get_meta(&"ring_level", 1)
	get_tree().remove_meta(&"ring_level")
	var max_level := _levels.size() if Flow.qa_enabled() else Economy.unlocked_level()
	_level_index = clampi(requested, 1, max_level) - 1
	_start_level()


func _place_layout() -> void:
	_origin = (size - PAGE_SIZE) / 2.0
	_layout.position = _origin
	queue_redraw()


func _add_label(text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_layout.add_child(label)
	return label


func _add_button(key: String, rect: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.position = rect.position
	button.custom_minimum_size = rect.size
	Flow.style_button(button)
	button.pressed.connect(action)
	_layout.add_child(button)
	return button


func _go_back() -> void:
	if _busy or _pointer != NO_POINTER:
		return
	_set_busy(true)
	Audio.play_effect(&"button")
	await _leave_result()
	get_tree().change_scene_to_file("res://scenes/kingdom_map.tscn")


func _restart() -> void:
	if _busy or _pointer != NO_POINTER:
		return
	_set_busy(true)
	if not await Economy.mark_retry(_level_index + 1):
		_message = tr("FLOW_SAVE_FAILED")
		_set_busy(false)
		return
	Audio.play_effect(&"button")
	_start_level()


func _start_level() -> void:
	_pointer = NO_POINTER
	_attempt = Attempt.new(Catalog.create_puzzle(_levels[_level_index]))
	_puzzle = _attempt.puzzle
	_busy = false
	_selected_booster = &""
	_message = ""
	_rewards.clear()
	_result_saved = false
	_attempt.result_exit_claimed = false
	_level_label.text = tr("LEVEL_NUMBER") % (_level_index + 1)
	_shown.clear()
	_speed.clear()
	_live.clear()
	_appearing.clear()
	_hammered = -1
	for ring in _puzzle.rings:
		_shown.append(float(ring.step))
		_speed.append(0.0)
		_live.append(0.0)
	Analytics.record(&"puzzle_started")
	_update_board()


func _continue_from_result() -> void:
	if _busy or not _is_result():
		return
	if not _result_saved:
		await _save_result()
		return
	_set_busy(true)
	Audio.play_effect(&"button")
	await _leave_result()
	if _puzzle.status == Puzzle.Status.WON:
		if _level_index + 1 >= _levels.size():
			get_tree().change_scene_to_file("res://scenes/kingdom_map.tscn")
			return
		_level_index += 1
	_start_level()


func _leave_result() -> void:
	if _is_result() and _attempt.claim_result_exit() and Ads.request_interstitial_after_result(_level_index + 1):
		await Ads.interstitial_closed


func _is_result() -> bool:
	return _puzzle != null and _puzzle.status in [Puzzle.Status.WON, Puzzle.Status.LOST]


func _save_result() -> void:
	_set_busy(true)
	if _puzzle.status == Puzzle.Status.WON:
		_rewards = await Economy.record_win(_level_index + 1, _attempt.moves_used, _puzzle.moves_left, not _attempt.used_continue)
		_result_saved = not _rewards.is_empty()
	else:
		_result_saved = await Economy.record_loss(_level_index + 1)
	_message = "" if _result_saved else tr("FLOW_SAVE_FAILED")
	_set_busy(false)


func _claim_continue(rewarded: bool) -> void:
	if _busy or not _attempt.can_continue():
		return
	_set_busy(true)
	var granted: bool
	if rewarded:
		granted = await _watch_ad(&"continue") and await Economy.record_loss(_level_index + 1)
	else:
		granted = await Economy.purchase_continue(_level_index + 1)
	if granted:
		await _leave_result()
		_attempt.continue_run()
		_attempt.result_exit_claimed = false
		_result_saved = false
		_message = ""
		Analytics.record(&"puzzle_continued")
		_update_board()
	else:
		_message = tr("BOOST_AD_FAILED" if rewarded else "FLOW_SAVE_FAILED")
	_set_busy(false)


func _watch_ad(placement: StringName) -> bool:
	if not Ads.request_rewarded(placement):
		return false
	var outcome: Array = await Ads.rewarded_finished
	return outcome[0] == placement and outcome[1]


func _claim_booster_ad() -> void:
	var level := _level_index + 1
	if _busy or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING or not Economy.can_claim_booster_ad(level):
		return
	var booster := _ad_booster()
	_set_busy(true)
	var granted := await _watch_ad(&"booster")
	var saved := await Economy.grant_booster_ad(booster, level, granted)
	_message = "" if saved else tr("FLOW_SAVE_FAILED" if granted else "BOOST_AD_FAILED")
	_set_busy(false)


func _ad_booster() -> StringName:
	var lowest: StringName = Save.BOOSTERS[0]
	for booster: StringName in Save.BOOSTERS:
		if Economy.stock(booster, _level_index + 1) < Economy.stock(lowest, _level_index + 1):
			lowest = booster
	return lowest


func _buy_booster(booster: StringName) -> void:
	if _busy or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING:
		return
	_set_busy(true)
	var bought := await Economy.buy_booster(booster)
	_message = "" if bought else tr("FLOW_SAVE_FAILED")
	_set_busy(false)


func _select_booster(booster: StringName) -> void:
	if _busy or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING or Economy.stock(booster, _level_index + 1) == 0:
		return
	if booster == &"rewind":
		await _use_booster(booster)
	else:
		_selected_booster = &"" if _selected_booster == booster else booster
		_message = ""
		_refresh_interface()


func _use_booster(booster: StringName, ring_id := -1) -> void:
	if _busy or _puzzle.status != Puzzle.Status.PLAYING:
		return
	if booster == &"rewind" and not _attempt.can_rewind():
		_message = tr("BOOST_NO_REWIND")
		_refresh_interface()
		return
	if booster == &"key" and _puzzle.key_offset(ring_id) == 0:
		_speed[ring_id] = 5.0 if Settings.get_value("calm_mode") else 14.0
		Settings.vibrate_for_mistake()
		Audio.play_effect(&"ring_tick")
		_message = tr("BOOST_NO_KEY")
		_refresh_interface()
		return
	_set_busy(true)
	if not await Economy.use_booster(booster, _level_index + 1):
		_message = tr("FLOW_SAVE_FAILED")
		_set_busy(false)
		return
	match booster:
		&"rewind":
			var previous := _puzzle.remaining.duplicate()
			_attempt.rewind()
			for restored in _puzzle.remaining:
				if restored not in previous:
					_appearing[restored] = Vector2.ZERO
					_shown[restored] += 0.65
		&"key":
			_attempt.use_key(ring_id)
		&"hammer":
			_attempt.use_hammer(ring_id)
			_hammered = ring_id
			_speed[ring_id] = 8.0
	_selected_booster = &""
	_message = ""
	Audio.play_effect(&"ring_turn")
	Settings.vibrate_tick()
	_update_board()
	_set_busy(false)


func _set_busy(value: bool) -> void:
	_busy = value
	_refresh_interface()


func _update_board() -> void:
	_pop_left = _pop_duration() if _puzzle.status == Puzzle.Status.RESOLVING else 0.0
	if _is_result():
		_selected_booster = &""
		_message = ""
		Ads.set_gameplay_active(false, false)
		Analytics.record(&"puzzle_won" if _puzzle.status == Puzzle.Status.WON else &"puzzle_lost")
		_save_result()
	else:
		Ads.set_gameplay_active(true, false)
	_refresh_interface()


func _refresh_interface() -> void:
	if _puzzle == null:
		return
	var playing := _puzzle.status == Puzzle.Status.PLAYING
	var result := _is_result()
	var won := _puzzle.status == Puzzle.Status.WON
	var offer := result and _attempt.can_continue()
	var has_gears := not _puzzle.gear_links.is_empty()
	_back_button.disabled = _busy
	_restart_button.visible = not result
	_restart_button.disabled = _busy
	_moves.text = tr("PUZZLE_MOVES") % _puzzle.moves_left
	_coin_label.text = tr("BOOST_PRICE") % Economy.balance()
	_streak_label.text = tr("STREAK_LEVEL") % mini(Economy.streak(), 3)
	_result.visible = result
	_result.text = tr("PUZZLE_WON" if won else "PUZZLE_LOST")
	_result_detail.visible = result
	_result_detail.text = tr("PUZZLE_LOST_DETAIL") if not won else ""
	if won and _result_saved:
		_result_detail.text = tr("RESULT_COINS") % _rewards.coins
		if _rewards.stars > 0:
			_result_detail.text += "   ·   " + tr("RESULT_STAR")
	elif result and not won and not offer:
		_result_detail.text = tr("CONTINUE_USED")
	var finale := _level_index + 1 == _levels.size()
	_result_bonus.visible = won and _result_saved and (_rewards.bonus != &"" or finale)
	if _result_bonus.visible:
		_result_bonus.text = tr("LEVELS_COMPLETE") if finale else tr("RESULT_BONUS") % tr(BOOSTER_NAMES[_rewards.bonus])
	_continue_coins.visible = offer
	_continue_coins.disabled = _busy or Economy.balance() < Economy.CONTINUE_COST
	_continue_ad.visible = offer and Ads.supports_rewarded()
	_continue_ad.disabled = _busy
	_result_button.visible = result
	_result_button.disabled = _busy
	if result:
		if _result_saved:
			_result_button.text = tr(("LEVEL_NEXT" if _level_index + 1 < _levels.size() else "FLOW_MAP") if won else "LEVEL_RETRY")
		else:
			_result_button.text = tr("RESULT_SAVE")
	_detail.visible = not result
	_detail.text = tr("PUZZLE_TURN")
	var hint := _message
	if hint.is_empty() and _selected_booster != &"":
		hint = tr("BOOST_SELECT")
	elif hint.is_empty() and not result:
		hint = tr("PUZZLE_GEARS") if has_gears else (tr("PUZZLE_TUTORIAL") if _level_index < 5 else "")
	_hint.text = hint
	_hint.position.y = 990 if result else 1006
	for booster: StringName in Save.BOOSTERS:
		var use: Button = _use_buttons[booster]
		var buy: Button = _buy_buttons[booster]
		var available := Economy.stock(booster, _level_index + 1)
		use.text = "%s  ×%d" % [tr(BOOSTER_NAMES[booster]), available]
		var selected := _selected_booster == booster
		if selected != use.get_meta(&"selected", false):
			use.set_meta(&"selected", selected)
			Flow.style_button(use, selected)
		use.visible = not result
		use.disabled = _busy or not playing or available == 0
		buy.visible = not result
		buy.disabled = _busy or not playing or Economy.balance() < Economy.BOOSTER_COSTS[booster]
	_booster_ad.visible = not result and Ads.supports_rewarded() and Economy.can_claim_booster_ad(_level_index + 1)
	_booster_ad.text = tr("BOOST_AD") % tr(BOOSTER_NAMES[_ad_booster()])
	_booster_ad.disabled = _busy or not playing
	if Flow.qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-screen", "board")
		html.setAttribute("data-velokity-qa-status", Puzzle.Status.keys()[_puzzle.status].to_lower())
		html.setAttribute("data-velokity-qa-moves", str(_puzzle.moves_left))
		html.setAttribute("data-velokity-qa-level", str(_level_index + 1))
		html.setAttribute("data-velokity-qa-busy", str(_busy))
		html.setAttribute("data-velokity-qa-continue", str(offer))
	queue_redraw()


func _pop_duration() -> float:
	return 0.12 if Settings.get_value("calm_mode") else POP_DELAY


func _process(delta: float) -> void:
	_blink_left -= delta
	if _blink_left <= 0.0:
		if _king.texture == KING_IDLE:
			_king.texture = KING_BLINK
			_blink_left = 0.12
		else:
			_king.texture = KING_IDLE
			_blink_left = randf_range(3.0, 6.0) - 0.12

	if not _puzzle:
		Audio.set_scrape(0.0)
		return
	var settled := _animate_rings(delta)
	_update_scrape()
	if _puzzle.status == Puzzle.Status.RESOLVING:
		# Let the ring finish sliding before it sparkles and pops.
		if settled:
			_pop_left -= delta
			if _pop_left <= 0.0:
				_puzzle.pop_wave()
				_hammered = -1
				_update_board()
		queue_redraw()
	elif not settled:
		queue_redraw()


func _exit_tree() -> void:
	Audio.set_scrape(0.0)
	Ads.set_gameplay_active(false, false)


func _animate_rings(delta: float) -> bool:
	var settled := true
	var held := _pointer != NO_POINTER and _dragging
	var calm: bool = Settings.get_value("calm_mode")
	for ring_id in _puzzle.remaining:
		var omega := SPRING_DRAG if held and _live[ring_id] != 0.0 else SPRING
		if calm:
			omega *= 1.6
		var target := _shown[ring_id] + Motion.wrap_steps(_puzzle.rings[ring_id].step + _live[ring_id] - _shown[ring_id])
		var moved := Motion.spring(_shown[ring_id], _speed[ring_id], target, omega, DAMPING, delta)
		_shown[ring_id] = moved.x
		_speed[ring_id] = moved.y
		if absf(target - _shown[ring_id]) > SETTLED_STEPS or absf(_speed[ring_id]) > 0.3:
			settled = false
		elif _live[ring_id] == 0.0:
			_shown[ring_id] = target
			_speed[ring_id] = 0.0
	for ring_id: int in _appearing.keys():
		var spring: Vector2 = _appearing[ring_id]
		spring = Motion.spring(spring.x, spring.y, 1.0, SPRING * (1.6 if calm else 1.0), DAMPING, delta)
		if absf(1.0 - spring.x) <= SETTLED_STEPS and absf(spring.y) <= 0.3:
			_appearing.erase(ring_id)
			queue_redraw()
		else:
			_appearing[ring_id] = spring
			settled = false
	return settled


func _update_scrape() -> void:
	if _pointer != NO_POINTER and _dragging and _pressed_ring in _puzzle.remaining:
		var speed := absf(_speed[_pressed_ring])
		Audio.set_scrape(clampf(speed / 5.0, 0.0, 1.0) * 0.9, 0.85 + clampf(speed / 10.0, 0.0, 1.0) * 0.35)
	else:
		Audio.set_scrape(0.0)


func _set_live(ring_id: int, value: float) -> void:
	_live[ring_id] = value
	for link in _puzzle.gear_links:
		if link.x == ring_id and link.y in _puzzle.remaining:
			_live[link.y] = -value
		elif link.y == ring_id and link.x in _puzzle.remaining:
			_live[link.x] = -value


func _clear_live() -> void:
	for ring_id in _live.size():
		_live[ring_id] = 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.is_canceled():
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_press_or_release(MOUSE_POINTER, event.position, event.pressed)
	elif event is InputEventMouseMotion and _pointer == MOUSE_POINTER:
		_drag(event.position)
	elif event is InputEventScreenTouch:
		if event.canceled and _pointer == event.index:
			_pointer = NO_POINTER
			_clear_live()
		elif not event.canceled:
			_press_or_release(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag and _pointer == event.index:
		_drag(event.position)


func _press_or_release(pointer: int, point: Vector2, pressed: bool) -> void:
	if pressed:
		if _busy or not _puzzle or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING or not BOARD.has_point(point - _origin):
			return
		_pressed_ring = _hit_ring(point - _origin - BOARD.position)
		if _pressed_ring < 0:
			return
		_pointer = pointer
		_press_position = point
		_previous_angle = (point - _ring_center(_pressed_ring)).angle()
		_drag_angle = 0.0
		_drag_steps = 0
		_dragging = false
		accept_event()
	elif pointer == _pointer:
		if _selected_booster != &"":
			_pointer = NO_POINTER
			if point.distance_to(_press_position) < DRAG_SLOP:
				_use_booster(_selected_booster, _pressed_ring)
			accept_event()
			return
		_drag(point)
		_pointer = NO_POINTER
		_clear_live()
		if not _dragging:
			_turn(_pressed_ring, 1)
		accept_event()


func _hit_ring(point: Vector2) -> int:
	var closest := -1
	var best_distance := HIT_RADIUS
	for ring_id in _puzzle.remaining:
		var ring := _puzzle.rings[ring_id]
		var distance := absf(point.distance_to(ring.center) - ring.radius)
		if distance <= best_distance:
			best_distance = distance
			closest = ring_id
	return closest


func _ring_center(ring_id: int) -> Vector2:
	return _origin + BOARD.position + _puzzle.rings[ring_id].center


func _drag(point: Vector2) -> void:
	if _busy or _selected_booster != &"":
		return
	if not _dragging and point.distance_to(_press_position) < DRAG_SLOP:
		return
	_dragging = true
	var offset := point - _ring_center(_pressed_ring)
	if offset.length() < HIT_RADIUS:
		# Ignore the angle near the center, where small motions can reverse it.
		_previous_angle = NAN
		return
	var angle := offset.angle()
	if not is_nan(_previous_angle):
		_drag_angle += angle_difference(_previous_angle, angle)
	_previous_angle = angle
	var steps := roundi(_drag_angle / Puzzle.STEP_ANGLE) - _drag_steps
	var direction := signi(steps)
	for step in absi(steps):
		if not _turn(_pressed_ring, direction, true):
			break
		_drag_steps += direction
		if _puzzle.status != Puzzle.Status.PLAYING:
			_pointer = NO_POINTER
			break
	if _pointer == NO_POINTER:
		_clear_live()
	else:
		# The ring follows the finger between detents and resists past the move limit.
		_set_live(_pressed_ring, clampf(_drag_angle / Puzzle.STEP_ANGLE - _drag_steps, -DRAG_RESIST, DRAG_RESIST))


func _turn(ring_id: int, step: int, dragged := false) -> bool:
	if _busy or not _attempt.turn(ring_id, step):
		return false
	_message = ""
	Audio.play_effect(&"ring_tick" if dragged else &"ring_turn")
	Settings.vibrate_tick()
	_update_board()
	return true


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_set_transform(_origin)
	draw_texture_rect(_background, Rect2(-190, 14, 1100, 1100), false)
	for side: int in [-1, 1]:
		var x := 360.0 + side * 331.0
		draw_line(Vector2(x, 210), Vector2(x, 1150), Color("#5c3d61"), 1.0, true)
		_diamond(Vector2(x, 220), 5.0, GOLD)
		_diamond(Vector2(x, 1140), 5.0, GOLD)
	for index in 3:
		var color := GOLD if index < Economy.streak() else Color("#62466a")
		_diamond(Vector2(105 + index * 33, 398), 8.0, color)
	_panel(Rect2(49, 278, 177, 58), Color("#30203e"), Color("#98627b"), 20)
	_panel(Rect2(438, 278, 233, 58), Color("#30203e"), Color("#98627b"), 20)
	_panel(BOARD.grow(8), Color("#2e1e3b"), Color("#74506b"), 38)
	_panel(BOARD, Color("#211931"), Color("#825574"), 31)
	draw_arc(Vector2(360, 683), 216, 0, TAU, 120, Color("#332540"), 1.0, true)
	draw_arc(Vector2(360, 683), 235, 0, TAU, 120, Color("#332540"), 1.0, true)
	for point in [Vector2(89, 459), Vector2(631, 459), Vector2(89, 931), Vector2(631, 931)]:
		_diamond(point, 6.0, GOLD)
	if not _puzzle:
		return

	draw_set_transform(_origin + BOARD.position)
	for link in _puzzle.gear_links:
		if link.x in _puzzle.remaining and link.y in _puzzle.remaining:
			var first := _puzzle.rings[link.x].center
			var second := _puzzle.rings[link.y].center
			draw_dashed_line(first, second, Color("#bd8f65"), 3.0, 9.0, true, true)
			_draw_gear(first)
			_draw_gear(second)
	for ring_id in _puzzle.remaining:
		_draw_ring(ring_id)
	_draw_overlaps()
	for ring_id in _puzzle.pending:
		_draw_sparkle(_puzzle.rings[ring_id])

	draw_set_transform(_origin)
	if _is_result():
		_draw_result()


func _draw_ring(ring_id: int) -> void:
	var ring := _puzzle.rings[ring_id]
	var gap := ring.gaps[0]
	var gap_start := gap.x + _shown[ring_id] * Puzzle.STEP_ANGLE
	var from := gap_start + gap.y
	var to := gap_start + TAU
	var color := _ring_color(ring_id)
	if ring_id == _hammered:
		var progress := clampf(1.0 - _pop_left / _pop_duration(), 0.0, 1.0)
		for fragment in 8:
			var angle := TAU * fragment / 8.0
			_diamond(ring.center + Vector2.from_angle(angle) * (ring.radius + 25.0 * progress),
					6.0 * (1.0 - progress), Color(GOLD, sin(PI * progress)))
	_draw_ring_band(ring, from, to, color, 100)
	for angle: float in [from, to]:
		var tip := ring.center + Vector2.from_angle(angle) * ring.radius
		draw_circle(tip, 17.0, INK, true, -1, true)
		draw_circle(tip, 13.0, color.lightened(0.22), true, -1, true)
		draw_circle(tip, 4.0, color.darkened(0.5), true, -1, true)


func _ring_color(ring_id: int) -> Color:
	var color: Color = RING_COLORS[ring_id]
	if ring_id in _appearing:
		var spring: Vector2 = _appearing[ring_id]
		color = INK.lerp(color, clampf(spring.x, 0.0, 1.0))
	if ring_id == _hammered:
		color = color.lerp(INK, clampf(1.0 - _pop_left / _pop_duration(), 0.0, 1.0))
	return color


func _draw_ring_band(ring: Puzzle.Ring, from: float, to: float, color: Color, points: int) -> void:
	draw_arc(ring.center, ring.radius, from, to, points, INK, 34.0, true)
	draw_arc(ring.center, ring.radius, from, to, points, color.darkened(0.22), 27.0, true)
	draw_arc(ring.center, ring.radius + 3, from, to, points, color, 16.0, true)
	draw_arc(ring.center, ring.radius + 8, from, to, points, color.lightened(0.42), 3.0, true)


func _draw_overlaps() -> void:
	# Alternate which ring sits on top at the two crossings.
	for first in _puzzle.remaining:
		for second in _puzzle.remaining:
			if first >= second:
				continue
			var points := Puzzle.crossing_points(_puzzle.rings[first], _puzzle.rings[second])
			for index in points.size():
				var ring_id := first if index == 0 else second
				var ring := _puzzle.rings[ring_id]
				var angle := (points[index] - ring.center).angle()
				if not _covers_shown(ring_id, angle - 0.22) and not _covers_shown(ring_id, angle + 0.22):
					_draw_ring_band(ring, angle - 0.22, angle + 0.22, _ring_color(ring_id), 10)


func _covers_shown(ring_id: int, angle: float) -> bool:
	var ring := _puzzle.rings[ring_id]
	for gap in ring.gaps:
		var middle := gap.x + gap.y / 2.0 + _shown[ring_id] * Puzzle.STEP_ANGLE
		if absf(angle_difference(middle, angle)) <= gap.y / 2.0:
			return true
	return false


func _draw_sparkle(ring: Puzzle.Ring) -> void:
	var progress := 1.0 - _pop_left / _pop_duration()
	var glow := Color(CREAM, sin(progress * PI))
	for angle in [-1.9, 0.2, 2.25]:
		var distance := ring.radius + 18.0 + progress * 12.0
		_diamond(ring.center + Vector2.from_angle(angle) * distance, 6.0 + progress * 9.0, glow)


func _draw_gear(center: Vector2) -> void:
	draw_circle(center, 11.0, INK, true, -1, true)
	draw_arc(center, 8.0, 0, TAU, 24, GOLD, 2.0, true)
	for tooth in 6:
		var direction := Vector2.from_angle(TAU * tooth / 6.0)
		draw_line(center + direction * 7.0, center + direction * 11.0, GOLD, 3.0, true)


func _draw_result() -> void:
	var won := _puzzle.status == Puzzle.Status.WON
	draw_rect(BOARD, Color(0.09, 0.07, 0.16, 0.68))
	_panel(Rect2(102, 493, 516, 444), Color("#30213d"), GOLD if won else Color("#c88c9a"), 26)
	var center := Vector2(360, 553)
	var lock_color := GOLD if won else Color("#de9eab")
	draw_arc(center + Vector2(0, -12), 20, PI - 0.38, TAU + (-0.28 if won else 0.38), 32, lock_color, 6.0, true)
	_panel(Rect2(center + Vector2(-26, -6), Vector2(52, 40)), lock_color, lock_color, 8)
	_diamond(center + Vector2(0, 12), 6.0, INK)


func _panel(rect: Rect2, fill: Color, border: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)


func _diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2.UP * radius, center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius, center + Vector2.LEFT * radius,
	]), color)
