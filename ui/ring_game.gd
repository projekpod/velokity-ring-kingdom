extends Control

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Catalog := preload("res://scripts/rings/level_catalog.gd")
const Attempt := preload("res://scripts/rings/ring_attempt.gd")
const Collection := preload("res://scripts/meta/collection.gd")
const MetaArt := preload("res://ui/meta_art.gd")
const Flow := preload("res://ui/flow_screen.gd")
const BoosterButton := preload("res://ui/booster_button.gd")
const Marks := preload("res://ui/ring_marks.gd")
const RingSurface := preload("res://ui/ring_surface.gd")
const Motion := preload("res://scripts/rings/ring_motion.gd")
const KingActor := preload("res://ui/king_actor.gd")
const BoardJuice := preload("res://ui/board_juice.gd")
const JuiceRules := preload("res://scripts/juice/juice_rules.gd")

const PAGE_SIZE := Vector2(720, 1280)
const BOARD := Rect2(60, 430, 600, 530)
const INK := Color("#171229")
const GOLD := Color("#efc477")
const CREAM := Color("#fff1d9")
const RING_COLORS := [Color("#e7ab53"), Color("#e86875"), Color("#69b8ee"), Color("#b389e3"), Color("#6dd5b2"), Color("#df936a"), Color("#8fc576"), Color("#d57fb8")]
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
var _treasure_art := MetaArt.new()
var _treasure_label: Label
var _album_bonus: Label
var _displayed_treasure := 0
var _continue_coins: Button
var _continue_ad: Button
var _booster_ad: Button
var _attempt: Attempt
var _busy := false
var _result_saved := false
var _win_bonus := Economy.WinBonus.new()
var _double_button: Button
var _rewards: Dictionary = {}
var _message := ""
var _selected_booster := &""
var _use_buttons: Dictionary = {}
var _known_tips: Dictionary = {}
var _booster_tip := ""
var _tip_left := 0.0
var _appearing: Dictionary = {}
var _hammered := -1
var _restart_button: Button
var _result_button: Button
var _origin := Vector2.ZERO
var _stage_scale := 1.0
var _double_offer := false
var _layout := Control.new()
var _ring_surface := RingSurface.new()
var _board_overlay := Node2D.new()
var _tip_screen := Panel.new()
var _tip_heading: Label
var _tip_description: Label
var _tip_ok: Button
var _tip_mark := Node2D.new()
var _mechanic_tip := ""
var _mechanic_effects: Array[MechanicEffect] = []
var _king := KingActor.new()
var _juice := BoardJuice.new()
var _calm_label: Label
var _tier_label: Label
var _skip_button: Button
var _stage_shift := Vector2.ZERO
var _combo_count := 0
var _outcome_presented := false
var _celebration_tier := 0
var _celebration_length := 0.0
var _celebration_elapsed := 0.0
var _waiting_for_combo := false
var _qa_juice := &""
var _qa_weave := ""
var _preview_left := -1.0
var _background := GradientTexture2D.new()
var _moves: Label
var _hard_label: Label
var _result: Label
var _detail: Label
var _hint: Label
var _pop_left := 0.0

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


