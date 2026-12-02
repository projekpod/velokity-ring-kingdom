# Velokity: Ring Kingdom

A portrait fairy-tale logic puzzle for everyone. Rotate interlocked rings, reveal the royal treasure and rebuild the castle with Stars. Play opens a 15-chapter kingdom map with 300 levels and saved progress. The map also opens the Castle, Treasure Album, and Shop. The bilingual title screen features King Velokity and links to Settings.

## Development

Install Godot 4.7.2-stable (standard) and matching export templates, Python 3, and Node.js 20 or newer. Open `project.godot` in Godot or run `godot --path .`.

Run the gates from the repository root:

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
npm --prefix .github/qa ci
npm --prefix .github/qa exec -- playwright install chromium
```

Serve `build/` with `python3 -m http.server --bind 127.0.0.1 8765 --directory build`, then run `node .github/qa/capture.mjs http://127.0.0.1:8765/ build/qa-screenshots` in another terminal. The Web QA preset exposes title and board state and accepts `?qa_level=20` to open a specific board through Play.

The Web QA preset accepts `qa_juice=panic`, `sad`, `tier1`, or `tier4` as well as `combo` and `calm` on level 1. Combine it with `qa_level` and play the corresponding sequence to hold the pose for a screenshot. The capture script prepares the streak and Calm Mode settings, plays all six scenarios, and verifies that tier 4 can be skipped.

The browser QA script builds the Throne Hall, checks the next area's unlock, and wins level 5 to complete an Album page. The original T06 captures are under `docs/qa/t06/`.

The published schema-3 catalog contains authored geometry. Centers and radii are in layout units. Divide them by the optional `board_scale` (default 1) to get their positions and radii on the 600×530 board. Each ring has one or two degree pairs in `gaps` with a start and sweep. `step` runs from 0 to 11. Gear links, `chain` prerequisites, `lock` keys, and solution moves reference zero-based rings. A solution uses 1 for clockwise and −1 for counterclockwise. Each full drag detent costs one move. A full detent on an iced ring cracks the ice before any rotation. `check_levels.py` verifies the layout templates, difficulty curve, gap clearance, and shortest paths. Godot verifies the weave and release timing while replaying each solution.

Gear, double gaps, chains, ice and key locks debut at levels 8, 16, 31, 46 and 61. Save v6 keeps the T08a campaign, backfills treasures for recorded wins at levels 65–100, and opens level 101 for saves that already cleared level 100. Built Castle tasks retain their original cost. The 18 tasks cost 275 Stars for a fresh save.

The original five mechanic tips and milestone captures are under `docs/qa/t08a/`. The seven T08b captures are under `docs/qa/t08b/`. Browser QA opens level 300 from the map, checks the Indonesian difficulty label and the final Album page, and exercises the ice, chain and lock animations.

Quality gates uploads both builds and the QA screenshots. After a successful main run, the Pages job deploys the public Web build if GitHub Pages uses GitHub Actions as its source. Autopilot is inactive unless Oz configures `CODEX_AUTOPILOT_TOKEN`.

## Playtest QA

Run `python3 tools/gen_music.py` to regenerate the deterministic menu and level loops. The first Web gesture unlocks audio. The same menu track continues across the title, map, and menus, and the level track crossfades through the Music bus.

The T07b browser checks exercise map dragging over a level and mouse wheel, depleted booster purchases, the vibration preview, and sampled King shader pixels. The captures in `docs/qa/t07b/` include ring details at twice the portrait canvas scale.

## Shop and ads

The Shop previews cosmetics on the existing King sprites. Purchases cost in-game coins and equipped cosmetics appear on the title, level, and Castle screens. The three premium pieces add aura effects that stay still in Calm Mode.

On hosts with rewarded ads, a win can double its base coins once, and Free Coins grants 25 coins per rewarded ad, five times per local date. The Coin Pack and No Ads offers are disabled placeholders. No Ads entitlement suppresses gameplay banners and result-exit interstitials. Trakteer is visible on direct web and itch.io when the host permits external links.

Web QA exercises the live Bridge event order with a fixture, resizes banners, advances the browser's local date, and checks preview, purchase, equip, and unequip. The six T07 captures are under `docs/qa/t07/`.

## Castle and treasure art

- Castle backgrounds use `art/source/castle/<area>/background.png` for `throne_hall`, `royal_garden`, and `treasury`. Compose for portrait cover at 720×1280.
- Match each area's six tasks to `art/source/castle/<area>/item_1.png` through `item_6.png`. Use transparent PNGs at any aspect ratio. In `data/castle.json`, `x` and `y` place the item's center in normalized portrait coordinates, and `scale` sets its longest side as a fraction of the portrait width.
- Album icons combine twelve code-drawn shapes with five materials in milestone order. An icon is awarded every five levels. Each of the seven pages pays 100 coins and one Royal Key when filled, including the final six-slot page.
- Import Castle PNGs as Lossy WebP at quality 0.8 with mipmaps off. The game draws a fallback when a Castle file is absent.

See [ROADMAP.md](ROADMAP.md) for milestones and [docs/CREDITS.md](docs/CREDITS.md) for asset provenance. Oz must disclose AI-generated art on the release portals.
