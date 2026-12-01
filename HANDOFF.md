# Handoff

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

1. Oz opens the T10b PR for review.
2. Compare the captured intersections and playtest rotation and drag on a portal preview using 1.0.1.
3. After approval, merge and upload the Web build, publish the privacy notice, and disclose the AI artwork on itch.io, Playgama and CrazyGames.
