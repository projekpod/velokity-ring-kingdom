# Handoff

## State

T08b expands the campaign on `codex/t08b-campaign-300` to 300 levels in 15 themed chapters. The original 100 boards and solutions carry over, with move limits recalculated. Chapters 1–2 have three moves of slack, ordinary later boards have two, and the ten chapter finales in T08b have one and display the bilingual difficulty label. The optima in chapter 15 range from 12 to 16. The seeded generator combines mechanics and preserves the T08a layout, gap clearance and breather rules.

The map draws nearby chapters during scrolling. Frost follows the ring surface, linked chains span the attached rings, and locks and keys have larger badges. Ice shatters, chains split, and locks open with shortened effects in Calm Mode.

Save v6 retains T08a records, earned Stars and built Castle tasks at their paid prices. It backfills missing treasures from recorded wins and unlocks level 101 after a recorded level 100 win. New Castle builds cost 275 Stars in total for a fresh save. The Album has 60 fixed treasures and seven pages. Every completed page pays 100 coins and one Royal Key.

## Local verification

Run from the repository root.

```sh
godot --headless --import
godot --headless -s res://tests/run_tests.gd
python3 -m unittest discover -s tools
timeout 60s python3 tools/check_levels.py
node --test .github/autopilot/*.test.mjs
mkdir -p build/web build/web-qa
godot --headless --export-release Web build/web/index.html
godot --headless --export-release 'Web QA' build/web-qa/index.html
python3 tools/report_web_size.py build/web
node .github/qa/capture.mjs http://127.0.0.1:8765/ build/qa-screenshots
```

See README for browser prerequisites and the local HTTP server command. Godot passed 1,550 checks, including all 300 replays. A* verified every optimum in 3.95 seconds locally. The public Web export is 45.15 MB. The seven T08b captures are in `docs/qa/t08b/`.

## Next steps

1. Generate T09 effects at −1 dBFS peak and music at −6 dBFS peak, approximately −23 dBFS RMS.
2. Add the T09 Master limiter and finish volume and performance tuning.
3. Prepare the T10 release kit after T09 passes the gates.
