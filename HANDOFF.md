# Handoff

## T10e contact release

The work is on `codex/t10e-contact-release`, branched from main at `77bb79f` (1.0.3). The 1.0.3 export and portrait QA baseline are complete. The baseline confirms the seven reported starting boards and 157 double-gap rings, of which 155 have a solid arc below 90° after cap trims.

The packed solver and Godot apply contact release. The catalog search has solutions at the original optima and move limits for 299 boards. Local Python tests passed, including the two directions of contact release and the A* comparison against plain BFS for all 60 boards with at most five rings.

The branch changes 247 catalog records. Changed levels are 4, 6, 7, 10, 11, 12, 14, 15, 16, 18, 19, 20, 21, 22, 25, 26, 28, 30, 31, 32, 33, 34, 37, 40, 41, 43, 45, 46, 47, 49, 51, 52, 54, 55, 56, 58, 59, 61, 62, 63, 64, 65, 67, 68, 69, 70, 71, 72, 73, 76, 77, 78, 79, 80, 81, 82, 84, 85, 87, 88, 90, 91, 92, 94, 95, 96, 97, 98, 99, 100, 101, 102, 104, 106, 108, 109, 110, 111, 113, 114, 118, 119, 120, 121, 122, 123, 124, 125, 127, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 142, 143, 144, 145, 146, 147, 148, 150, 151, 152, 153, 154, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 176, 177, 178, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 207, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 224, 225, 227, 228, 229, 230, 231, 233, 234, 236, 237, 238, 239, 240, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250, 251, 253, 254, 255, 256, 257, 258, 259, 261, 262, 263, 264, 265, 266, 267, 268, 269, 270, 271, 272, 273, 274, 275, 276, 279, 280, 281, 282, 283, 284, 285, 286, 287, 288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300. The gallery contains 32 matched 720×1280 comparisons.

The recovered build passed Godot headless import, 25,727 Godot checks and 85,549 seeded walk states, 22 Python tests, and 13 Autopilot tests. Both exports passed. The Web build is 45,717,974 bytes and Web QA is 45,718,006 bytes. Quality gates #51 stopped at the catalog check on the recovery checkpoint. Level 217 now passes locally. The level 217 checkpoint passed 25,732 Godot checks, including 5,350 solution states, 85,543 random walk states and 1,950 timed pops. The dedicated Chromium weave check passed seven resting boards plus the drag and slide captures. The full Chromium suite passed with 54 captures on the recovery checkpoint. The generator produced a separate 300-level catalog that independently passed validation.

The reported level 111 contact failure is resolved on the 1.0.4 board.

### Level 288 (resolved in review)

Level 217 passes the geometry and solver gates at its original 14-move optimum, with its double gap moved to ring 6 on the original circle layout. Level 288 could not meet the both-crossing clearance on its original layout without gaps under the 40° minimum, so Claude's review regenerated it with `generate_level` on a new 8-ring `cluster` layout instead of adding a 30° exception. It keeps the 15-move optimum, the 17-move limit, gear, chain, ice and double-gap mechanics, and uses `board_scale` 2.5, the smallest scale that avoids the fallback depth order with a 0.1 margin. The full local gates passed on this catalog: 300 A* proofs, 22 Python tests, 13 Autopilot tests and 25,727 Godot checks with 0 failures, including 5,349 solution states, 85,566 random walk states and 1,950 pops.

## T10d lock-aware weave

Version 1.0.3 is on `codex/t10d-lock-weave`, based on main at `f60955b`. Pair depth follows the logical detents, and the renderer gives the nearest crossing priority when three overlapping tubes create conflicting depth orders. The board draws the openings directly with its rounded caps.

The catalog has 63 changed levels. Gap edits retain the stored solution on 61. Levels 49 and 261 were regenerated on their original circle layouts. All 300 levels retain their pattern, ring count, mechanics, exact optimum and move limit. The other 237 catalog records are byte-identical to `f60955b`.

