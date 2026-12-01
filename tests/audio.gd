extends RefCounted


static func run(check: Callable, tree: SceneTree) -> void:
	var settings := tree.root.get_node("Settings")
	var audio := tree.root.get_node("Audio")
	var sfx := AudioServer.get_bus_index(&"SFX")
	var music := AudioServer.get_bus_index(&"Music")
	var limiter := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter
	check.call(limiter != null and AudioServer.is_bus_effect_enabled(0, 0)
			and is_equal_approx(limiter.ceiling_db, -1.0), "Master enables the -1 dB hard limiter")
	check.call(AudioServer.get_bus_send(sfx) == &"Master" and AudioServer.get_bus_send(music) == &"Master",
			"Both audio buses route through Master")
	var players: Array = audio._effects.values() + audio._music_players.values() + [audio._scrape]
	for player: AudioStreamPlayer in players:
		check.call(player.playback_type == AudioServer.PLAYBACK_TYPE_STREAM,
				"Audio player uses the mixer on Web: %s" % player.stream.resource_path)
	check.call(await settings.set_value("effects_volume", 50) and await settings.set_value("music_volume", 25),
			"Both volume values can be saved")
	check.call(is_equal_approx(AudioServer.get_bus_volume_db(sfx), linear_to_db(0.5))
			and is_equal_approx(AudioServer.get_bus_volume_db(music), -3.0 + linear_to_db(0.25)),
			"Volume settings independently scale the corresponding bus")
	await settings.set_value("effects_volume", 0)
	check.call(AudioServer.is_bus_mute(sfx) and not AudioServer.is_bus_mute(music), "Zero only mutes its own bus")
	await settings.set_value("effects_volume", 100)
	await settings.set_value("music_volume", 100)