class MechanicEffect:
	var kind: String
	var ring: int
	var other: int
	var progress := 0.0

	func _init(effect: String, ring_id: int, other_id: int) -> void:
		kind = effect
		ring = ring_id
		other = other_id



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
	_ring_surface.position = BOARD.position
	_ring_surface.size = BOARD.size
	_layout.add_child(_ring_surface)
	_layout.add_child(_board_overlay)
	_board_overlay.draw.connect(_draw_board_overlay)
	_back_button = _add_button("FLOW_MAP", Rect2(36, 31, 202, 108), _go_back)
	_restart_button = _add_button("PUZZLE_RESTART", Rect2(482, 31, 202, 108), _restart)
	_add_label(tr("PUZZLE_TITLE"), Rect2(38, 148, 644, 76), 44, CREAM)
	_level_label = _add_label("", Rect2(49, 278, 177, 58), 25, GOLD)
	_hard_label = _add_label(tr("LEVEL_HARD"), Rect2(49, 232, 177, 42), 26, Color("#ffd29d"))
	_hard_label.hide()
	_moves = _add_label("", Rect2(438, 278, 233, 58), 25, CREAM)
	_coin_label = _add_label("", Rect2(438, 344, 233, 42), 23, GOLD)
	_streak_label = _add_label("", Rect2(49, 337, 177, 48), 23, GOLD)
	_result = _add_label("", Rect2(128, 580, 464, 72), 46, CREAM)
	_result_detail = _add_label("", Rect2(122, 652, 476, 58), 26, CREAM)
	_result_bonus = _add_label("", Rect2(122, 721, 476, 75), 25, GOLD)
	_tier_label = _add_label("", Rect2(125, 805, 470, 58), 24, GOLD)
	_treasure_art.position = Vector2(132, 790)
	_treasure_art.size = Vector2(92, 92)
	_treasure_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_treasure_art.hide()
	_layout.add_child(_treasure_art)
	_treasure_label = _add_label("", Rect2(232, 801, 350, 46), 23, CREAM)
	_album_bonus = _add_label("", Rect2(225, 844, 364, 55), 19, GOLD)
	_calm_label = _add_label(tr("JUICE_CALM"), Rect2(438, 388, 233, 35), 19, GOLD)
	_calm_label.visible = Settings.get_value("calm_mode")
	_detail = _add_label("", Rect2(38, 961, 644, 48), 24, CREAM)
	_hint = _add_label("", Rect2(38, 1006, 644, 53), 20, GOLD)
	_result_button = _add_button("LEVEL_NEXT", Rect2(217, 1072, 286, 108), _continue_from_result)
	_double_button = _add_button("RESULT_DOUBLE_COINS", Rect2(36, 1072, 354, 108), _claim_double_coins)
	_double_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Flow.style_button(_double_button, true)
	_skip_button = _add_button("JUICE_SKIP", Rect2(209, 1184, 302, 96), _skip_celebration)
	_continue_coins = _add_button("", Rect2(135, 719, 450, 98), _claim_continue.bind(false))
	_continue_coins.text = tr("CONTINUE_COINS") % Economy.CONTINUE_COST
	_continue_ad = _add_button("CONTINUE_AD", Rect2(135, 827, 450, 98), _claim_continue.bind(true))
	_booster_ad = _add_button("", Rect2(164, 1198, 392, 72), _claim_booster_ad)
	_booster_ad.add_theme_font_size_override("font_size", 22)
	_booster_ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for index in Save.BOOSTERS.size():
		var kind: StringName = Save.BOOSTERS[index]
		var use := BoosterButton.new()
		use.kind = kind
		use.position = Vector2(36 + index * 220, 1062)
		use.custom_minimum_size = Vector2(208, 128)
		use.pressed.connect(_press_booster.bind(kind))
		Flow.style_button(use)
		_layout.add_child(use)
		_use_buttons[kind] = use

	_king.scale = Vector2.ONE * (210.0 / KingActor.CANVAS.x)
	_king.position = Vector2(255, 226) + KingActor.SEAT * _king.scale.x
	_layout.add_child(_king)
	_juice.z_index = 1
	_layout.add_child(_juice)
	_create_tip_screen()
	if Flow.qa_enabled():
		var showcase: Variant = JavaScriptBridge.eval('new URLSearchParams(location.search).get("qa_juice")', true)
		if showcase is String:
			_qa_juice = StringName(showcase)
			# Keep the scripted effect comparison reproducible on software renderers.
			_juice.adaptive_effects = _qa_juice.is_empty()

		var weave_phase: Variant = JavaScriptBridge.eval('new URLSearchParams(location.search).get("qa_weave")', true)
		if weave_phase in ["drag", "slide"]:
			_qa_weave = weave_phase

	resized.connect(_place_layout)
	Ads.banner_space_changed.connect(_place_layout)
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
	Audio.select_music(&"level")


func _create_tip_screen() -> void:
	_tip_screen.size = PAGE_SIZE
	_tip_screen.z_index = 3
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#171229f8")
	_tip_screen.add_theme_stylebox_override("panel", shade)
	_layout.add_child(_tip_screen)
	var title := _add_label("", Rect2(44, 212, 632, 110), 47, CREAM)
	title.reparent(_tip_screen, false)
	_tip_heading = title
	_tip_description = _add_label("", Rect2(104, 645, 512, 230), 31, CREAM)
	_tip_description.reparent(_tip_screen, false)
	_tip_ok = _add_button("MECHANIC_OK", Rect2(177, 970, 366, 112), _dismiss_mechanic_tip)
	_tip_ok.reparent(_tip_screen, false)
	Flow.style_button(_tip_ok, true)
	_tip_mark.position = Vector2(360, 475)
	_tip_screen.add_child(_tip_mark)
	_tip_mark.draw.connect(_draw_tip_mark)
	_tip_screen.hide()


func _show_mechanic_tip() -> void:
	var tip: String = Catalog.INTRO.get(_level_index + 1, "")
	_mechanic_tip = "" if Save.data.mechanic_tips.has(tip) else tip
	_tip_screen.visible = not _mechanic_tip.is_empty()
	if _tip_screen.visible:
		var prefix := "MECHANIC_" + _mechanic_tip.to_upper()
		_tip_heading.text = tr(prefix)
		_tip_description.text = tr(prefix + "_TIP")
		_tip_ok.disabled = false
		_tip_mark.queue_redraw()
		_tip_ok.grab_focus()


func _draw_tip_mark() -> void:
	var symbol := "lock" if _mechanic_tip == "key_lock" else _mechanic_tip
	if _mechanic_tip == "key_lock":
		Marks.mark(_tip_mark, "key", Vector2(-102, 0), 61)
		Marks.mark(_tip_mark, "lock", Vector2(102, 0), 61)
	else:
		Marks.mark(_tip_mark, symbol, Vector2.ZERO, 94)


func _dismiss_mechanic_tip() -> void:
	_tip_ok.disabled = true
	await Save.wait_for_pending_writes()
	var snapshot: Dictionary = Save.data.duplicate(true)
	snapshot.mechanic_tips[_mechanic_tip] = true
	await Save.commit(snapshot)
	_mechanic_tip = ""
	_tip_screen.hide()
	Ads.set_gameplay_active(not _is_result())
	_refresh_interface()


