extends RefCounted

const PATH := "res://data/config/monetization.cfg"


static func support_url(path := PATH) -> String:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return ""
	var value: Variant = config.get_value("support", "url", "")
	if not value is String or not value.begins_with("https://"):
		return ""
	for character: String in value:
		if character.unicode_at(0) <= 32 or character == "\\":
			return ""
	var host: String = value.substr(8).get_slice("/", 0).get_slice("?", 0).get_slice("#", 0)
	return value if not host.is_empty() and not host.contains("@") else ""


static func support_link_allowed(platform: String, host: String, ancestors: PackedStringArray, embedded: bool) -> bool:
	if platform not in ["", "mock", "standalone", "itch", "itchio", "itch.io"]:
		return false
	var itch := false
	for name: String in [host] + Array(ancestors):
		for portal in ["crazygames.com", "crazygames.it", "crazygames.fr", "playgama.com", "playgama.io"]:
			if _is_domain(name, portal):
				return false
		itch = itch or _is_domain(name, "itch.io")
	return itch or not embedded


static func _is_domain(host: String, domain: String) -> bool:
	host = host.to_lower().trim_suffix(".")
	return host == domain or host.ends_with("." + domain)


static func banner_fits_viewport(width: float, height: float) -> bool:
	return width >= 600.0 and width > height
