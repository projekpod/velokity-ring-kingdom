# Handoff

## State

T01 on `codex/t01-foundation` adds the Godot project, bilingual title, seven game autoloads, Playgama Bridge 2.4.4, the versioned catalog, quality gates and the Autopilot workflow. The final source images from main are used unchanged. The title uses the idle sprite and cushion. Castle scenery is drawn in code until castle art is supplied.

T01 passed [Quality gates #1](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46101542594) on foundation commit `4f0f35f`. The Web and screenshot jobs passed. Pages deployment runs on main. The level gate checks the empty foundation catalog. Ring gameplay and solver-backed level checks belong to T02 and T03.

## Local verification

Godot import and both Web exports finished without errors or warnings. The Godot runner passed 20 checks, the Node runner passed 13 Autopilot tests, and the level tool verified schema 1. Chromium captured the title in both languages and orientations, verified that the chosen language survives a reload through Bridge storage, and opened the public build with and without the SDK. The Web export is 41,033,434 bytes (41.03 MB).

## Commands

From the repository root:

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

Browser prerequisites and the server command are in README.

## Next steps

1. Implement T02 geometry and gap coverage with unit tests.
2. Add snapped rotation, linked gears and automatic release cascades.
3. Wire move limits and win/loss outcomes, then run the gates for T02.
