extends "res://ui/flow_screen.gd"

const KingActor := preload("res://ui/king_actor.gd")
const Wardrobe := preload("res://scripts/shop/wardrobe.gd")
const Purchases := preload("res://scripts/shop/purchases.gd")
const Monetization := preload("res://scripts/ads/monetization_config.gd")
const MAP := "res://scenes/kingdom_map.tscn"

var _purchases := Purchases.new()
var _king := KingActor.new()
var _slot := "cape"
var _selected := 0
var _tabs: Array[Button] = []
var _items: Array[Button] = []
var _swatches: Array[Panel] = []
var _busy := false
var _reward_pending := false
var _balance: Label
var _message: Label
var _back: Button
var _action: Button
var _free: Button
var _quota: Label
var _free_supported := false
var _support_visible := false


func _ready() -> void:
	super()
	_back = button(tr("FLOW_MAP"), Rect2(44, 38, 144, 94), go.bind(MAP))
	label(tr("SHOP_TITLE"), Rect2(190, 38, 316, 94), 49)
	_balance = label("", Rect2(514, 38, 162, 94), 22, GOLD)
	for index in Wardrobe.SLOTS.size():
		var slot: String = Wardrobe.SLOTS[index]
		_tabs.append(button(tr("SHOP_TAB_" + slot.to_upper()), Rect2(44 + index * 215, 155, 202, 92), _select_tab.bind(slot)))

	_king.scale = Vector2.ONE * 0.43
	_king.position = Vector2(360, 566)
	_king.idle_reactions_enabled = false
	content.add_child(_king)
	if qa_enabled() and JavaScriptBridge.eval('new URLSearchParams(location.search).has("qa_fur_pixels")', true):
		_king.set_process(false)

	for index in 5:
		var point := Vector2(44 + (index % 3) * 215, 606 + floori(float(index) / 3.0) * 109)
		if index >= 3:
			point.x += 107
		var item := button("", Rect2(point, Vector2(202, 102)), _select_item.bind(index))
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_items.append(item)
		var swatch := Panel.new()
		swatch.position = Vector2(93, 9)
		swatch.size = Vector2(16, 16)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(swatch)
		_swatches.append(swatch)

	_action = button("", Rect2(159, 827, 402, 94), _change_cosmetic)
	style_button(_action, true)
	_message = label("", Rect2(44, 923, 632, 41), 20, GOLD)

	_free_supported = Ads.supports_rewarded()
	_quota = label("", Rect2(44, 973, 290, 96), 24, GOLD)
	_quota.visible = _free_supported
	_free = button(tr("SHOP_FREE_WATCH") % Economy.FREE_COINS_AMOUNT, Rect2(345, 973, 331, 96), _claim_free_coins)
	_free.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_free.visible = _free_supported
	var iap_y := 1088 if _free_supported else 973
	_add_product(Purchases.COIN_PACK, "SHOP_COIN_PACK", Rect2(44, iap_y, 307, 94))
	_add_product(Purchases.NO_ADS, "SHOP_NO_ADS", Rect2(369, iap_y, 307, 94))
	var url := Monetization.support_url()
	_support_visible = Ads.allows_support_link() and not url.is_empty()
	if _support_visible:
		button(tr("SHOP_SUPPORT"), Rect2(189, iap_y + 100, 342, 80), _open_support.bind(url))
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_refresh_quota)
	add_child(timer)
	timer.start()
	_select_tab(_slot)
	qa_screen("shop")


func _add_product(product: StringName, title: String, rect: Rect2) -> void:
	var available := _purchases.is_available(product)
	var text := tr(title) if available else "%s\n%s" % [tr(title), tr("SHOP_COMING_SOON")]
	var offer := button(text, rect, _purchases.request.bind(product))
	offer.disabled = not available
	offer.add_theme_font_size_override("font_size", 21)


func _open_support(url: String) -> void:
	if Ads.allows_support_link() and not _busy:
		OS.shell_open(url)


func _select_tab(slot: String) -> void:
	if _busy:
		return
	_slot = slot
	var equipped: String = Economy.outfit().get(slot, "")
	_selected = 0
	for index in Wardrobe.ITEMS[slot].size():
		if Wardrobe.ITEMS[slot][index][0] == equipped:
			_selected = index
			break
	_message.text = ""
	_refresh()


func _select_item(index: int) -> void:
	if _busy:
		return
	_selected = index
	_message.text = ""
	Audio.play_effect(&"button")
	_refresh()


