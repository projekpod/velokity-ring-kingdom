# Handoff

## State

T06 on `codex/t06-castle-album` adds Castle and Album to the kingdom map. The Castle notification appears while the next task is affordable. Throne Hall, Royal Garden, and Treasury unlock in order and cost 57 Stars in total. `data/castle.json` sets costs, positions, and scale. Building reveals one item with a sparkle and a happy reaction from Velokity. Completing an area triggers confetti and his celebration. Calm Mode shortens the reveal and reduces particles.

Every first win at a multiple of five, up to level 60, gives that level's fixed treasure. The first nine-slot page grants 100 coins and one Royal Key automatically. The second page has three treasures and six unused slots. The win screen shows the treasure and any page bonus. Save v3 stores available, earned, and spent Stars along with Castle and Album progress. V2 migration preserves progression and backfills treasures from recorded clears, including the page bonus if earned.

Castle and treasure graphics are drawn in code until Oz's PNGs arrive. The exact paths, portrait cover, and import settings are in README. The PNGs load through the same paths when Claude uploads them.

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

The Godot runner passed 375 checks. The 12 Python tests and 13 Autopilot tests passed, and all 60 levels passed the solver gate. The public Web export is 41.30 MB. Chromium verifies Castle spending and unlocking, the milestone win, and both Album pages alongside the existing title, game flow, and juice checks. The five checked-in T06 PNGs are in `docs/qa/t06/`. Browser prerequisites are in README.

## Next steps

1. Add the supplied Castle and Album PNGs under the documented paths and credit Oz's artwork.
2. Start T07 by wiring Bridge rewarded ads, interstitial pacing, and measured banner clearance.
3. Add the T07 shop, Free Coins, cosmetics, and purchase stubs with economy and QA coverage.
