# Handoff

## State

T08a on `codex/t08a-mechanics-levels` replaces the old catalog with 100 levels in five chapters. The new boards use two to eight rings, seven layout templates, mixed radii, and varying gap widths. Each chapter uses easier levels at five-level intervals.

Gear links appear at level 8, double gaps at 16, chains at 31, ice at 46, and key locks at 61. An ice tap costs one move and leaves the angle and gear partners unchanged. Chained rings wait for all prerequisites. Locks hold a ring until its key ring leaves. Royal Key can clear ice and locks, and Hammer can remove any ring. Debut tips are saved once per mechanic.

Save v5 resets old level unlocks, records, streaks, and level-specific bonuses. Coins, Stars, inventory, cosmetics, Castle, Album and preferences carry over. The Album still has 12 treasures. New first wins in the replacement campaign earn Stars.

A* relaxes removal order and gear synchronization to bound the cost without excluding optimal solutions. The generator discards candidates over its search budget. The checker validates the declared shapes, geometry, introductions, difficulty, and every optimal path. The same four small JSON cases are checked in Python and Godot.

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

The Godot runner passed 663 checks, including all 100 replays and the shared mechanics fixtures. The 15 Python tests and 13 Autopilot tests passed. The checker reported a minimum gap-edge clearance of 3.020°. The public Web export is 44.98 MB. Browser QA reaches level 100 from the real map and captures five debut tips and six milestone boards. The checked-in PNGs are in `docs/qa/t08a/`. See README for browser prerequisites.

## Next steps

1. Extend the generator and chapter progression for levels 101–300 in T08b.
2. Tune archetype coverage, mechanic combinations, and difficulty across the ten new chapters.
3. Prove the complete 300-level catalog in Python and Godot and capture milestone QA.