func _place_layout() -> void:
	var clearance := Ads.banner_clearance_in(size.y)
	var safe_height := maxf(1.0, size.y - clearance)
	_stage_scale = minf(1.0, safe_height / PAGE_SIZE.y)
	_origin = (Vector2(size.x, safe_height) - PAGE_SIZE * _stage_scale) * 0.5
	_layout.scale = Vector2.ONE * _stage_scale
	_layout.position = _origin + _stage_shift * _stage_scale
	if Flow.qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-banner", str(roundi(Ads.banner_clearance())))
		html.setAttribute("data-velokity-qa-stage-bottom", str((_origin.y + PAGE_SIZE.y * _stage_scale) / maxf(1.0, size.y)))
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
	if _busy or _exit_locked() or _pointer != NO_POINTER:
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
	_king.set_process(true)
	_king.reset()
	_king.idle_reactions_enabled = true
	_juice.set_process(true)
	_juice.clear()
	_combo_count = 0
	_outcome_presented = false
	_celebration_length = 0.0
	_celebration_elapsed = 0.0
	_celebration_tier = 0
	_waiting_for_combo = false
	_preview_left = -1.0
	_attempt = Attempt.new(Catalog.create_puzzle(_levels[_level_index]))
	_puzzle = _attempt.puzzle
	_busy = false
	_selected_booster = &""
	_message = ""
	_rewards.clear()
	_tip_left = 0.0
	_win_bonus = Economy.WinBonus.new()
	_result_saved = false
	_attempt.result_exit_claimed = false
	_level_label.text = tr("LEVEL_NUMBER") % (_level_index + 1)
	_hard_label.visible = _levels[_level_index].get("hard", false)
	_mechanic_effects.clear()
	_qa_reset_mechanic_effects()
	_shown.clear()
	_speed.clear()
	_live.clear()
	_appearing.clear()
	_hammered = -1
	_show_mechanic_tip()
	for ring in _puzzle.rings:
		_shown.append(float(ring.step))
		_speed.append(0.0)
		_live.append(0.0)
	Analytics.record(&"puzzle_started")
	_update_board()


func _continue_from_result() -> void:
	if _busy or _exit_locked() or not _is_result():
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
		_rewards = await Economy.record_win(_level_index + 1, _attempt.moves_used, _puzzle.moves_left,
				not _attempt.used_continue, _win_bonus)
		_result_saved = not _rewards.is_empty()
	else:
		_result_saved = await Economy.record_loss(_level_index + 1)
	_message = "" if _result_saved else tr("FLOW_SAVE_FAILED")
	if not _outcome_presented:
		_present_outcome()
	_set_busy(false)


func _claim_double_coins() -> void:
	if _busy or _exit_locked() or not _double_offer or _win_bonus.claimed:
		return
	_set_busy(true)
	var granted := _win_bonus.rewarded or await Ads.watch_rewarded(Ads.DOUBLE_COINS)
	var saved := granted and await Economy.claim_win_bonus(_win_bonus, granted)
	_message = "" if saved else tr("FLOW_SAVE_FAILED" if granted else "BOOST_AD_FAILED")
	_set_busy(false)


func _claim_continue(rewarded: bool) -> void:
	if _busy or not _attempt.can_continue():
		return
	_set_busy(true)
	var granted: bool
	if rewarded:
		granted = await Ads.watch_rewarded(&"continue") and await Economy.record_loss(_level_index + 1)
	else:
		granted = await Economy.purchase_continue(_level_index + 1)
	if granted:
		await _leave_result()
		_attempt.continue_run()
		_attempt.result_exit_claimed = false
		_outcome_presented = false
		_combo_count = 0
		_king.reset()
		_king.idle_reactions_enabled = true
		_result_saved = false
		_message = ""
		Analytics.record(&"puzzle_continued")
		_update_board()
	else:
		_message = tr("BOOST_AD_FAILED" if rewarded else "FLOW_SAVE_FAILED")
	_set_busy(false)


func _claim_booster_ad() -> void:
	var level := _level_index + 1
	if _busy or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING or not Economy.can_claim_booster_ad(level):
		return
	var booster := _ad_booster()
	_set_busy(true)
	var granted := await Ads.watch_rewarded(&"booster")
	var saved := await Economy.grant_booster_ad(booster, level, granted)
	_message = "" if saved else tr("FLOW_SAVE_FAILED" if granted else "BOOST_AD_FAILED")
	_set_busy(false)


func _ad_booster() -> StringName:
	var lowest: StringName = Save.BOOSTERS[0]
	for booster: StringName in Save.BOOSTERS:
		if Economy.stock(booster, _level_index + 1) < Economy.stock(lowest, _level_index + 1):
			lowest = booster
	return lowest


