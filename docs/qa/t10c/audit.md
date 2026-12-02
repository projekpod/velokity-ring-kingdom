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
| Logically free rings removed by the model | 1,950 |

[Before event log](before.tsv) lists each conflicting pair and each misleading ring on the solution paths, using one-based ring indices. For the pair check, either ring's missing own-gap alignment is enough to call it locked. The ring check samples the rounded caps and the front visible tube at each crossing, accounting for ice, chain and key-lock markers. A solid ring in front at both points can look free even when a gap belongs to its neighbor. Using structural depth alone (before cap coverage), 2,072 ring occurrences look free.

Yellow on level 11 and green and blue on level 14 are visible-layer false positives at the start. The stored level 13 path did not reproduce the reported red-ring false positive. The requested boards and the five densest 1.0.1 boards are in [before](before/). Density is the number of crossing pairs, with lower level ID breaking ties at the cutoff.
