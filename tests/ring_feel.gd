extends RefCounted

const Motion := preload("res://scripts/rings/ring_motion.gd")
const Puzzle := preload("res://scripts/rings/ring_puzzle.gd")


static func run(check: Callable) -> void:
	var scrape: AudioStreamWAV = load("res://audio/ring_scrape.wav")
	check.call(scrape != null and scrape.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Drag scrape loops seamlessly")
	for cue in ["ring_turn", "ring_tick"]:
		var stream: AudioStreamWAV = load("res://audio/%s.wav" % cue)
		check.call(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "%s is a one-shot" % cue)
	check.call(Motion.STEP_COUNT == Puzzle.STEP_COUNT, "Animation and rules share 12 steps")
	check.call(is_equal_approx(Motion.wrap_steps(11.0), -1.0), "Ring animation takes the short way across step 0")
	check.call(is_equal_approx(Motion.wrap_steps(-7.0), 5.0), "Ring animation wraps backwards turns")
	check.call(is_equal_approx(Motion.wrap_steps(0.4), 0.4), "Ring animation keeps small offsets")

	# A tap glides one step: visibly slow at first, settled within half a second, tiny bounce.
	var state := Vector2.ZERO
	var peak := 0.0
	var at_100ms := 0.0
	for frame in 30:
		state = Motion.spring(state.x, state.y, 1.0, 14.0, 0.78, 1.0 / 60.0)
		peak = maxf(peak, state.x)
		if frame == 5:
			at_100ms = state.x
	check.call(at_100ms > 0.15 and at_100ms < 0.75, "Ring is mid-slide 0.1 s after a tap")
	check.call(absf(state.x - 1.0) < 0.02, "Ring settles within 0.5 s")
	check.call(peak < 1.05, "Detent bounce stays small")
	var long_frame := Motion.spring(0.0, 0.0, 1.0, 30.0, 0.78, 0.5)
	check.call(is_finite(long_frame.x) and absf(long_frame.x - 1.0) < 0.05, "A long frame stays stable")
