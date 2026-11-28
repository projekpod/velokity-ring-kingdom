extends Control

const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")
const Catalog := preload("res://scripts/rings/level_catalog.gd")
const Motion := preload("res://scripts/rings/ring_motion.gd")
const KING_IDLE := preload("res://art/source/velokity/king_idle.png")
const KING_BLINK := preload("res://art/source/velokity/king_idle_blink.png")

const PAGE_SIZE := Vector2(720, 1280)
const BOARD := Rect2(60, 430, 600, 530)
const INK := Color("#171229")
const GOLD := Color("#efc477")
const CREAM := Color("#fff1d9")
const RING_COLORS := [Color("#e7ab53"), Color("#e86875"), Color("#69b8ee"), Color("#b389e3"), Color("#6dd5b2")]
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
	_add_button("PUZZLE_BACK", Rect2(36, 31, 202, 108), _go_back)
	_restart_button = _add_button("PUZZLE_RESTART", Rect2(482, 31, 202, 108), _restart)
	_add_label(tr("PUZZLE_TITLE"), Rect2(38, 148, 644, 76), 44, CREAM)
	_level_label = _add_label("", Rect2(49, 278, 177, 58), 25, GOLD)
	_moves = _add_label("", Rect2(438, 278, 233, 58), 25, CREAM)
	_result = _add_label("", Rect2(140, 680, 440, 74), 46, CREAM)
	_detail = _add_label("", Rect2(38, 992, 644, 70), 26, CREAM)
	_hint = _add_label("", Rect2(76, 1068, 598, 76), 22, GOLD)
	_result_button = _add_button("LEVEL_NEXT", Rect2(217, 1072, 286, 108), _continue_from_result)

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
		_result_button.hide()
		_restart_button.hide()
		_hint.hide()
		_detail.text = tr("LEVEL_UNAVAILABLE")
		return
	if OS.has_feature("web") and OS.has_feature("qa"):
		var query_level: Variant = JavaScriptBridge.eval('new URLSearchParams(location.search).get("qa_level")', true)
		if query_level is String and query_level.is_valid_int():
			_level_index = clampi(int(query_level) - 1, 0, _levels.size() - 1)
	_restart()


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
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_color_override("font_color", CREAM)
	var colors := {"normal": "#31213f", "hover": "#493052", "pressed": "#251a35"}
	for state: String in colors:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(colors[state])
		style.border_color = Color("#98627b")
		style.set_border_width_all(2)
		style.set_corner_radius_all(20)
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	_layout.add_child(button)
	return button


func _go_back() -> void:
	Audio.play_effect(&"button")
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _restart() -> void:
	if _puzzle:
		Audio.play_effect(&"button")
	_pointer = NO_POINTER
	_puzzle = Catalog.create_puzzle(_levels[_level_index])
	_level_label.text = tr("LEVEL_NUMBER") % (_level_index + 1)
	_shown.clear()
	_speed.clear()
	_live.clear()
	for ring in _puzzle.rings:
		_shown.append(float(ring.step))
		_speed.append(0.0)
		_live.append(0.0)
	Analytics.record(&"puzzle_started")
	_update_board()


func _continue_from_result() -> void:
	if _puzzle.status == Puzzle.Status.WON and _level_index + 1 < _levels.size():
		_level_index += 1
	elif _puzzle.status != Puzzle.Status.LOST:
		return
	_restart()


func _update_board() -> void:
	_pop_left = POP_DELAY if _puzzle.status == Puzzle.Status.RESOLVING else 0.0
	_moves.text = tr("PUZZLE_MOVES") % _puzzle.moves_left
	_result.text = ""
	_detail.text = tr("PUZZLE_TURN")
	var playing := _puzzle.status == Puzzle.Status.PLAYING or _puzzle.status == Puzzle.Status.RESOLVING
	var has_gears := not _puzzle.gear_links.is_empty()
	_hint.visible = playing and (has_gears or _level_index < 5)
	_hint.text = tr("PUZZLE_GEARS" if has_gears else "PUZZLE_TUTORIAL")
	_restart_button.visible = playing
	_result_button.hide()
	match _puzzle.status:
		Puzzle.Status.WON:
			_result.text = tr("PUZZLE_WON")
			if _level_index + 1 < _levels.size():
				_detail.text = tr("PUZZLE_WON_DETAIL")
				_result_button.text = tr("LEVEL_NEXT")
				_result_button.show()
			else:
				_detail.text = tr("LEVELS_COMPLETE")
			Analytics.record(&"puzzle_won")
		Puzzle.Status.LOST:
			_result.text = tr("PUZZLE_LOST")
			_detail.text = tr("PUZZLE_LOST_DETAIL")
			_result_button.text = tr("LEVEL_RETRY")
			_result_button.show()
			Analytics.record(&"puzzle_lost")
	if OS.has_feature("web") and OS.has_feature("qa"):
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-screen", "board")
		html.setAttribute("data-velokity-qa-status", Puzzle.Status.keys()[_puzzle.status].to_lower())
		html.setAttribute("data-velokity-qa-moves", str(_puzzle.moves_left))
		html.setAttribute("data-velokity-qa-level", str(_level_index + 1))
	queue_redraw()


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
				_update_board()
		queue_redraw()
	elif not settled:
		queue_redraw()


func _exit_tree() -> void:
	Audio.set_scrape(0.0)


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
		if not _puzzle or _pointer != NO_POINTER or _puzzle.status != Puzzle.Status.PLAYING or not BOARD.has_point(point - _origin):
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
	if not _puzzle.turn(ring_id, step):
		return false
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
	match _puzzle.status:
		Puzzle.Status.WON, Puzzle.Status.LOST:
			_draw_result()
		_:
			if _hint.visible and not _puzzle.gear_links.is_empty():
				_draw_gear(Vector2(103, 1106))


func _draw_ring(ring_id: int) -> void:
	var ring := _puzzle.rings[ring_id]
	var gap := ring.gaps[0]
	var gap_start := gap.x + _shown[ring_id] * Puzzle.STEP_ANGLE
	var from := gap_start + gap.y
	var to := gap_start + TAU
	var color: Color = RING_COLORS[ring_id]
	_draw_ring_band(ring, from, to, color, 100)
	for angle: float in [from, to]:
		var tip := ring.center + Vector2.from_angle(angle) * ring.radius
		draw_circle(tip, 17.0, INK, true, -1, true)
		draw_circle(tip, 13.0, color.lightened(0.22), true, -1, true)
		draw_circle(tip, 4.0, color.darkened(0.5), true, -1, true)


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
					_draw_ring_band(ring, angle - 0.22, angle + 0.22, RING_COLORS[ring_id], 10)


func _covers_shown(ring_id: int, angle: float) -> bool:
	var ring := _puzzle.rings[ring_id]
	for gap in ring.gaps:
		var middle := gap.x + gap.y / 2.0 + _shown[ring_id] * Puzzle.STEP_ANGLE
		if absf(angle_difference(middle, angle)) <= gap.y / 2.0:
			return true
	return false


func _draw_sparkle(ring: Puzzle.Ring) -> void:
	var progress := 1.0 - _pop_left / POP_DELAY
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
	_panel(Rect2(128, 586, 464, 180), Color("#30213d"), GOLD if won else Color("#c88c9a"), 26)
	var center := Vector2(360, 655)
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