func _press_booster(booster: StringName) -> void:
	if _busy or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING:
		return
	if not _known_tips.has(booster):
		_known_tips[booster] = true
		_booster_tip = tr("BOOST_TIP_" + String(booster).to_upper())
		_tip_left = 2.4
	if Economy.stock(booster, _level_index + 1) == 0:
		_set_busy(true)
		var bought := await Economy.buy_booster(booster)
		_selected_booster = &""
		_message = "" if bought else tr("FLOW_SAVE_FAILED")
		_set_busy(false)
	elif booster == &"rewind":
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
	if booster == &"key" and not _puzzle.can_use_key(ring_id):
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
	_combo_count = 0
	_king.activity()
	match booster:
		&"rewind":
			_mechanic_effects.clear()
			var previous := _puzzle.remaining.duplicate()
			_attempt.rewind()
			for restored in _puzzle.remaining:
				if restored not in previous:
					_appearing[restored] = Vector2.ZERO
					_shown[restored] += 0.65
		&"key":
			var was_frozen := _puzzle.rings[ring_id].frozen
			var was_locked := _puzzle.is_locked(ring_id)
			_attempt.use_key(ring_id)
			if was_frozen and not _puzzle.rings[ring_id].frozen:
				_add_mechanic_effect("ice", ring_id)
			if was_locked and not _puzzle.is_locked(ring_id):
				_add_mechanic_effect("lock", ring_id)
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
		if _puzzle.status == Puzzle.Status.LOST:
			_present_outcome()
		_save_result()
	else:
		Ads.set_gameplay_active(_mechanic_tip.is_empty())
	_refresh_interface()


func _refresh_interface() -> void:
	if _puzzle == null:
		return
	var playing := _puzzle.status == Puzzle.Status.PLAYING
	var result := _is_result()
	var won := _puzzle.status == Puzzle.Status.WON
	var offer := result and _attempt.can_continue()
	var has_gears := not _puzzle.gear_links.is_empty()
	_back_button.disabled = _busy or _exit_locked() or not _mechanic_tip.is_empty()
	_restart_button.visible = not result
	_restart_button.disabled = _busy or not _mechanic_tip.is_empty()
	_moves.text = tr("PUZZLE_MOVES") % _puzzle.moves_left
	_coin_label.text = tr("BOOST_PRICE") % Economy.balance()
	_streak_label.text = tr("STREAK_LEVEL") % mini(Economy.streak(), 3)
	_result.visible = result
	_result.text = tr("PUZZLE_WON" if won else "PUZZLE_LOST")
	_result_detail.visible = result
	_result_detail.text = tr("PUZZLE_LOST_DETAIL") if not won else ""
	if won and _result_saved:
		var total: int = _rewards.coins + (_win_bonus.amount if _win_bonus.claimed else 0)
		_result_detail.text = tr("RESULT_COINS") % total
		if _rewards.stars > 0:
			_result_detail.text += "   ·   " + tr("RESULT_STAR")
	elif result and not won and not offer:
		_result_detail.text = tr("CONTINUE_USED")
	var finale := _level_index + 1 == _levels.size()
	_result_bonus.visible = won and _result_saved and (_rewards.bonus != &"" or finale)
	if _result_bonus.visible:
		_result_bonus.text = tr("LEVELS_COMPLETE") if finale else tr("RESULT_BONUS") % tr(BOOSTER_NAMES[_rewards.bonus])
	var treasure: int = _rewards.get("treasure", 0) if won and _result_saved else 0
	var page_completed: bool = treasure > 0 and _rewards.has("album_page")
	_treasure_art.visible = treasure > 0
	_treasure_label.visible = treasure > 0
	_album_bonus.visible = page_completed
	if treasure > 0 and treasure != _displayed_treasure:
		_displayed_treasure = treasure
		_treasure_art.treasure(treasure)
		_treasure_label.text = tr("RESULT_TREASURE") % MetaArt.treasure_name(treasure)
	if page_completed:
		_album_bonus.text = tr("RESULT_ALBUM_BONUS") % [Collection.PAGE_COINS, Collection.PAGE_KEYS, tr("BOOST_KEY")]
	_continue_coins.visible = offer
	_continue_coins.disabled = _busy or Economy.balance() < Economy.CONTINUE_COST
	_continue_ad.visible = offer and Ads.supports_rewarded()
	_continue_ad.disabled = _busy
	_double_offer = won and _result_saved and (Ads.supports_rewarded() or _win_bonus.rewarded) \
			and (_win_bonus.claimed or Economy.can_claim_win_bonus(_win_bonus))
	_double_button.visible = _double_offer
	_double_button.disabled = _busy or _exit_locked() or _win_bonus.claimed
	_double_button.text = tr("RESULT_DOUBLE_DONE" if _win_bonus.claimed else (
			"RESULT_SAVE" if _win_bonus.rewarded else "RESULT_DOUBLE_COINS"))
	_result_button.position.x = 408.0 if _double_offer else 217.0
	_result_button.custom_minimum_size.x = 276.0 if _double_offer else 286.0
	_result_button.size.x = _result_button.custom_minimum_size.x
	_result_button.visible = result
	_result_button.disabled = _busy or _exit_locked()
	_skip_button.visible = won and _can_skip()
	_skip_button.disabled = _busy
	_tier_label.visible = won and _celebration_tier > 0
	_tier_label.position.y = 882 if treasure > 0 else 805
	if _tier_label.visible:
		_tier_label.text = tr("JUICE_TIER_%d" % _celebration_tier)
	if result:
		if _result_saved:
			_result_button.text = tr(("LEVEL_NEXT" if _level_index + 1 < _levels.size() else "FLOW_MAP") if won else "LEVEL_RETRY")
		else:
			_result_button.text = tr("RESULT_SAVE")
	_detail.visible = not result
	_detail.text = tr("PUZZLE_TURN")
	var hint := _message
	if not result and _tip_left > 0.0:
		hint = _booster_tip
	elif hint.is_empty() and _selected_booster != &"":
		hint = tr("BOOST_SELECT")
	elif hint.is_empty() and not result:
		hint = tr("PUZZLE_GEARS") if has_gears else (tr("PUZZLE_TUTORIAL") if _level_index < 5 else "")
	_hint.text = hint
	_hint.position.y = 990 if result else 1006
	var show_ad := not result and Ads.supports_rewarded() and Economy.can_claim_booster_ad(_level_index + 1)
	for booster: StringName in Save.BOOSTERS:
		var use: BoosterButton = _use_buttons[booster]
		var available := Economy.stock(booster, _level_index + 1)
		var price: int = Economy.BOOSTER_COSTS[booster]
		var selected := _selected_booster == booster
		if selected != use.get_meta(&"selected", false):
			use.set_meta(&"selected", selected)
			Flow.style_button(use, selected)
		use.visible = not result
		use.disabled = _busy or not playing or not _mechanic_tip.is_empty() or (available == 0 and Economy.balance() < price)
		use.tooltip_text = tr("BOOST_TIP_" + String(booster).to_upper())
		use.configure(tr(BOOSTER_NAMES[booster]), available, tr("BOOST_BUY_ONE") % price)
	_booster_ad.visible = show_ad
	_booster_ad.text = tr("BOOST_AD") % tr(BOOSTER_NAMES[_ad_booster()])
	_booster_ad.disabled = _busy or not playing or not _mechanic_tip.is_empty()
	if Flow.qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-screen", "board")
		html.setAttribute("data-velokity-qa-status", Puzzle.Status.keys()[_puzzle.status].to_lower())
		html.setAttribute("data-velokity-qa-moves", str(_puzzle.moves_left))
		html.setAttribute("data-velokity-qa-level", str(_level_index + 1))
		html.setAttribute("data-velokity-qa-hard", _hard_label.text if _hard_label.visible else "")
		html.setAttribute("data-velokity-qa-tip", _mechanic_tip)
		html.setAttribute("data-velokity-qa-busy", str(_busy))
		html.setAttribute("data-velokity-qa-continue", str(offer))
		html.setAttribute("data-velokity-qa-double", str(_double_offer and not _double_button.disabled))
		html.setAttribute("data-velokity-qa-double-claimed", str(_win_bonus.claimed))
		html.setAttribute("data-velokity-qa-treasure", str(treasure))
		html.setAttribute("data-velokity-qa-tier", str(_celebration_tier))
		html.setAttribute("data-velokity-qa-locked", str(_exit_locked()))
		html.setAttribute("data-velokity-qa-skip", str(_can_skip()))
	queue_redraw()


