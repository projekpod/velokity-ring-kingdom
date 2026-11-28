# Handoff

## State

T07 on `codex/t07-shop` adds the Shop to the map. The three tabs preview, buy, equip, and remove five capes, five crowns, and five fur colors each. The shared King actor applies a selective shader to the supplied sprites on the title, level, and Castle screens. The premium piece in each tab has an aura that stays still in Calm Mode.

Rewarded wins can double their base coins once. Album page bonuses keep their fixed amount. Free Coins pays 25 coins up to five times each local date. Web uses the browser's local date and waits for Bridge to report the reward. Gameplay banners use the measured CSS height to fit the stage above the bottom ad. They stay hidden under 600 CSS pixels, in portrait, and with No Ads entitlement. No Ads also disables interstitials. The Coin Pack and No Ads purchase interface returns unavailable. The Shop shows Trakteer only in permitted direct web or itch.io contexts.

Save v4 preserves the Castle, Album, and earlier progress and adds ownership, equipped slots, local Free Coins quota, and the No Ads entitlement flag. T07 uses the existing art files.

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

The Godot runner passed 468 checks. The 12 Python tests, 13 Autopilot tests, and all 60 level solver checks passed. The public Web export is 42.94 MB. The browser verifies the shop and rewards with a Bridge fixture alongside gameplay and the Castle and Album flows. Six checked-in T07 screenshots are in `docs/qa/t07/`. See README for browser prerequisites.

## Next steps

1. Define and test the T08 ring variants in the runtime and Python solver.
2. Generate and score the 300 levels across 15 chapters.
3. Add the new-mechanic tips and verify every level with the solver.