Changed levels are 19, 22, 34, 44, 46, 49, 52, 58, 60, 61, 64, 72, 73, 80, 82, 88, 96, 104, 108, 109, 110, 122, 123, 127, 132, 136, 137, 139, 143, 147, 148, 156, 161, 167, 168, 169, 176, 177, 178, 193, 196, 201, 204, 208, 209, 217, 218, 228, 230, 236, 244, 257, 261, 272, 288, 291, 292, 294, 295, 296, 297, 298 and 300. The smallest opening beyond a neighbor's tube footprint is 6.036 px in the 720×1280 portrait layout. The shortest solid arc after both cap trims is 40.005°.

The [1.0.2 baseline](docs/qa/t10d/before/) and [1.0.3 captures](docs/qa/t10d/after/) show the same eight levels at 720×1280. These cover levels 3, 12, 17, 19, 21 and 22 plus both regenerated boards, 49 and 261.

### Verification

- `godot --headless --import` and both `godot --headless --export-release` commands passed without Godot errors or warnings. `tools/report_web_size.py` measured 45,717,494 bytes for Web and 45,717,526 bytes for Web QA.
- `godot --headless -s res://tests/run_tests.gd` passed 25,387 checks, including 5,341 solution states and 1,950 pops.
- `python3 -m unittest discover -s tools` passed 19 tests. `python3 tools/check_levels.py` verified all 300 A* proofs. A separate generator run also produced 300 levels that passed the checker.
- `node --test .github/autopilot/*.test.mjs` passed 13 tests. The dedicated Chromium weave check captured seven rest boards and both motion phases. The complete Chromium QA suite passed with 54 captures on the 1.0.3 build.