func _pop_duration() -> float:
	return 0.12 if Settings.get_value("calm_mode") else POP_DELAY


func _pop_wave() -> void:
	var previous := _combo_count
	for ring_id in _puzzle.pending:
		var ring := _puzzle.rings[ring_id]
		var gap := ring.gaps[0]
		var start := gap.x + _shown[ring_id] * Puzzle.STEP_ANGLE + gap.y
		_juice.pop_ring(BOARD.position + ring.center / _puzzle.board_scale, ring.radius / _puzzle.board_scale, start, TAU - gap.y)
		_combo_count += 1
	Audio.play_effect(&"ring_pop")
	Settings.vibrate(&"pop")
	_king.on_pop(_combo_count, previous)
	if _combo_count >= 2:
		_juice.show_combo(_combo_count)
		Audio.play_effect(&"ring_combo", 1.0 + minf(0.8, (_combo_count - 2) * 0.15))
		_preview_after(&"calm" if Settings.get_value("calm_mode") else &"combo", 0.16)
	for id in _puzzle.remaining:
		if id in _puzzle.pending:
			continue
		var ring := _puzzle.rings[id]
		for required in ring.chain:
			if required in _puzzle.pending:
				_add_mechanic_effect("chain", id, required)
		if _puzzle.is_locked(id) and ring.lock in _puzzle.pending:
			_add_mechanic_effect("lock", id)
	_puzzle.pop_wave()
	_hammered = -1
	_update_board()


func _present_outcome() -> void:
	_outcome_presented = true
	_king.idle_reactions_enabled = false
	if _puzzle.status == Puzzle.Status.LOST:
		_king.react(JuiceRules.loss_pose())
		Audio.play_effect(&"level_loss")
		_preview_after(&"sad", 0.30)
		return
	var optimum: int = int(_levels[_level_index].optimum)
	_celebration_tier = JuiceRules.win_tier(_puzzle.moves_left, _attempt.moves_used, optimum,
			_attempt.used_booster, Economy.streak())
	_celebration_length = JuiceRules.win_length(_celebration_tier, Settings.get_value("calm_mode"))
	_waiting_for_combo = _king.combo_showing()
	if not _waiting_for_combo:
		_start_celebration()


func _start_celebration() -> void:
	Settings.vibrate(&"win")
	_waiting_for_combo = false
	_king.react(JuiceRules.win_pose(_celebration_tier))
	_juice.cheer(_celebration_tier)
	Audio.play_effect(StringName("win_%d" % _celebration_tier))
	_preview_after(StringName("tier%d" % _celebration_tier), 0.27)


