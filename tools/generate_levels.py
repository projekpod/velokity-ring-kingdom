"""Build the deterministic 100-level T08a catalog."""

import json
from dataclasses import replace
from itertools import combinations
from math import cos, degrees, dist, radians, sin, tau
from random import Random

from check_levels import CATALOG, GAP_CLEARANCE, INTRO, inside_board, layout_signature, validate_catalog
from level_patterns import COUNTS, PATTERNS, centers
from ring_solver import Puzzle, Ring, SearchBudgetExceeded, crossing_angles, rings_from_level

SEED = 81260
SEARCH_BUDGET = 1500
TARGETS = (
    1, 1, 2, 2, 1, 2, 3, 2, 4, 2, 3, 3, 4, 3, 2, 3, 3, 4, 4, 2,
    3, 4, 4, 5, 3, 4, 5, 5, 6, 3, 4, 5, 6, 6, 4, 5, 6, 6, 6, 4,
    5, 6, 6, 7, 5, 5, 6, 7, 8, 5, 6, 7, 7, 8, 5, 6, 7, 8, 8, 6,
    6, 7, 8, 8, 6, 7, 8, 9, 9, 6, 7, 8, 9, 10, 7, 8, 9, 9, 10, 7,
    8, 9, 10, 11, 8, 9, 10, 11, 12, 8, 9, 10, 11, 12, 8, 9, 10, 11, 12, 8,
)


def geometry(rng, pattern, count, mixed):
    radius = rng.randint(105, 119) if count <= 3 else rng.randint(82, 106) if count <= 5 else rng.randint(69, 92)
    tilt = rng.uniform(-0.22, 0.22)
    scale = rng.uniform(0.79, 1.08)
    return [
        Ring((round(300 + scale * (cx * cos(tilt) - cy * sin(tilt)) + rng.randint(-7, 7)),
              round(265 + scale * (cx * sin(tilt) + cy * cos(tilt)) + rng.randint(-7, 7))),
             min(120, max(60, radius + rng.randint(-12, 12))) if mixed else radius, ())
        for cx, cy in centers(pattern, count)
    ]


def connected(crossings):
    todo = [0]
    visited = {0}
    for index in todo:
        for other in crossings[index]:
            if other not in visited:
                visited.add(other)
                todo.append(other)
    return len(visited) == len(crossings)


