# Handoff

## State

T04 on `codex/t04-flow-economy` uses the T03 catalog and T02b's spring, drag, and ring audio. Play opens a three-chapter map that scrolls to the latest unlocked level. Previously cleared levels stay playable. The Settings screen opens from the title or map.

Save v2 migrates v1 balances and preferences and adds unlocks, best move counts, streak, booster stock and per-level reward flags. First clears grant a Star and 10 coins plus three per remaining move. Replays grant three coins. Wins without a continue or retry advance the streak and grant a booster for the next level. Loss and continue break the streak. A run can continue once for five moves through 60 coins or a rewarded ad. Rewarded booster grants are capped at one per level and saved.

The board uses the existing ring spring for Rewind, Royal Key, and Hammer. The key rotates the selected ring directly to its nearest release orientation. Rewind restores one turn while preserving later booster releases and any purchased move allowance. Result exits go through Ads for pacing.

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

The Godot runner passed 161 checks, including migration, bonuses, both continue paths, purchases, booster use, the original ring feel and all 60 catalog solutions. The 12 Python tests and 13 Autopilot tests passed, and the Web export is 41.16 MB. Chromium exercises the map, Settings, drag and Rewind, purchases, the rewarded booster, win progression, Retry and both continue paths. See `docs/qa/t04/` for the map, board, win, continue and Settings captures. Browser prerequisites are in README.

## Next steps

1. Add T05 king expression swaps and reactions to gameplay events.
2. Add pop and cascade effects, celebration tiers and Calm Mode variants.
3. Extend T05 QA routes and capture the new reactions.