func _tick_celebration(delta: float) -> void:
	if _waiting_for_combo:
		if not _king.combo_showing():
			_start_celebration()
		return
	if _celebration_elapsed >= _celebration_length:
		return
	if _preview_left == -2.0 and _qa_juice == &"tier4" and _can_skip():
		return
	var had_skip := _can_skip()
	var was_locked := _exit_locked()
	var prior := _celebration_elapsed
	_celebration_elapsed = minf(_celebration_length, _celebration_elapsed + delta)
	if _celebration_tier >= 3 and prior < 0.83 and _celebration_elapsed >= 0.83 and _preview_left != -2.0:
		_juice.encore(_celebration_tier)
	if had_skip != _can_skip() or was_locked != _exit_locked():
		_refresh_interface()


func _exit_locked() -> bool:
	return JuiceRules.blocks_exit(_celebration_length, _celebration_elapsed)


func _can_skip() -> bool:
	return not _waiting_for_combo and JuiceRules.can_skip(_celebration_length, _celebration_elapsed)


func _skip_celebration() -> void:
	if not _can_skip():
		return
	Audio.play_effect(&"button")
	_celebration_elapsed = _celebration_length
	_king.set_process(true)
	_juice.set_process(true)
	_king.reset()
	_king.idle_reactions_enabled = false
	_juice.clear()
	_refresh_interface()


func _preview_after(tag: StringName, delay: float) -> void:
	if tag == _qa_juice and _preview_left == -1.0:
		_preview_left = delay


func _tick_preview(delta: float) -> void:
	if _preview_left < 0.0:
		return
	_preview_left -= delta
	if _preview_left > 0.0:
		return
	# Only QA exports hold these short poses, allowing browser captures on slow renderers.
	_preview_left = -2.0
	_king.set_process(false)
	_juice.set_process(false)
	var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
	html.setAttribute("data-velokity-qa-pose", String(_king.pose))
	html.setAttribute("data-velokity-qa-combo", str(_juice.combo))
	html.setAttribute("data-velokity-qa-particles", str(_juice.particle_count()))
	html.setAttribute("data-velokity-qa-punch", str(_juice.punch.length()))
	html.setAttribute("data-velokity-qa-juice", String(_qa_juice))


func _process(delta: float) -> void:
	if _tip_left > 0.0:
		_tip_left = maxf(0.0, _tip_left - delta)
		if _tip_left == 0.0:
			_refresh_interface()
	if not _puzzle:
		Audio.set_scrape(0.0)
		return
	if _stage_shift != _juice.punch:
		_stage_shift = _juice.punch
		_layout.position = _origin + _stage_shift * _stage_scale
		queue_redraw()
	var settled := _animate_rings(delta if _qa_weave.is_empty() else 1.0 / 60.0)
	if _capture_weave_frame():
		return
	_update_scrape()
	if _pointer != NO_POINTER:
		_king.activity()
	if _puzzle.status == Puzzle.Status.RESOLVING:
		# Let the ring finish sliding before it sparkles and pops.
		if settled:
			_pop_left -= delta
			if _pop_left <= 0.0:
				_pop_wave()
		queue_redraw()
	elif not settled:
		queue_redraw()
	_tick_mechanic_effects(delta)
	_tick_celebration(delta)
	_tick_preview(delta)


func _capture_weave_frame() -> bool:
	if _qa_weave.is_empty() or _pressed_ring < 0:
		return false
	var held := _pointer != NO_POINTER
	var offset := absf(Motion.wrap_steps(_shown[_pressed_ring] - _puzzle.rings[_pressed_ring].step))
	if offset < 0.20 or (held and _qa_weave != "drag") or (not held and (_qa_weave != "slide" or offset > 0.60)):
		return false
	# Retain an actual interpolated input frame for matching before/after captures.
	Audio.set_scrape(0.0)
	set_process(false)
	queue_redraw()
	var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
	html.setAttribute("data-velokity-qa-weave", _qa_weave)
	html.setAttribute("data-velokity-qa-weave-offset", "%.4f" % offset)
	return true


func _exit_tree() -> void:
	Audio.select_music(&"menu")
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
			if _shown[ring_id] != target:
				queue_redraw()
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
		if link.x == ring_id and _puzzle.can_rotate(link.y):
			_live[link.y] = -value
		elif link.y == ring_id and _puzzle.can_rotate(link.x):
			_live[link.x] = -value


func _clear_live() -> void:
	for ring_id in _live.size():
		_live[ring_id] = 0.0


func _input(event: InputEvent) -> void:
	if event.is_pressed() and (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch):
		_king.activity()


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
		var local := (point - _layout.position) / _stage_scale
		if _busy or not _mechanic_tip.is_empty() or not _puzzle or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING or not BOARD.has_point(local):
			return
		_pressed_ring = _hit_ring(local - BOARD.position)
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
			if point.distance_to(_press_position) < DRAG_SLOP * _stage_scale:
				_use_booster(_selected_booster, _pressed_ring)
			accept_event()
			return
		_drag(point)
		_pointer = NO_POINTER
		_clear_live()
		accept_event()


