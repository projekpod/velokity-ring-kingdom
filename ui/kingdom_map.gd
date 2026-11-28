extends "res://ui/flow_screen.gd"

const MapScroll := preload("res://ui/map_scroll.gd")
const Catalog := preload("res://scripts/rings/level_catalog.gd")
const CHAPTER_SIZE := 20
const MAP_VIEW := Rect2(44, 278, 632, 844)

const NO_POINTER := -2
const MOUSE := -1

var _map_view := Control.new()
var _scroll := MapScroll.new()
var _levels: Array[Button] = []
var _pointer := NO_POINTER
var _last_move := 0
var _tap_candidate: Button
var _path := PathBoard.new()


class PathBoard extends Control:
	const WIDTH := 632.0
	const FIRST_Y := 180.0
	const SPACING := 122.0
	const CHAPTER_GAP := 160.0
	const CHAPTER_COLORS := [Color("#362545"), Color("#233940"), Color("#412a39"), Color("#243752"), Color("#413447")]

	var points := PackedVector2Array()
	var chapters := 0

	static func point(index: int) -> Vector2:
		var chapter := floori(index / 20.0)
		return Vector2(316.0 + 187.0 * sin(index * 0.65), FIRST_Y + index * SPACING + chapter * CHAPTER_GAP)


	func _draw() -> void:
		for chapter in chapters:
			var top := 0.0 if chapter == 0 else point(chapter * 20).y - 230.0
			var bottom := point((chapter + 1) * 20).y - 230.0 if chapter + 1 < chapters else size.y
			draw_rect(Rect2(0, top, WIDTH, bottom - top), CHAPTER_COLORS[chapter % CHAPTER_COLORS.size()])
			for y in range(int(top) + 56, int(bottom), 144):
				for x in [45.0, 586.0]:
					draw_circle(Vector2(x, y), 4.0, Color("#9f7a8f"), true, -1, true)
					draw_line(Vector2(x, y - 17), Vector2(x, y + 17), Color("#7e607d"), 1.0, true)
		if points.size() > 1:
			draw_polyline(points, Color("#211832"), 25.0, true)
			draw_polyline(points, Color("#a47e73"), 11.0, true)
			draw_polyline(points, Color("#d3a87e"), 2.0, true)


func _ready() -> void:
	super()
	button(tr("FLOW_TITLE"), Rect2(44, 38, 174, 108), go.bind("res://scenes/main.tscn"))
	button(tr("SETTINGS_TITLE"), Rect2(502, 38, 174, 108), _open_settings)
	button(tr("SHOP_TITLE"), Rect2(270, 38, 180, 108), go.bind("res://scenes/shop_screen.tscn"))
	label(tr("MAP_TITLE"), Rect2(44, 144, 632, 72), 47)
	label(tr("MAP_BALANCE") % [Economy.balance(), Economy.stars()], Rect2(44, 214, 632, 56), 24, GOLD)
	var castle := button(tr("CASTLE_TITLE"), Rect2(44, 1142, 303, 96), go.bind("res://scenes/castle_screen.tscn"))
	button(tr("MAP_ALBUM"), Rect2(373, 1142, 303, 96), go.bind("res://scenes/treasure_album.tscn"))
	var task_ready := Economy.castle_task_ready()
	if task_ready:
		_add_task_notification(castle)
	_map_view.position = MAP_VIEW.position
	_map_view.size = MAP_VIEW.size
	_map_view.clip_contents = true
	_map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_map_view)
	_map_view.add_child(_path)

	var levels := Catalog.load_levels()
	if levels.is_empty():
		label(tr("LEVEL_UNAVAILABLE"), Rect2(44, 435, 632, 60))
		return
	_path.chapters = ceili(float(levels.size()) / CHAPTER_SIZE)
	var latest := mini(Economy.unlocked_level(), levels.size())
	_path.size = Vector2(632, PathBoard.point(levels.size() - 1).y + 124.0)
	for index in levels.size():
		var center := PathBoard.point(index)
		_path.points.append(center)
		if index % CHAPTER_SIZE == 0:
			_add_chapter(floori(float(index) / CHAPTER_SIZE), center.y - (135.0 if index == 0 else 191.0))
		var level := index + 1
		var node := button(str(level), Rect2(center - Vector2(56, 56), Vector2(112, 112)), _open_level.bind(level))
		node.reparent(_path, false)
		node.focus_entered.connect(_reveal_level.bind(node))
		_levels.append(node)
		node.disabled = level > latest
		style_button(node, level == latest)
		var best := Economy.best_moves(level)
		if best >= 0:
			node.text = "%d  ✓" % level
			node.tooltip_text = tr("MAP_BEST") % best
		elif node.disabled:
			node.tooltip_text = tr("MAP_LOCKED")
		node.accessibility_name = "%s %s" % [tr("LEVEL_NUMBER") % level, node.tooltip_text]

	await get_tree().process_frame
	_scroll.limit = maxf(0.0, _path.size.y - MAP_VIEW.size.y)
	_scroll.jump(PathBoard.point(latest - 1).y - MAP_VIEW.size.y * 0.5)
	_apply_scroll()
	qa_screen("map")
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-castle-ready", str(task_ready))
		html.setAttribute("data-velokity-qa-unlocked", str(latest))
		var requested: Variant = JavaScriptBridge.eval('new URLSearchParams(location.search).get("qa_level")', true)
		if requested is String and requested.is_valid_int() and int(requested) in range(1, levels.size() + 1):
			_open_level(int(requested))


