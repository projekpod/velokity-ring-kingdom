# Handoff

## State

T03 on `codex/t03-solver-levels` ships the 60-level schema-2 catalog. Play opens level 1, Next advances after a win, and Retry reloads the current level after a loss. Returning to the title ends the session. Persistent progress and the kingdom map belong to T04.

The five tutorials use two or three rings. Gears debut at level 8, the finale has an optimum of 12 moves, and slack drops from three moves to one. Each level stores a proven optimal solution and a random-win ratio estimated from 1,024 seeded trials. Regenerate the catalog with `python3 tools/generate_levels.py`.

## Local verification

From the repository root:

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

The Godot runner passed 111 checks, including all 60 optimal solution replays. The Python suite passed 12 tests, the catalog gate verified all BFS optima in under 5 seconds, and the minimum gap-edge clearance was 3.002°. The 13 Autopilot tests and both Web exports passed. The public Web build is 41.09 MB.

Chromium verified Next, Retry, both orientations, language persistence and mobile touch. Browser prerequisites are in README. The checked-in captures under `docs/qa/t03/` show the opening boards of levels 1, 20, 40 and 60.

## Next steps

1. Build the kingdom map and persist completed and unlocked levels.
2. Connect win and loss to the T04 economy, including continue offers and win rewards.
3. Add and test Hammer, Rewind, Royal Key, the win streak and Calm Mode settings.