func _hit_ring(point: Vector2) -> int:
	var closest := -1
	var best_distance := HIT_RADIUS
	for ring_id in _puzzle.remaining:
		var ring := _puzzle.rings[ring_id]
		var distance := absf(point.distance_to(ring.center / _puzzle.board_scale) - ring.radius / _puzzle.board_scale)
		if distance <= best_distance:
			best_distance = distance
			closest = ring_id
	return closest


func _ring_center(ring_id: int) -> Vector2:
	return _layout.position + (BOARD.position + _puzzle.rings[ring_id].center / _puzzle.board_scale) * _stage_scale


func _drag(point: Vector2) -> void:
	if _busy or _selected_booster != &"" or _pressed_ring not in _puzzle.remaining:
		return
	if not _dragging and point.distance_to(_press_position) < DRAG_SLOP * _stage_scale:
		return
	if _puzzle.is_locked(_pressed_ring):
		if not _dragging:
			_message = tr("MECHANIC_LOCKED")
			_refresh_interface()
		_dragging = true
		return
	_dragging = true
	var offset := point - _ring_center(_pressed_ring)
	if offset.length() < HIT_RADIUS * _stage_scale:
		# Ignore the angle near the center, where small motions can reverse it.
		_previous_angle = NAN
		return
	var angle := offset.angle()
	if not is_nan(_previous_angle):
		_drag_angle += angle_difference(_previous_angle, angle)
	_previous_angle = angle
	var detents := _drag_angle / Puzzle.STEP_ANGLE - _drag_steps
	var steps := int(signf(detents)) * floori(absf(detents) + 0.00001)
	var direction := signi(steps)
	for step in absi(steps):
		if not _turn(_pressed_ring, direction):
			break
		_drag_steps += direction
		if _puzzle.status != Puzzle.Status.PLAYING:
			_pointer = NO_POINTER
			break
	if _pointer == NO_POINTER:
		_clear_live()
	elif not _puzzle.rings[_pressed_ring].frozen:
		# Keep the fractional angle as a preview until the next full detent.
		_set_live(_pressed_ring, _drag_angle / Puzzle.STEP_ANGLE - _drag_steps)


func _turn(ring_id: int, step: int) -> bool:
	if _busy:
		return false
	var was_frozen := _puzzle.rings[ring_id].frozen
	if not _attempt.turn(ring_id, step):
		return false
	if was_frozen and not _puzzle.rings[ring_id].frozen:
		_add_mechanic_effect("ice", ring_id)
	_message = ""
	_combo_count = 0
	_king.on_turn(_puzzle.moves_left)
	if _puzzle.moves_left <= 2 and _puzzle.status == Puzzle.Status.PLAYING:
		_preview_after(&"panic", 0.30)
	Audio.play_effect(&"ring_tick")
	Settings.vibrate_tick()
	_update_board()
	return true


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_set_transform(_layout.position, 0.0, _layout.scale)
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

	draw_set_transform(_layout.position + BOARD.position * _stage_scale, 0.0, _layout.scale)
	for link in _puzzle.gear_links:
		if link.x in _puzzle.remaining and link.y in _puzzle.remaining:
			var first := _puzzle.rings[link.x].center / _puzzle.board_scale
			var second := _puzzle.rings[link.y].center / _puzzle.board_scale
			draw_dashed_line(first, second, Color("#bd8f65"), 3.0, 9.0, true, true)

	_ring_surface.paint(_puzzle, _shown, _ring_color)
	_board_overlay.queue_redraw()


func _draw_board_overlay() -> void:
	if not _puzzle:
		return
	for ring_id in _puzzle.pending:
		var ring := _puzzle.rings[ring_id]
		var progress := 1.0 - _pop_left / _pop_duration()
		_draw_sparkle(ring, progress)
		if ring_id == _hammered:
			for fragment in 8:
				var angle := TAU * fragment / 8.0
				_overlay_diamond(BOARD.position + ring.center / _puzzle.board_scale + Vector2.from_angle(angle) * (ring.radius / _puzzle.board_scale + 25.0 * progress),
						6.0 + progress * 9.0, Color(GOLD, clampf(1.0 - progress, 0.0, 1.0)))
	if _is_result():
		_draw_result()
	else:
		_draw_gap_guides()
		_draw_mechanic_marks()
		for effect in _mechanic_effects:
			var ring := _puzzle.rings[effect.ring]
			var center := BOARD.position + ring.center / _puzzle.board_scale
			match effect.kind:
				"ice":
					Marks.ice_shards(_board_overlay, center, ring.radius / _puzzle.board_scale, effect.progress)
				"chain":
					Marks.line(_board_overlay, center, BOARD.position + _puzzle.rings[effect.other].center / _puzzle.board_scale, effect.progress)
				"lock":
					Marks.lock_badge(_board_overlay, "lock", center, effect.progress)


func _add_mechanic_effect(kind: String, ring: int, other := -1) -> void:
	_mechanic_effects.append(MechanicEffect.new(kind, ring, other))
	if Flow.qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		var key := "data-velokity-qa-mechanic-effects"
		html.setAttribute(key, "%s,%s" % [html.getAttribute(key), kind])


func _qa_reset_mechanic_effects() -> void:
	if Flow.qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-mechanic-effects", "")