func _refresh() -> void:
	var outfit := Economy.outfit()
	var rows: Array = Wardrobe.ITEMS[_slot]
	var selected: Array = rows[_selected]
	var equipped: String = outfit.get(_slot, rows[0][0])
	var preview := outfit.duplicate()
	if _selected == 0:
		preview.erase(_slot)
	else:
		preview[_slot] = selected[0]
	_king.preview_outfit(preview)

	_balance.text = tr("BOOST_PRICE") % Economy.balance()
	_back.disabled = _busy
	for index in _tabs.size():
		_tabs[index].disabled = _busy
		style_button(_tabs[index], Wardrobe.SLOTS[index] == _slot)
	for index in _items.size():
		var row: Array = rows[index]
		var item := _items[index]
		style_button(item, index == _selected)
		item.add_theme_font_size_override("font_size", 18)
		item.add_theme_constant_override("line_spacing", 2)
		item.disabled = _busy
		var subtitle := tr("BOOST_PRICE") % row[1]
		if row[0] == equipped:
			subtitle = tr("SHOP_EQUIPPED")
		elif Economy.owns_cosmetic(_slot, row[0]):
			subtitle = tr("SHOP_OWNED")
		item.text = "\n%s\n%s" % [Wardrobe.item_name(row[0]), subtitle]
		item.accessibility_name = "%s, %s" % [Wardrobe.item_name(row[0]), subtitle]
		var swatch := StyleBoxFlat.new()
		swatch.bg_color = row[2]
		swatch.border_color = CREAM
		swatch.set_border_width_all(1)
		swatch.set_corner_radius_all(8)
		_swatches[index].add_theme_stylebox_override("panel", swatch)
	var owned := Economy.owns_cosmetic(_slot, selected[0])
	_action.disabled = _busy or (not owned and Economy.balance() < selected[1]) or (_selected == 0 and equipped == selected[0])
	if not owned:
		_action.text = tr("SHOP_BUY") % selected[1]
	elif selected[0] != equipped:
		_action.text = tr("SHOP_EQUIP")
	else:
		_action.text = tr("SHOP_EQUIPPED" if _selected == 0 else "SHOP_REMOVE")
	_refresh_quota()
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-shop-tab", _slot)
		html.setAttribute("data-velokity-qa-shop-item", selected[0])
		html.setAttribute("data-velokity-qa-shop-busy", str(_busy))
		html.setAttribute("data-velokity-qa-outfit", JSON.stringify(outfit))
		html.setAttribute("data-velokity-qa-preview", JSON.stringify(preview))
		html.setAttribute("data-velokity-qa-support", str(_support_visible))


func _refresh_quota() -> void:
	if not _free_supported:
		return
	var remaining := Economy.free_coins_remaining()
	_quota.text = "%s\n%s" % [tr("SHOP_FREE"), tr("SHOP_FREE_LEFT") % [remaining, Save.FREE_COINS_LIMIT]]
	_free.disabled = _busy or (not _reward_pending and not Economy.can_claim_free_coins())
	_free.text = tr("RESULT_SAVE") if _reward_pending else tr("SHOP_FREE_WATCH") % Economy.FREE_COINS_AMOUNT
	if qa_enabled():
		var html: JavaScriptObject = JavaScriptBridge.get_interface("document").documentElement
		html.setAttribute("data-velokity-qa-free-left", str(remaining))


func _change_cosmetic() -> void:
	if _action.disabled:
		return
	var id: String = Wardrobe.ITEMS[_slot][_selected][0]
	var owned := Economy.owns_cosmetic(_slot, id)
	_busy = true
	_message.text = ""
	_refresh()
	var saved: bool
	if owned:
		var equip := "" if Economy.outfit().get(_slot) == id else id
		saved = await Economy.equip_cosmetic(_slot, equip)
		if saved and equip.is_empty():
			_selected = 0
	else:
		saved = await Economy.buy_cosmetic(_slot, id)
	if saved:
		Audio.play_effect(&"button")
	else:
		_message.text = tr("FLOW_SAVE_FAILED")
	_busy = false
	_refresh()


func _claim_free_coins() -> void:
	if _free.disabled:
		return
	_busy = true
	_message.text = ""
	_refresh()
	_reward_pending = _reward_pending or await Ads.watch_rewarded(Ads.FREE_COINS)
	var saved := _reward_pending and await Economy.claim_free_coins(true)
	if saved:
		_reward_pending = false
		_message.text = tr("RESULT_COINS") % Economy.FREE_COINS_AMOUNT
	else:
		_message.text = tr("FLOW_SAVE_FAILED" if _reward_pending else "BOOST_AD_FAILED")
	_busy = false
	_refresh()


func _draw() -> void:
	super()
	draw_set_transform(content.position)
	var preview := StyleBoxFlat.new()
	preview.bg_color = Color("#30213d")
	preview.border_color = Color("#7a5475")
	preview.set_border_width_all(2)
	preview.set_corner_radius_all(28)
	draw_style_box(preview, Rect2(44, 263, 632, 327))
	var center := Vector2(360, 422)
	for radius in [121.0, 144.0]:
		draw_arc(center, radius, 0.0, TAU, 72, Color("#6a4a69"), 1.2, true)
	draw_line(Vector2(85, 565), Vector2(635, 565), Color("#6a4a69"), 2.0, true)
