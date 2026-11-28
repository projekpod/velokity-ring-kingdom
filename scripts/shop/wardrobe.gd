extends RefCounted

const SLOTS := ["cape", "crown", "fur"]
# Each row contains the item ID, price, and tint. The first row is the original art.
const ITEMS := {
	"cape": [
		["royal_red", 0, Color("#a83754")],
		["sapphire", 300, Color("#3f79df")],
		["emerald", 600, Color("#279578")],
		["midnight_purple", 1000, Color("#65509a")],
		["golden_silk", 1800, Color("#eac062")],
	],
	"crown": [
		["gold", 0, Color("#eac062")],
		["silver", 250, Color("#c4c9d7")],
		["rose_gold", 500, Color("#d9988f")],
		["diamond", 1000, Color("#a7e3fb")],
		["sun_crown", 2000, Color("#fff193")],
	],
	"fur": [
		["blue_grey", 0, Color("#8492b2")],
		["cream", 400, Color("#f0debb")],
		["smoky_black", 800, Color("#4a4960")],
		["lilac", 1400, Color("#bb9bce")],
		["golden_shaded", 2500, Color("#dfce98")],
	],
}


static func item(slot: String, id: String) -> Array:
	for row: Array in ITEMS.get(slot, []):
		if row[0] == id:
			return row
	return []


static func has_aura(slot: String, id: String) -> bool:
	return ITEMS[slot][-1][0] == id


static func item_name(id: String) -> String:
	return TranslationServer.translate("COSMETIC_" + id.to_upper())
