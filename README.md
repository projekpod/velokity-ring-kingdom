# Velokity: Ring Kingdom

A portrait fairy-tale logic puzzle for everyone. Rotate interlocked rings, reveal the royal treasure and rebuild the castle with Stars. The foundation currently opens to a bilingual title screen with King Velokity.

## Development

Install Godot 4.7.2-stable (standard) and matching export templates, Python 3, and Node.js 20 or newer. Open `project.godot` in Godot or run `godot --path .`.

Run the gates from the repository root:

```sh
godot --headless --import
godot --headless -s res://tests/run_tests.gd
python3 tools/check_levels.py
node --test .github/autopilot/*.test.mjs
mkdir -p build/web build/web-qa
godot --headless --export-release Web build/web/index.html
godot --headless --export-release 'Web QA' build/web-qa/index.html
python3 tools/report_web_size.py build/web
npm --prefix .github/qa ci
npm --prefix .github/qa exec -- playwright install chromium
```

Serve `build/` with `python3 -m http.server --bind 127.0.0.1 8765 --directory build`, then run `node .github/qa/capture.mjs http://127.0.0.1:8765/ build/qa-screenshots` in another terminal. The QA export exposes title state for browser checks. The public export omits those hooks.

Quality gates uploads both builds and the QA screenshots. After a successful main run, the Pages job deploys the public Web build if GitHub Pages uses GitHub Actions as its source. Autopilot is inactive unless Oz configures `CODEX_AUTOPILOT_TOKEN`.

See [ROADMAP.md](ROADMAP.md) for milestones and [docs/CREDITS.md](docs/CREDITS.md) for asset provenance. Oz must disclose AI-generated art on the release portals.
