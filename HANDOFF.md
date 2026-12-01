# Handoff

## State

T08b was verified on `main` at `9e74bf6`, with Quality gates run [#32](https://github.com/projekpod/velokity-ring-kingdom/actions/runs/46171130779). The campaign has 300 levels and 15 chapters, plus 18 Castle tasks and 60 fixed treasures across seven Album pages. Save v6 carries forward existing wins and Castle costs and unlocks level 101 after a recorded level 100 win.

T09 is on `codex/t09-audio-polish`. All 13 sound effects have a −1.00 dBFS sample peak. The existing music from `dd7a289` measures −6.00 dBFS peak for both loops, with RMS of −23.12 dBFS for the menu and −22.39 dBFS for levels. Music and SFX have independent saved sliders and use streamed playback through the Master hard limiter, set to −1 dB. The audio checks cover bus gain, zero-volume mute, and routing.

Board effects switch to a 24-particle budget with dimmer flashes and no screen punch if rendering averages below 45 FPS over one second. The full 96-particle budget returns after a two-second average of at least 55 FPS. Calm Mode always retains its lower budget. The scripted `qa_juice` previews hold their selected effect profile for deterministic captures.

## Verification

Run the gates from [README.md](README.md). The T09 suite includes 1,574 Godot checks, 17 Python tests, all 300 level proofs and replays, and 13 Autopilot tests. Browser QA produced 54 screenshots and exercised both sliders by pointer and the Music slider by keyboard. The Web build is 45,149,077 bytes (45.15 MB) and Web QA is 45,149,109 bytes.

## Next steps

1. Confirm the remote Quality gates result for the pushed T09 commit.
2. Branch T10 from T09 and assemble the covers, icon, screenshots, recordings and release documents.
3. Verify version 1.0.0 and rerun the release gates before handoff to Oz.
