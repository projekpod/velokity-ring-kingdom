# Handoff

## State

T08b was verified on `main` at `9e74bf6`, with Quality gates run [#32](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46171130779). The campaign has 300 levels and 15 chapters, plus 18 Castle tasks and 60 fixed treasures across seven Album pages. Save v6 carries forward existing wins and Castle costs and unlocks level 101 after a recorded level 100 win.

T09 is on `codex/t09-audio-polish`. All 13 sound effects have a −1.00 dBFS sample peak. The existing music from `dd7a289` measures −6.00 dBFS peak for both loops, with RMS of −23.12 dBFS for the menu and −22.39 dBFS for levels. Music and SFX have independent saved sliders and use streamed playback through the Master hard limiter, set to −1 dB. The audio checks cover bus gain, zero-volume mute, and routing.

Board effects switch to a 24-particle budget with dimmer flashes and no screen punch if rendering averages below 45 FPS over one second. The full 96-particle budget returns after a two-second average of at least 55 FPS. Calm Mode always retains its lower budget. The scripted `qa_juice` previews hold their selected effect profile for deterministic captures.

## Verification

Run the gates from [README.md](README.md). The T09 suite includes 1,574 Godot checks, 17 Python tests, all 300 level proofs and replays, and 13 Autopilot tests. Browser QA produced 54 screenshots and exercised both sliders by pointer and the Music slider by keyboard. The Web build is 45,149,077 bytes (45.15 MB) and Web QA is 45,149,109 bytes.

T09 passed [Quality gates #33](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46551606415).

## T10 release kit

Version 1.0.0 is on `codex/t10-release-kit`, based on `codex/t09-audio-polish`. [RELEASE.md](RELEASE.md) covers the production Web build and the itch.io, Playgama and CrazyGames submission checks. [The release kit](docs/release/) contains four portal covers, four original game screenshots, two gameplay previews and English and Indonesian listing copy. The [privacy notice](privacy.md) is bilingual. The project icon uses the existing King sprite with code-drawn rings and trim.

The T10 Web build is 45,676,294 bytes (45.68 MB), and the Web QA build is 45,676,326 bytes. The production ZIP is 15,417,865 bytes. The unpacked ZIP passed the browser smoke test for Bridge startup, winning level 1 and verifying the saved progress after reload. Both MP4 previews decoded successfully and all nine image sizes were verified. T10 passed 1,574 Godot checks, 17 Python tests, 300 level proofs and replays, 13 Autopilot tests, and the browser suite with 54 screenshots.

Check the [T10 Quality gates runs](https://github.com/projekpod/velokity-ring-kingdom/actions/workflows/quality.yml?query=branch%3Acodex%2Ft10-release-kit) against the branch tip before submitting.

## Next steps

1. Oz opens the T09 PR for review and merges it once approved, then reviews the stacked T10 branch.
2. Download web artifacts from the green T10 run and upload the production ZIP to each portal’s preview.
3. Test saves, mobile input and portal controls in each preview. Publish the privacy notice and disclose the Google Gemini artwork on all three portals before launch.