The 1.0.3 implementation at `bc6d8b3` passed [Quality gates #46](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/47113659261). The roadmap-closing commit has Quality gates run #47.

### Blockers

Gap-only edits and a detent search could not recover the original optimum on levels 49 and 261. Regenerating their gaps and initial detents restored the original optima of 8 and 13 moves.

## T10c honest weave

Version 1.0.2 is on `codex/t10c-honest-weave`, branched from main at `348f929`. The catalog has 296 adjusted layouts. All 300 boards preserve their move budgets and minimum solution lengths. The renderer uses alternating depth at separated crossings and draws each gap guide in the owning ring’s color. Ring turns require a full drag detent in either direction. The booster selection, gear, ice, chain and key-lock controls are covered by the existing game flow tests and browser fixtures.

[The T10c audit](docs/qa/t10c/audit.md) records the board-by-board changes, all baseline conflicts, and before/after evidence. The 1.0.2 replay checked 5,341 states with zero pair-order or release-appearance conflicts. All 1,950 free rings popped after the springs settled.

The 1.0.2 local import and both Web exports finished without Godot errors or warnings. Godot passed 20,045 assertions, Python passed 17 tests and verified every A* proof, and Autopilot passed 13 tests. The Web build is 45,717,174 bytes (45.72 MB). Web QA is 45,717,206 bytes. The weave browser check captured seven resting boards and verified both drag and slide frames. The audit includes 22 matching portrait captures. The complete browser suite produced 54 screenshots. The implementation passed [Quality gates #41](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46827575516) at `0de124f`.

## T10b ring weave

The 1.0.1 patch is on `codex/t10b-ring-weave`, based on main at `7a32fd1`. Ring overlaps use a fixed order per connected lens. Touching lenses share one order, and static triple-overlap constraints select an acyclic order before animation. Every separated pair still alternates. The preferred first crossing is reversed on 263 of the 1,808 separated pairs to resolve cyclic constraints. The shader adds a soft contact shadow using the same rounded tube silhouette and keeps two quadratic passes at most with eight rings.

The equivalent GDScript tests walk 6,739,200 centerline samples in 24 rotation states per level across all 300 levels. The closest crossing span is 24.30 px on level 225, on tubes 34 px wide. Level 197 has the most possible overlapping triples at 26. Level 264 had the most three-tube area measured at rest, about 5,616 px². [Before and after QA](docs/qa/t10b/README.md) includes seven resting boards and two motion phases in each build.

## Local verification

Run from the repository root with Godot 4.7.2, the matching templates and the Chromium setup in [README.md](README.md).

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
python3 tools/report_web_size.py build/web-qa
```

Serve `build/` with `python3 -m http.server --bind 127.0.0.1 8765 --directory build`. Run both browser captures with the server active.

```sh
node .github/qa/capture.mjs http://127.0.0.1:8765/ build/qa-screenshots
node .github/qa/capture-weave.mjs http://127.0.0.1:8765/web-qa/index.html build/qa-weave
```

The 1.0.1 Web build is 45,683,174 bytes (45.68 MB). Web QA is 45,683,206 bytes. The local suite passed 1,874 Godot checks, 17 Python tests, 13 Autopilot tests, all 300 A* solutions and Godot replays, and the full Chromium QA suite with 54 screenshots.

## Previous milestones

T08b was verified on `main` at `9e74bf6`, with Quality gates run [#32](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46171130779). The campaign has 300 levels and 15 chapters, plus 18 Castle tasks and 60 fixed treasures across seven Album pages. Save v6 carries forward existing wins and Castle costs and unlocks level 101 after a recorded level 100 win.

T09 reached main through `codex/t09-audio-polish`. All 13 sound effects have a −1.00 dBFS sample peak. The existing music from `dd7a289` measures −6.00 dBFS peak for both loops, with RMS of −23.12 dBFS for the menu and −22.39 dBFS for levels. Music and SFX have independent saved sliders and use streamed playback through the Master hard limiter, set to −1 dB. The audio checks cover bus gain, zero-volume mute, and routing.

Board effects switch to a 24-particle budget with dimmer flashes and no screen punch if rendering averages below 45 FPS over one second. The full 96-particle budget returns after a two-second average of at least 55 FPS. Calm Mode always retains its lower budget. The scripted `qa_juice` previews hold their selected effect profile for deterministic captures.

## Verification

Run the gates from [README.md](README.md). The T09 suite includes 1,574 Godot checks, 17 Python tests, all 300 level proofs and replays, and 13 Autopilot tests. Browser QA produced 54 screenshots and exercised both sliders by pointer and the Music slider by keyboard. The Web build is 45,149,077 bytes (45.15 MB) and Web QA is 45,149,109 bytes.

T09 passed [Quality gates #33](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46551606415).

## T10 release kit

Version 1.0.0 reached main through `codex/t10-release-kit`. [RELEASE.md](RELEASE.md) covers the production Web build and the itch.io, Playgama and CrazyGames submission checks. [The release kit](docs/release/) contains four portal covers, four original game screenshots, two gameplay previews and English and Indonesian listing copy. The [privacy notice](privacy.md) is bilingual. The project icon uses the existing King sprite with code-drawn rings and trim.

The T10 Web build is 45,676,294 bytes (45.68 MB), and the Web QA build is 45,676,326 bytes. The production ZIP is 15,417,865 bytes. The unpacked ZIP passed the browser smoke test for Bridge startup, winning level 1 and verifying the saved progress after reload. Both MP4 previews decoded successfully and all nine image sizes were verified. T10 passed 1,574 Godot checks, 17 Python tests, 300 level proofs and replays, 13 Autopilot tests, and the browser suite with 54 screenshots.

T10 passed [Quality gates #34](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46552652039).

## Next steps

1. Confirm the level 288 exception or authorize a small circle adjustment.
2. Prove the revised catalog, rebuild 1.0.4, and capture level 288.
3. Wait for green Quality gates on the branch tip and record the green run before closing T10e.
