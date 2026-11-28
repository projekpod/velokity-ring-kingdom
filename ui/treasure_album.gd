extends "res://ui/flow_screen.gd"

const Collection := preload("res://scripts/meta/collection.gd")
const MetaArt := preload("res://ui/meta_art.gd")
const MAP := "res://scenes/kingdom_map.tscn"
const SLOT_SIZE := Vector2(194, 194)

var _page := 0
var _treasures := {}
var _grid := Control.new()
var _previous: Button
var _next: Button
var _summary: Label
var _bonus: Label
var _page_label: Label


func _ready() -> void:
	super()
	button(tr("FLOW_MAP"), Rect2(44, 38, 150, 98), go.bind(MAP))
	label(tr("ALBUM_TITLE"), Rect2(44, 153, 632, 72), 49)
	_summary = label("", Rect2(44, 230, 632, 66), 26, GOLD)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_grid)
	_bonus = label("", Rect2(45, 984, 630, 63), 25, GOLD)
	_previous = button("‹", Rect2(72, 1112, 118, 102), _browse.bind(-1))
	_next = button("›", Rect2(530, 1112, 118, 102), _browse.bind(1))
	_previous.accessibility_name = tr("ALBUM_PREVIOUS")
	_next.accessibility_name = tr("ALBUM_NEXT")
	_page_label = label("", Rect2(198, 1112, 324, 102), 28)
	_treasures = Economy.treasures()
	_show_page()


func _browse(direction: int) -> void:
	_page = clampi(_page + direction, 0, Collection.PAGE_COUNT - 1)
	Audio.play_effect(&"button")
	_show_page()


func _show_page() -> void:
	for slot in _grid.get_children():
		_grid.remove_child(slot)
		slot.queue_free()
	for index in Collection.PAGE_SIZE:
		var treasure := _page * Collection.PAGE_SIZE + index + 1
		var exists := treasure <= Collection.TREASURE_COUNT
		var collected := _treasures.has(str(treasure))
		var row := floori(float(index) / 3.0)
		var point := Vector2(51 + (index % 3) * 212, 325 + row * 216)
		_add_slot(point, treasure, exists, collected)
	var on_page := Collection.collected_on_page(_treasures, _page)
	var available := mini(Collection.PAGE_SIZE, Collection.TREASURE_COUNT - _page * Collection.PAGE_SIZE)
	_summary.text = tr("ALBUM_COUNT") % [on_page, available]
	_bonus.visible = available == Collection.PAGE_SIZE
	var key := "ALBUM_BONUS_CLAIMED" if on_page == Collection.PAGE_SIZE else "ALBUM_BONUS"
	_bonus.text = tr(key) % [Collection.PAGE_COINS, Collection.PAGE_KEYS, tr("BOOST_KEY")]
	_previous.disabled = _page == 0
	_next.disabled = _page + 1 == Collection.PAGE_COUNT
	_page_label.text = tr("ALBUM_PAGE") % [_page + 1, Collection.PAGE_COUNT]
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-album-page", str(_page + 1))
		html.setAttribute("data-velokity-qa-treasures", str(on_page))
	qa_screen("album")


func _add_slot(point: Vector2, treasure: int, exists: bool, collected: bool) -> void:
	var frame := Panel.new()
	frame.position = point
	frame.size = SLOT_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_border_width_all(2 if collected else 1)
	style.set_corner_radius_all(19)
	style.border_color = GOLD if collected else Color("#654865")
	style.bg_color = Color("#34233f") if exists else Color("#1f172d")
	frame.add_theme_stylebox_override("panel", style)
	_grid.add_child(frame)
	if not exists:
		return
	var art := MetaArt.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2(40, 10)
	art.size = Vector2(114, 114)
	frame.add_child(art)
	if collected:
		art.treasure(treasure)
	else:
		art.undiscovered()
	var title := MetaArt.treasure_name(treasure) if collected else tr("ALBUM_UNFOUND")
	_slot_label(frame, title, Rect2(6, 113, 182, 41), 19, CREAM if collected else MUTED)
	_slot_label(frame, tr("LEVEL_NUMBER") % (treasure * Collection.TREASURE_INTERVAL),
			Rect2(6, 150, 182, 34), 18, GOLD)


func _slot_label(frame: Control, text: String, rect: Rect2, font_size: int, color: Color) -> void:
	var caption := label(text, rect, font_size, color)
	caption.reparent(frame, false)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
