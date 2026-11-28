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
var _path := Control.new()
var _chapters: Array[ChapterBoard] = []


class ChapterBoard extends Control:
	const WIDTH := 632.0
	const FIRST_Y := 180.0
	const SPACING := 122.0
	const CHAPTER_GAP := 160.0
	const CHAPTER_COLORS := [
		Color("#362545"), Color("#233940"), Color("#482f37"), Color("#243752"), Color("#413447"),
		Color("#173d50"), Color("#532d2e"), Color("#284037"), Color("#34315a"), Color("#3e4150"),
		Color("#513722"), Color("#522641"), Color("#2d325b"), Color("#593c2a"), Color("#38244e"),
	]

	var points := PackedVector2Array()
	var tint: Color

	static func point(index: int) -> Vector2:
		var chapter := floori(index / 20.0)
		return Vector2(316.0 + 187.0 * sin(index * 0.65), FIRST_Y + index * SPACING + chapter * CHAPTER_GAP)


	static func top(index: int) -> float:
		return 0.0 if index == 0 else point(index).y - 222.0


	static func boundary_point(index: int) -> Vector2:
		var last := point(index - 1)
		var next := point(index)
		return last.lerp(next, inverse_lerp(last.y, next.y, top(index)))


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), tint)
		for y in range(56, int(size.y), 144):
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
	var latest := mini(Economy.unlocked_level(), levels.size())
	_path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path.size = Vector2(632, ChapterBoard.point(levels.size() - 1).y + 124.0)
	for first in range(0, levels.size(), CHAPTER_SIZE):
		var end := mini(first + CHAPTER_SIZE, levels.size())
		var chapter := _add_chapter(first, end, levels.size())
		for index in range(first, end):
			var center := ChapterBoard.point(index) - chapter.position
			chapter.points.append(center)
			_add_level_node(chapter, center, levels[index], latest)
		if end < levels.size():
			chapter.points.append(ChapterBoard.boundary_point(end) - chapter.position)
	await get_tree().process_frame
	_scroll.limit = maxf(0.0, _path.size.y - MAP_VIEW.size.y)
	_scroll.jump(ChapterBoard.point(latest - 1).y - MAP_VIEW.size.y * 0.5)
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
		if level.is_visible_in_tree() and not level.disabled and Rect2(level.get_parent().position + level.position, level.size).has_point(on_path):
			return level
	return null


func _process(delta: float) -> void:
	if _pointer == NO_POINTER and not is_zero_approx(_scroll.velocity):
		_scroll.coast(delta)
		_apply_scroll()


func _reveal_level(level: Button) -> void:
	var top: float = level.get_parent().position.y + level.position.y
	if top < _scroll.offset:
		_scroll.jump(top)
	elif top + level.size.y > _scroll.offset + _map_view.size.y:
		_scroll.jump(top + level.size.y - _map_view.size.y)
	_apply_scroll()


func _apply_scroll() -> void:
	_path.position.y = -_scroll.offset
	# Keep the chapters next to the viewport available for keyboard focus.
	var buffer := MAP_VIEW.size.y
	for chapter in _chapters:
		chapter.visible = chapter.position.y + chapter.size.y >= _scroll.offset - buffer \
				and chapter.position.y <= _scroll.offset + MAP_VIEW.size.y + buffer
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


func _add_chapter(first: int, end: int, total: int) -> ChapterBoard:
	var chapter := ChapterBoard.new()
	var index := _chapters.size()
	var top := ChapterBoard.top(first)
	var bottom := ChapterBoard.top(end) if end < total else _path.size.y
	chapter.position.y = top
	chapter.size = Vector2(ChapterBoard.WIDTH, bottom - top)
	chapter.tint = ChapterBoard.CHAPTER_COLORS[index]
	chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path.add_child(chapter)
	_chapters.append(chapter)
	if first > 0:
		chapter.points.append(ChapterBoard.boundary_point(first) - chapter.position)
	var name_key := "MAP_CHAPTER_%d" % (index + 1)
	var title := tr("MAP_CHAPTER") % [index + 1, tr(name_key)]
	var header := label(title, Rect2(40, 39, 552, 66), 29, GOLD)
	var background := StyleBoxFlat.new()
	background.bg_color = chapter.tint.darkened(0.35)
	background.border_color = chapter.tint.lightened(0.36)
	background.set_border_width_all(2)
	background.set_corner_radius_all(13)
	header.add_theme_stylebox_override("normal", background)
	header.reparent(chapter, false)
	return chapter


func _add_level_node(chapter: ChapterBoard, center: Vector2, spec: Dictionary, latest: int) -> void:
	var level := int(spec.id)
	var node := button(str(level), Rect2(center - Vector2(56, 56), Vector2(112, 112)), _open_level.bind(level))
	node.reparent(chapter, false)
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
	node.accessibility_name = tr("LEVEL_NUMBER") % level
	if spec.get("hard", false):
		var difficulty := tr("LEVEL_HARD")
		var badge := label(difficulty, Rect2(0, 77, 112, 30), 20, Color("#ffd29d"))
		badge.reparent(node, false)
		node.accessibility_name += " · " + difficulty
	node.accessibility_description = node.tooltip_text

func _open_settings() -> void:
	get_tree().set_meta(&"settings_return", "res://scenes/kingdom_map.tscn")
	go("res://scenes/settings_screen.tscn")


func _open_level(level: int) -> void:
	get_tree().set_meta(&"ring_level", level)
	go("res://scenes/ring_game.tscn")