def pick_gaps(rng, neighbors, double):
    # The edges repeat every 30 degrees. Test their phases once per ring.
    angles = [angle % (tau / 12) for pair in neighbors.values() for angle in pair]
    period = tau / 12
    safe = [phase for phase in range(30)
            if all(abs((angle - radians(phase) + period / 2) % period - period / 2)
                   >= GAP_CLEARANCE + radians(0.015) for angle in angles)]
    widths = (40, 44, 48, 52, 56, 60, 64, 70, 76, 82, 88, 90, 97, 104, 110)
    options = [(phase, width) for phase in safe for width in widths if (phase + width) % 30 in safe]
    if not options:
        return ()
    phase, width = rng.choice(options)
    start = phase + rng.randrange(12) * 30
    arcs = [(start, width)]
    if double:
        other, sweep = rng.choice(options)
        opposite = (other + ((start + 150 - other) // 30) * 30) % 360
        arcs.append((opposite, sweep))
    return tuple(tuple(map(radians, gap)) for gap in arcs)


def selected_mechanics(level):
    choices = {name for name, debut in INTRO.items() if level == debut}
    for name, period, phase in (("gear", 3, 0), ("double_gap", 3, 1), ("chain", 3, 2),
                                ("ice", 3, 0), ("key_lock", 3, 1)):
        if level > INTRO[name] and (level % period == phase or level >= 71 and level % 4 == 0):
            choices.add(name)
    return choices


def make_level(index, pattern, rings, gears, path):
    slack = 3 if index <= 20 else 2 if index <= 60 else 1
    limit = len(path) + slack
    specs = []
    for ring in rings:
        spec = {"center": ring.center, "radius": ring.radius,
                "gaps": [[round(degrees(angle), 6) for angle in gap] for gap in ring.gaps], "step": ring.step}
        for name, value, default in (("chain", ring.chain, ()), ("ice", ring.ice, False), ("lock", ring.lock, -1)):
            if value != default:
                spec[name] = value
        specs.append(spec)
    return {"id": index, "pattern": pattern, "rings": specs, "gear_links": gears,
            "move_limit": limit, "optimum": len(path), "slack": slack, "solution": path}


def first_level(rng):
    circles = [Ring((226, 265), 116, ()), Ring((375, 265), 112, ())]
    crossing = crossing_angles(circles)
    # Retain a simple one-tap tutorial, with new circles and new gap widths.
    for _ in range(3000):
        rings = [replace(ring, gaps=pick_gaps(rng, neighbors, False), step=rng.randrange(12))
                 for ring, neighbors in zip(circles, crossing)]
        if not all(ring.gaps for ring in rings):
            continue
        puzzle = Puzzle(rings, [], crossing)
        if puzzle.initial != puzzle.settled_initial or puzzle.turn(puzzle.initial, 0, 1) != 0:
            continue
        state = puzzle.initial
        for _ in range(4):
            state = puzzle.turn(state, 1, 1)
            if not state:
                break
        if state and puzzle.turn(puzzle.initial, 1, -1):
            return make_level(1, "chain", rings, [], [(0, 1)])
    raise RuntimeError("Could not create the opening tutorial")


def generate_level(rng, index, target, layouts):
    if index == 1:
        return first_level(rng)
    pattern = PATTERNS[(index - 1) % len(PATTERNS)]
    if index == 100:
        pattern = "two_rows"
    ceiling = min(8, 4 + index // 14 + int(19 <= index < 28))
    allowed = [count for count in COUNTS[pattern] if count <= ceiling]
    if index in (19, 23):
        allowed = [6]
    if not allowed:
        allowed = [COUNTS[pattern][0]]
    mechanics = selected_mechanics(index)

    for attempt in range(1600):
        count = rng.choice(allowed)
        if index in (75, 100) and 8 in allowed and attempt < 600:
            count = 8
        circles = geometry(rng, pattern, count, mixed=index % 4 != 0)
        if not all(map(inside_board, circles)) or layout_signature(circles) in layouts:
            continue
        if any(min(abs(dist(a.center, b.center) - edge) for edge in
                   (abs(a.radius - b.radius), a.radius + b.radius)) < 2 for a, b in combinations(circles, 2)):
            continue
        crossing = crossing_angles(circles)
        if not connected(crossing):
            continue
        order = rng.sample(range(count), count)
        later = order[-1]
        double = order[count // 2] if "double_gap" in mechanics else -1
        rings = [replace(ring, gaps=pick_gaps(rng, row, slot == double))
                 for slot, (ring, row) in enumerate(zip(circles, crossing))]
        if not all(ring.gaps for ring in rings):
            continue
        if "chain" in mechanics:
            rings[later] = replace(rings[later], chain=tuple(sorted(order[:1 + int(count >= 4 and index % 2 == 0)])))
        if "ice" in mechanics:
            frozen = order[0]
            rings[frozen] = replace(rings[frozen], ice=True)
        if "key_lock" in mechanics:
            locked = order[-2] if count >= 3 and "chain" in mechanics else later
            rings[locked] = replace(rings[locked], lock=order[0])
        edges = [(i, j) for i, row in enumerate(crossing) for j in row if i < j]
        gears = [rng.choice(edges)] if "gear" in mechanics else []
        puzzle = Puzzle(rings, gears, crossing)
        steps = [[step for step, blocked in enumerate(row) if blocked or ring.ice or ring.chain or ring.lock >= 0]
                 for row, ring in zip(puzzle.blockers, rings)]
        if not all(steps):
            continue
        for _ in range(9):
            initial_steps = [rng.choice(row) for row in steps]
            initial = puzzle.state_for(initial_steps)
            try:
                path = puzzle.solve(target, start=initial, budget=SEARCH_BUDGET)
            except SearchBudgetExceeded:
                continue
            if path is not None and len(path) == target:
                return make_level(index, pattern, [replace(ring, step=step) for ring, step in zip(rings, initial_steps)],
                                  gears, path)
    raise RuntimeError(f"Could not generate level {index} ({pattern}) with optimum {target}")


def main():
    rng = Random(SEED)
    layouts = set()
    levels = []
    for index, target in enumerate(TARGETS, 1):
        level = generate_level(rng, index, target, layouts)
        levels.append(level)
        layouts.add(layout_signature(rings_from_level(level)))
        print(f"Level {index:03}: optimum {target}, {len(level['rings'])} rings, {level['pattern']}", flush=True)
    encoded = ",\n".join("    " + json.dumps(level, ensure_ascii=False) for level in levels)
    catalog = '{\n  "version": 3,\n  "levels": [\n' + encoded + "\n  ]\n}\n"
    validate_catalog(json.loads(catalog))
    CATALOG.write_text(catalog, encoding="utf-8")


if __name__ == "__main__":
    main()
