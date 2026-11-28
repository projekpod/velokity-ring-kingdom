# Handoff

## State

T02 on `codex/t02-ring-core` adds the playable Royal Ring Lock demo. Play opens a four-ring board with three moves, one gear link, and automatic release waves. Tap a ring to rotate clockwise or drag to rotate in 30-degree steps in either direction. The last move can still win if the release waves clear the board. The demo has no economy progression.

The bilingual title uses the supplied king and cushion art. The demo uses the idle and blink sprites at the same position and scale. The level catalog remains empty because the solver and generated levels belong to T03.

## Local verification

The Godot runner passed 50 checks, the Node runner passed 13 Autopilot tests, and the level tool verified catalog schema 1. Both Web presets exported without Godot errors or warnings. The public export is 41,052,222 bytes (41.05 MB). Chromium verified the title in both orientations, language persistence, the snapped drag and mobile touch targets, and the win and loss flows.

Run these commands from the repository root:

```sh
godot --headless --import
godot --headless -s res://tests/run_tests.gd
python3 tools/check_levels.py
node --test .github/autopilot/*.test.mjs
mkdir -p build/web build/web-qa
godot --headless --export-release Web build/web/index.html
godot --headless --export-release 'Web QA' build/web-qa/index.html
python3 tools/report_web_size.py build/web
node .github/qa/capture.mjs http://127.0.0.1:8765/ build/qa-screenshots
```

Browser prerequisites and the server command are in README. The checked-in captures under `docs/qa/t02/` show the title, initial board, and win state. To reproduce the win, tap gold once, wait for gold and red to pop, then tap purple twice.

## Next steps

1. Implement the T03 Python solver with the same rotation, gear, gap and release rules as T02.
2. Generate 60 levels and assign difficulty-based move limits.
3. Extend the catalog gate to prove each level solvable within its limit.
