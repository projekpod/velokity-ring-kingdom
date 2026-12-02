# T10c board audit

## Before, 1.0.1 (348f929)

The audit starts each of the 300 boards and replays its stored optimal solution. Move 0 is the untouched board. Wave 0 is the state immediately after the specified turn, at its target detent and before any automatic removal. Each later wave is the state after one automatic batch, including the empty board after the last batch.

| Measure | Before |
| --- | ---: |
| Levels | 300 |
| Starts and post-turn states | 3,499 |
| States including automatic waves | 5,335 |
| Crossing pairs on full boards | 2,909 |
| Merged crossing lenses | 1,101 |
| Reversed separated pairs | 263 |
| Locked pair occurrences with the same depth order at both crossings | 11,592 |
| Distinct conflicting pairs, across 268 levels | 1,034 |
| Rings that look free from the visible layers | 4,103 |
| Logically free rings that look locked | 0 |
| Logically free rings popped after their slides settled | 1,950 |

[Before event log](before.tsv) lists each conflicting pair and each misleading ring on the solution paths, using one-based ring indices. For the pair check, either ring's missing own-gap alignment is enough to call it locked. The ring check samples the rounded caps and the front visible tube at each crossing, accounting for ice, chain and key-lock markers. A solid ring in front at both points can look free even when a gap belongs to its neighbor. Using structural depth alone (before cap coverage), 2,072 ring occurrences look free. A separate replay on 348f929 drove the board’s actual spring and pop countdown and verified all 1,950 removals.

Yellow on level 11 and green and blue on level 14 are visible-layer false positives at the start. The stored level 13 path did not reproduce the reported red-ring false positive. The requested boards and the five densest 1.0.1 boards are in [before](before/). Density is the number of crossing pairs, with lower level ID breaking ties at the cutoff.

## After, 1.0.2

| Measure | 1.0.1 | 1.0.2 |
| --- | ---: | ---: |
| Levels | 300 | 300 |
| Starts and post-turn states | 3,499 | 3,499 |
| States including automatic waves | 5,335 | 5,341 |
| Crossing pairs on full boards | 2,909 | 2,951 |
| Merged crossing lenses | 1,101 | 0 |
| Reversed separated pairs | 263 | 0 |
| Locked pair occurrences with the same order at both crossings | 11,592 | 0 |
| Rings that falsely look free | 4,103 | 0 |
| Free rings that falsely look locked | 0 | 0 |
| Logically free rings popped after their slides settled | 1,950 | 1,950 |

The new board draws two short dashes in the owning ring’s color where its gap aligns with a crossing. This makes the gap readable when a neighbor occupies the crossing. If the guides are ignored and only the frontmost tube is read, the old heuristic still flags 2,462 occurrences. The appearance check includes the guides the player sees. The replay renders every detent through the production board surface and checks its uploaded depth order and gap guides against the puzzle. It also drives the real animation step to verify that no pending wave pops early. The acyclic depth check covers the entire tube outlines independently of gap rotation. Centerline tests additionally sample 24 mixtures of detents and fractional rotations on each board.

[Layout changes](layouts.tsv) lists all 296 affected levels. Centers and/or radii changed on 254 boards, of which 167 also use a fitted board scale. Another 42 use only scale to preserve their circle arrangement while narrowing the projected stroke. The four boards with original geometry are 1, 3, 8 and 13. The maximum scale is 3.77 on level 279, which gives a 9.0 px stroke at 720×1280. Every crossing pair has more than five visible pixels of clearance past the two tube extents. The smallest margin is 5.021 px on level 267.

All 300 minimum move counts and move limits match 1.0.1. The solver proofs selected new optimal paths on 146 boards and adjusted starting detents on 25 to preserve the same minimum. The catalog keeps ring counts, gap arcs, mechanics, chapters and layout families.


## Portrait QA at 720×1280

[Before](before/) and [after](after/) show levels 11, 13 and 14, the five densest 1.0.1 boards (197, 213, 250, 239 and 254), and the five densest 1.0.2 boards (197, 213, 281, 202 and 160). The matched sets contain 11 captures each.
