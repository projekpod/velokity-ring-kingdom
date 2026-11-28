# Handoff

## State

T05 on `codex/t05-king-juice` animates the supplied 720×719 king sprites about their shared seat point. Title and play use the same actor. Ring turns, pop waves, idle time, taps and results drive the reactions. The spring and three ring-turn audio cues from T02b stay in use. T04 still owns all rewards, purchases and ad transactions.

Pop waves emit capped CPU particles and accumulate a combo across the cascade. Last-move wins take tier 1, non-optimum wins with moves to spare take tier 2, optimum wins take tier 3, and an unboosted optimum with a streak of three or more takes tier 4. The longer normal-mode celebrations expose Skip after one second. Calm Mode shortens reactions and celebrations, limits sparks and confetti to 24 active particles, disables punch and vibration, and spaces accent flashes at least 0.35 seconds apart. The normal cap is 96 particles.

Regenerate pop, combo, result and mrrp cues with `python3 tools/gen_king_audio.py`. The generator matches their active RMS to `ring_turn.wav`. The rewarded booster button sits beside the booster purchases.

## Local verification

Run these commands from the repository root.

```sh
godot --headless --import
godot --headless -s res://tests/run_tests.gd
python3 -m unittest discover -s tools
python3 tools/check_levels.py
node --test .github/autopilot/*.test.mjs
mkdir -p build/web build/web-qa
godot --headless --export-release Web build/web/index.html
godot --headless --export-release 'Web QA' build/web-qa/index.html
python3 tools/report_web_size.py build/web
node .github/qa/capture.mjs http://127.0.0.1:8765/ build/qa-screenshots
```

The Godot runner passed 181 checks. The 12 Python tests and 13 Autopilot tests passed, and the public Web export is 41.26 MB. The game tests cover reaction mapping, cascade follow-up, tier precedence, skip timing, Calm Mode and particle caps alongside prior gameplay and economy checks. Chromium plays each requested juice scenario and saves its pose under the Web QA preset. The six checked-in PNGs are in `docs/qa/t05/`. Browser prerequisites are in README.

## Next steps

1. Build the T06 Throne Hall, Royal Garden and Treasury with before-and-after layers.
2. Connect castle tasks and the king unlock animation to Stars.
3. Add the fixed treasure album rewards and capture T06 QA screens.
