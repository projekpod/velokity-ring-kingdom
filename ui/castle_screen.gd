extends "res://ui/flow_screen.gd"

const Collection := preload("res://scripts/meta/collection.gd")
const MetaArt := preload("res://ui/meta_art.gd")
const Backdrop := preload("res://ui/castle_backdrop.gd")
const KingActor := preload("res://ui/king_actor.gd")
const BoardJuice := preload("res://ui/board_juice.gd")
const MAP := "res://scenes/kingdom_map.tscn"

var _areas := Collection.areas()
var _index := 0
var _busy := false
var _backdrop := Backdrop.new()
var _items := Control.new()
var _king := KingActor.new()
var _juice := BoardJuice.new()
var _back: Button
var _previous: Button
var _next: Button
var _build: Button
var _title: Label
var _progress: Label
var _status: Label
var _pips := Control.new()
var _message := ""


func _ready() -> void:
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	super()

	_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_items)
	_add_plate(Rect2(0, 0, 720, 245), Color(0.10, 0.065, 0.16, 0.84))
	_add_plate(Rect2(0, 1058, 720, 222), Color(0.10, 0.065, 0.16, 0.92))

	_back = button(tr("FLOW_MAP"), Rect2(37, 32, 140, 98), go.bind(MAP))
	_previous = button("‹", Rect2(44, 133, 98, 87), _browse.bind(-1))
	_next = button("›", Rect2(578, 133, 98, 87), _browse.bind(1))
	_previous.accessibility_name = tr("CASTLE_PREVIOUS")
	_next.accessibility_name = tr("CASTLE_NEXT")
	_title = label("", Rect2(145, 134, 430, 62), 40)
	_progress = label("", Rect2(212, 32, 456, 98), 25, GOLD)
	_pips.position = Vector2(273, 214)
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_pips)

	_king.scale = Vector2.ONE * (238.0 / KingActor.CANVAS.x)
	_king.position = Vector2(360, 1072)
	content.add_child(_king)
	_status = label("", Rect2(38, 1069, 644, 55), 24, GOLD)
	_build = button("", Rect2(111, 1139, 498, 98), _build_task)
	style_button(_build, true)
	_juice.z_index = 1
	content.add_child(_juice)

	_index = mini(Economy.castle_area_index(), _areas.size() - 1)
	_show_area()


func _add_plate(rect: Rect2, color: Color) -> void:
	var plate := ColorRect.new()
	plate.position = rect.position
	plate.size = rect.size
	plate.color = color
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(plate)


func _show_area() -> void:
	var area: Dictionary = _areas[_index]
	_backdrop.show_area(area.id)
	_title.text = tr("CASTLE_" + area.id.to_upper())
	_king.reset()
	_juice.clear()
	for item in _items.get_children():
		_items.remove_child(item)
		item.queue_free()
	for index in Economy.castle_built(area):
		_add_item(area, index)
	_refresh()


func _add_item(area: Dictionary, index: int) -> Control:
	var task: Dictionary = area.tasks[index]
	var item := MetaArt.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.size = Vector2.ONE * PAGE.x * float(task.scale)
	item.position = Vector2(task.x, task.y) * PAGE - item.size * 0.5
	item.pivot_offset = item.size * 0.5
	item.castle_item(area.id, index + 1)
	# Optional "z" in castle.json layers items (window behind throne, chandelier in front).
	var layer := int(task.get("z", 0))
	item.set_meta(&"layer", layer)
	var slot := 0
	for other in _items.get_children():
		if int(other.get_meta(&"layer", 0)) <= layer:
			slot += 1
	_items.add_child(item)
	_items.move_child(item, slot)
	return item


func _refresh() -> void:
	var area: Dictionary = _areas[_index]
	var built := Economy.castle_built(area)
	var complete: bool = built == area.tasks.size()
	var cost := 0 if complete else int(area.tasks[built].cost)
	_back.disabled = _busy
	_previous.disabled = _busy or _index == 0
	_next.disabled = _busy or not complete or _index + 1 >= _areas.size()
	_build.visible = not complete
	_build.disabled = _busy or Economy.stars() < cost
	_build.text = tr("CASTLE_BUILD_ONE") % (built + 1) if cost == 1 else tr("CASTLE_BUILD") % [built + 1, cost]
	_progress.text = tr("CASTLE_BALANCE") % [Economy.stars(), built, area.tasks.size()]
	_status.text = _message
	if _status.text.is_empty():
		if complete:
			_status.text = tr("CASTLE_ALL_DONE" if _index == _areas.size() - 1 else "CASTLE_AREA_DONE")
		elif Economy.stars() < cost:
			_status.text = tr("CASTLE_NEED_STARS") % (cost - Economy.stars())

	for pip in _pips.get_children():
		_pips.remove_child(pip)
		pip.queue_free()
	for index in area.tasks.size():
		var pip := Panel.new()
		pip.position.x = index * 32
		pip.size = Vector2(14, 14)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(7)
		style.set_border_width_all(1)
		style.border_color = GOLD
		style.bg_color = GOLD if index < built else INK
		pip.add_theme_stylebox_override("panel", style)
		_pips.add_child(pip)
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-castle", area.id)
		html.setAttribute("data-velokity-qa-built", str(built))
		html.setAttribute("data-velokity-qa-busy", str(_busy))
		html.setAttribute("data-velokity-qa-pose", String(_king.pose))
	qa_screen("castle")


func _browse(direction: int) -> void:
	if _busy:
		return
	_index = clampi(_index + direction, 0, mini(Economy.castle_area_index(), _areas.size() - 1))
	_message = ""
	Audio.play_effect(&"button")
	_show_area()


func _build_task() -> void:
	if _busy:
		return
	var area: Dictionary = _areas[_index]
	var task := Economy.castle_built(area)
	_busy = true
	_message = ""
	_refresh()
	if not await Economy.build_castle_task(area.id, task):
		_message = tr("FLOW_SAVE_FAILED")
	else:
		var item := _add_item(area, task)
		var calm: bool = Settings.get_value("calm_mode")
		var end_y := item.position.y
		item.position.y -= 23.0 if calm else 100.0
		item.scale = Vector2.ONE * (0.94 if calm else 0.72)
		item.modulate.a = 0.0
		_king.react(&"happy")
		_refresh()
		var landing := create_tween().set_parallel()
		landing.tween_property(item, "position:y", end_y, 0.21 if calm else 0.48).set_trans(Tween.TRANS_CUBIC)
		landing.tween_property(item, "scale", Vector2.ONE, 0.21 if calm else 0.48).set_trans(
				Tween.TRANS_CUBIC if calm else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		landing.tween_property(item, "modulate:a", 1.0, 0.16 if calm else 0.28)
		await landing.finished
		_juice.sparkle(item.position + item.pivot_offset)
		if task + 1 == area.tasks.size():
			_king.react(&"celebrate", 1.6)
			_juice.cheer(3)
			Audio.play_effect(&"win_3")
		else:
			Audio.play_effect(&"ring_pop")
	_busy = false
	_refresh()
