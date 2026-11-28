# Handoff

## State

T07b on `codex/t07b-playtest-fixes` renders each ring as a continuous shaded tube with rounded caps and soft shadows. Crossing pixels are composited in alternating over-under order from the same tube surface. The ring rules and spring input stay in the existing puzzle and motion code.

The booster bar uses one button per booster. A stocked button shows its icon, name, and badge. A depleted button buys one at the displayed price. The first tap shows the booster description. The map accepts mouse and touch drags across level buttons, retains taps below 12 pixels, and supports inertia and the wheel.

The procedural menu and level music loops run for 64 and 72 seconds, peak at −6 dBFS (RMS about −23 dBFS, ~10 dB under the effects), and crossfade for one second. The Music bus honors the Settings controls and pauses with the scene tree. Gameplay vibration uses 25 ms for ticks, 40 ms for pops, and a 60/40/60 ms win pattern. Enabling Vibration plays a 60 ms preview. Calm Mode suppresses gameplay haptics.

Fur preview and equipped outfits use luminance ramps. The shader protects bright white trim and irises and colors paw pads and inner ears with fur. The four celebrations display Good, Great, Perfect, and Royal! in English and their Indonesian equivalents.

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

The Godot runner passed 498 checks. The 12 Python tests, 13 Autopilot tests, and solver checks for all 60 levels passed. The Web export is 44.94 MB. The seven T07b PNGs are under `docs/qa/t07b/`. Browser prerequisites are in README.

## Next steps

1. Implement the T08 ring variants in the runtime and Python solver.
2. Generate and score the 300 levels across 15 chapters.
3. Add the new-mechanic tips and verify every level with the solver.