func _input(event: InputEvent) -> void:
	if _levels.is_empty():
		return
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var point := _to_map(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pointer_event(MOUSE, point, event.pressed, event.canceled)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] \
				and Rect2(Vector2.ZERO, _map_view.size).has_point(point):
			var direction := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			_scroll.wheel(direction * event.factor)
			_apply_scroll()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _pointer == MOUSE:
		_move_pointer(_to_map(event.position))
	elif event is InputEventScreenTouch:
		_pointer_event(event.index, _to_map(event.position), event.pressed, event.canceled)
	elif event is InputEventScreenDrag and _pointer == event.index:
		_move_pointer(_to_map(event.position))


func _to_map(point: Vector2) -> Vector2:
	return _map_view.get_global_transform_with_canvas().affine_inverse() * point


func _pointer_event(pointer: int, point: Vector2, pressed: bool, canceled: bool) -> void:
	var inside := Rect2(Vector2.ZERO, _map_view.size).has_point(point)
	if pressed:
		if _pointer != NO_POINTER or not inside:
			return
		_pointer = pointer
		_last_move = Time.get_ticks_usec()
		_scroll.begin(point)
		_tap_candidate = _level_at(point)
		get_viewport().set_input_as_handled()
	elif _pointer == pointer:
		get_viewport().set_input_as_handled()
		_pointer = NO_POINTER
		var tap := _scroll.finish(point, (Time.get_ticks_usec() - _last_move) / 1_000_000.0)
		var candidate := _tap_candidate
		_tap_candidate = null
		if canceled:
			_scroll.velocity = 0.0
		elif tap and inside and candidate != null and candidate == _level_at(point):
			candidate.pressed.emit()


func _move_pointer(point: Vector2) -> void:
	var now := Time.get_ticks_usec()
	_scroll.move(point, (now - _last_move) / 1_000_000.0)
	_last_move = now
	_apply_scroll()
	get_viewport().set_input_as_handled()


func _level_at(point: Vector2) -> Button:
	var on_path := point - _path.position
	for level in _levels:
		if not level.disabled and level.get_rect().has_point(on_path):
			return level
	return null


func _process(delta: float) -> void:
	if _pointer == NO_POINTER and not is_zero_approx(_scroll.velocity):
		_scroll.coast(delta)
		_apply_scroll()


func _reveal_level(level: Button) -> void:
	if level.position.y < _scroll.offset:
		_scroll.jump(level.position.y)
	elif (level.position.y + level.size.y) > _scroll.offset + _map_view.size.y:
		_scroll.jump((level.position.y + level.size.y) - _map_view.size.y)
	_apply_scroll()


func _apply_scroll() -> void:
	_path.position.y = -_scroll.offset
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-scroll", str(roundi(_scroll.offset)))


func _add_task_notification(castle: Button) -> void:
	var dot := Panel.new()
	dot.position = Vector2(265, 18)
	dot.size = Vector2(16, 16)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.bg_color = Color("#f07681")
	style.border_color = CREAM
	style.set_border_width_all(2)
	dot.add_theme_stylebox_override("panel", style)
	castle.add_child(dot)
	castle.accessibility_description = tr("CASTLE_TASK_READY")


func _add_chapter(index: int, y: float) -> void:
	var header := label(tr("MAP_CHAPTER") % (index + 1), Rect2(40, y, 552, 64), 28, GOLD)
	header.reparent(_path, false)


func _open_settings() -> void:
	get_tree().set_meta(&"settings_return", "res://scenes/kingdom_map.tscn")
	go("res://scenes/settings_screen.tscn")


func _open_level(level: int) -> void:
	get_tree().set_meta(&"ring_level", level)
	go("res://scenes/ring_game.tscn")
