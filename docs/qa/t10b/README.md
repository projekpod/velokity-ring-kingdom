# T10b ring weave QA

The screenshots are 720 × 1280 Web QA captures from Chromium with the Compatibility renderer. The before captures use main at `7a32fd1` with the same QA-only motion capture hook. Each pair shows the same board, play state and ring angles.

| Level | Case | Before | After |
| --- | --- | --- | --- |
| 225 | Closest crossing points, 24.30 px apart on rings 2 and 5 | [Rest](before/level-225-rest.png) | [Rest](after/level-225-rest.png) |
| 251 | 25.94 px apart on rings 1 and 5 | [Rest](before/level-251-rest.png) | [Rest](after/level-251-rest.png) |
| 174 | 27.05 px apart on rings 3 and 4 | [Rest](before/level-174-rest.png) | [Rest](after/level-174-rest.png) |
| 148 | 27.09 px apart and 23 possible overlapping triples | [Rest](before/level-148-rest.png) | [Rest](after/level-148-rest.png) |
| 197 | Most possible overlapping triples on one board, 26 | [Rest](before/level-197-rest.png) | [Rest](after/level-197-rest.png) |
| 202 | 24 possible triples and five simultaneous tubes at rest | [Rest](before/level-202-rest.png) | [Rest](after/level-202-rest.png) |
| 264 | Largest measured overlap area at rest, approximately 5,616 px² with three or more tubes | [Rest](before/level-264-rest.png) | [Rest](after/level-264-rest.png) |
| 197 | Ring 8 held 0.2558 steps from the logical detent | [Drag](before/level-197-drag.png) | [Drag](after/level-197-drag.png) |
| 197 | Ring 8 still sliding, 0.5091 steps from the target | [Slide](before/level-197-slide.png) | [Slide](after/level-197-slide.png) |

Distances use the catalog centerlines and a 34 px tube diameter. The level 225 crossing span is 0.715× that diameter. Triple counts use complete annuli, including the antialias margin, so the order works for any position of the gaps. The at-rest area estimate samples the starting silhouettes on a 2 px grid, using the rounded caps and the solid tube boundary. Five was the maximum number of simultaneous tubes measured at rest.

The campaign has 2,909 crossing pairs. Of these, 1,101 have merged lenses and use one depth order. There are 2,211 potentially overlapping triples across the catalog and 731 cyclic preferences with the original crossing convention and first-over merged order. The solver retains alternating depth for all 1,808 separated pairs. It reverses which ring goes first on 263 of those pairs to keep the overlaps acyclic.

Regenerate the screenshots with the [capture script](../../../.github/qa/capture-weave.mjs). Serve a Web QA export and pass its index URL and the output directory to the script.

```sh
node .github/qa/capture-weave.mjs http://127.0.0.1:8765/web-qa/index.html docs/qa/t10b/after
```

For the baseline, export `7a32fd1` in a separate worktree with only the T10b QA motion hook in `ui/ring_game.gd`, then point the capture script at that export. The motion hook holds an actual interpolated frame after pointer input using the same fixed spring timestep in both builds.