func _tick_mechanic_effects(delta: float) -> void:
	if _mechanic_effects.is_empty():
		return
	var duration := 0.24 if Settings.get_value("calm_mode") else 0.48
	for index in range(_mechanic_effects.size() - 1, -1, -1):
		var effect := _mechanic_effects[index]
		effect.progress += delta / duration
		if effect.progress >= 1.0:
			_mechanic_effects.remove_at(index)
	_board_overlay.queue_redraw()


func _draw_gap_guides() -> void:
	# Two small dashes trace the missing tube through a crossing, even when
	# its neighbor fills the space where the gap opens.
	for guide in _ring_surface.gap_guides:
		var ring := _puzzle.rings[guide.ring]
		var radial := (guide.point - ring.center).normalized()
		var tangent := radial.orthogonal()
		var color: Color = RING_COLORS[guide.ring].lightened(0.24)
		var point := BOARD.position + guide.point / _puzzle.board_scale
		for side in [-1.0, 1.0]:
			var from: Vector2 = point + tangent * (side * 5.0)
			var to: Vector2 = point + tangent * (side * 11.0)
			_board_overlay.draw_line(from, to, INK, 4.0, true)
			_board_overlay.draw_line(from, to, color, 2.0, true)


func _blocking_mark(id: int) -> String:
	if _puzzle.is_locked(id):
		return "lock"
	var ring := _puzzle.rings[id]
	if ring.frozen:
		return "ice"
	for required in ring.chain:
		if required in _puzzle.remaining:
			return "chain"
	return ""


func _draw_mechanic_marks() -> void:
	var keys := {}
	var badges := {}
	var geared := {}
	for id in _puzzle.remaining:
		var ring := _puzzle.rings[id]
		for required in ring.chain:
			if required in _puzzle.remaining:
				Marks.line(_board_overlay, BOARD.position + ring.center / _puzzle.board_scale, BOARD.position + _puzzle.rings[required].center / _puzzle.board_scale)
		if _puzzle.is_locked(id):
			keys[ring.lock] = true
	for id in _puzzle.remaining:
		var ring := _puzzle.rings[id]
		var center := BOARD.position + ring.center / _puzzle.board_scale
		var kind := _blocking_mark(id)
		if not kind.is_empty():
			badges[id] = true
			Marks.mark(_board_overlay, kind, center, 19.0)
		if keys.has(id):
			var offset := Vector2(47, -26) if not kind.is_empty() else Vector2.ZERO
			Marks.lock_badge(_board_overlay, "key", center + offset)
			badges[id] = true
	for link in _puzzle.gear_links:
		if link.x in _puzzle.remaining and link.y in _puzzle.remaining:
			geared[link.x] = true
			geared[link.y] = true
	for id: int in geared:
		var center := BOARD.position + _puzzle.rings[id].center / _puzzle.board_scale
		var offset := Vector2(0, 48) if badges.has(id) else Vector2.ZERO
		Marks.mark(_board_overlay, "gear", center + offset, 17.0)


func _ring_color(ring_id: int) -> Color:
	var color: Color = RING_COLORS[ring_id]
	if _puzzle.rings[ring_id].frozen or _puzzle.is_locked(ring_id):
		color = color.darkened(0.19)
	if ring_id in _appearing:
		var spring: Vector2 = _appearing[ring_id]
		color = INK.lerp(color, clampf(spring.x, 0.0, 1.0))
	if ring_id == _hammered:
		color = color.lerp(INK, clampf(1.0 - _pop_left / _pop_duration(), 0.0, 1.0))
	return color


func _draw_sparkle(ring: Puzzle.Ring, progress: float) -> void:
	var glow := Color(GOLD, 0.18 + progress * 0.30)
	for angle in [-1.9, 0.2, 2.25]:
		var distance := ring.radius / _puzzle.board_scale + 18.0 + progress * 12.0
		_overlay_diamond(BOARD.position + ring.center / _puzzle.board_scale + Vector2.from_angle(angle) * distance, 6.0 + progress * 9.0, glow)


func _overlay_diamond(center: Vector2, radius: float, color: Color) -> void:
	_board_overlay.draw_colored_polygon(PackedVector2Array([
		center + Vector2.UP * radius, center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius, center + Vector2.LEFT * radius,
	]), color)


func _draw_result() -> void:
	var won := _puzzle.status == Puzzle.Status.WON
	_board_overlay.draw_rect(BOARD, Color(0.09, 0.07, 0.16, 0.68))
	_panel(Rect2(102, 493, 516, 444), Color("#30213d"), GOLD if won else Color("#c88c9a"), 26, _board_overlay)
	var center := Vector2(360, 553)
	var lock_color := GOLD if won else Color("#de9eab")
	_board_overlay.draw_arc(center + Vector2(0, -12), 20, PI - 0.38, TAU + (-0.28 if won else 0.38), 32, lock_color, 6.0, true)
	_panel(Rect2(center + Vector2(-26, -6), Vector2(52, 40)), lock_color, lock_color, 8, _board_overlay)
	_overlay_diamond(center + Vector2(0, 12), 6.0, INK)


func _panel(rect: Rect2, fill: Color, border: Color, radius: int, target: CanvasItem = null) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	(target if target != null else self).draw_style_box(style, rect)


func _diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2.UP * radius, center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius, center + Vector2.LEFT * radius,
	]), color)
