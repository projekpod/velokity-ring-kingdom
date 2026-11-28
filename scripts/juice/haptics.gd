extends RefCounted

const PATTERNS := {
	&"tick": [25],
	&"pop": [40],
	&"win": [60, 40, 60],
	&"mistake": [45],
	&"preview": [60],
}


static func pattern(event: StringName, calm: bool, enabled: bool) -> Array:
	if not enabled or (calm and event != &"preview"):
		return []
	return PATTERNS.get(event, [])
