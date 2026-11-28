"""Build the deterministic T03 catalog using a seeded geometry and rotation search."""

import json
from dataclasses import replace
from itertools import combinations
from math import dist, radians
from random import Random

from check_levels import CATALOG, GAP_CLEARANCE, inside_board, layout_signature, validate_catalog
from ring_solver import Puzzle, Ring, STEP_ANGLE, crossing_angles, minimum_clearance

SEED = 31060
# Lower optima at regular intervals give the player a shorter puzzle after a peak.
TARGETS = (
    1, 1, 2, 2, 3, 3, 3, 3, 4, 4,
    3, 4, 4, 5, 5, 5, 6, 6, 6, 4,
    5, 6, 6, 7, 7, 7, 8, 8, 8, 6,
    7, 8, 8, 9, 9, 9, 10, 10, 10, 8,
    9, 9, 10, 10, 10, 11, 11, 11, 11, 9,
    10, 10, 11, 11, 11, 12, 12, 12, 10, 12,
)
SHAPES = {
    2: (
        ((220, 265, 118), (380, 265, 118)),
        ((300, 183, 113), (300, 347, 113)),
        ((223, 222, 111), (377, 308, 115)),
    ),
    3: (
        ((300, 155, 106), (390, 313, 106), (210, 313, 106)),
        ((145, 275, 100), (300, 205, 100), (454, 280, 100)),
        ((225, 163, 99), (365, 251, 107), (247, 368, 106)),
    ),
    4: (
        ((153, 265, 99), (300, 148, 97), (450, 265, 99), (300, 382, 97)),
        ((205, 167, 107), (394, 162, 100), (395, 365, 113), (205, 364, 106)),
        ((151, 175, 94), (313, 171, 94), (444, 290, 94), (280, 373, 94)),
    ),
    5: (
        ((300, 141, 91), (440, 229, 91), (387, 386, 91), (215, 386, 91), (161, 229, 91)),
        ((177, 161, 94), (429, 161, 94), (426, 355, 94), (174, 355, 94), (300, 258, 86)),
        ((150, 152, 86), (296, 166, 86), (438, 222, 86), (399, 374, 86), (242, 376, 86)),
    ),
}


def connected(crossings):
    todo = [0]
    visited = {0}
    for index in todo:
        for neighbor in crossings[index]:
            if neighbor not in visited:
                todo.append(neighbor)
                visited.add(neighbor)
    return len(visited) == len(crossings)


def pick_gaps(rng, crossings, target):
    widths = (44, 49, 54, 60, 66, 72, 78) if target < 7 else (40, 44, 49, 54, 60)
    gaps = []
    for neighbors in crossings:
        # Every edge repeats modulo one 30° step. Search the safe phases directly.
        angles = [angle for pair in neighbors.values() for angle in pair]
        safe = [
            (phase, width)
            for width in widths
            for phase in range(30)
            if all(abs((angle - radians(edge) + STEP_ANGLE / 2) % STEP_ANGLE - STEP_ANGLE / 2)
                   >= GAP_CLEARANCE for edge in (phase, phase + width) for angle in angles)
        ]
        if not safe:
            return None
        gaps.append(rng.choice(safe))
    return gaps


def make_level(index, rings, gaps, gears, path):
    optimum = len(path)
    slack = 3 if index <= 20 else 2 if index <= 44 else 1
    limit = optimum + slack
    puzzle = Puzzle(rings, gears)
    return {
        "id": index,
        "rings": [{"center": ring.center, "radius": ring.radius, "gap": gap, "step": ring.step}
                  for ring, gap in zip(rings, gaps)],
        "gear_links": gears,
        "move_limit": limit,
        "optimum": optimum,
        "slack": slack,
        "difficulty": {
            "optimum": optimum,
            "ring_count": len(rings),
            "gear_count": len(gears),
            "random_win_ratio": puzzle.random_win_ratio(limit, index),
        },
        "solution": path,
    }


def generate_level(rng, index, target, used_layouts):
    if index == 1:
        # Deliberate first lesson with a clear clockwise win on the gold ring.
        gap = (339, 42)
        rings = [Ring((x, y), radius, (tuple(map(radians, gap)),), step)
                 for (x, y, radius), step in zip(SHAPES[2][0], (0, 11))]
        return make_level(index, rings, [gap, gap], [], [(0, 1)]), layout_signature(rings)

    count = 2 if index <= 3 else 3 if index <= 10 else 4 if index <= 28 else 5
    if index in (30, 40, 50):
        count = 4
    for _ in range(1500):
        base = rng.choice(SHAPES[count])
        rings = [Ring((x + rng.randint(-8, 8), y + rng.randint(-8, 8)), r + rng.randint(-4, 4), ())
                 for x, y, r in base]
        if not all(map(inside_board, rings)):
            continue
        distances = [(dist(a.center, b.center), abs(a.radius - b.radius), a.radius + b.radius)
                     for a, b in combinations(rings, 2)]
        if any(min(abs(distance - lo), abs(distance - hi)) <= 0.001 for distance, lo, hi in distances):
            continue
        signature = layout_signature(rings)
        if signature in used_layouts:
            continue
        crossings = crossing_angles(rings)
        if not connected(crossings):
            continue
        gaps = pick_gaps(rng, crossings, target)
        if gaps is None:
            continue
        rings = [replace(ring, gaps=(tuple(map(radians, gap)),)) for ring, gap in zip(rings, gaps)]
        if minimum_clearance(rings, crossings) < GAP_CLEARANCE:
            continue
        edges = [(first, second) for first, neighbors in enumerate(crossings)
                 for second in neighbors if first < second]
        gear_count = 0 if index < 8 or index in (10, 20, 30, 50) else 1 + int(index >= 33 and index % 3 != 0)
        gears = sorted(rng.sample(edges, gear_count))

        puzzle = Puzzle(rings, gears, crossings)
        blocked_steps = [[step for step, blockers in enumerate(row) if blockers] for row in puzzle.blockers]
        if not all(blocked_steps):
            continue
        for _ in range(10):
            attempts = [replace(ring, step=rng.choice(steps)) for ring, steps in zip(rings, blocked_steps)]
            initial_rotations = sum(ring.step << shift for ring, shift in zip(attempts, puzzle.shifts))
            initial = (puzzle.all_rings << puzzle.rotation_bits) | initial_rotations
            path = puzzle.solve(target, start=initial)
            if path is not None and len(path) == target:
                return make_level(index, attempts, gaps, gears, path), signature
    raise RuntimeError(f"Could not generate level {index} with optimum {target}")


def main():
    rng = Random(SEED)
    levels = []
    layouts = set()
    for index, target in enumerate(TARGETS, 1):
        level, signature = generate_level(rng, index, target, layouts)
        levels.append(level)
        layouts.add(signature)
        print(f"Level {index:02}: optimum {target}, {len(level['rings'])} rings", flush=True)
    # Keep arrays and individual rings compact while leaving one level per line for diffs.
    encoded = ",\n".join("    " + json.dumps(level, separators=(", ", ": ")) for level in levels)
    encoded_catalog = '{\n  "version": 2,\n  "levels": [\n' + encoded + "\n  ]\n}\n"
    validate_catalog(json.loads(encoded_catalog))
    CATALOG.write_text(encoded_catalog, encoding="utf-8")


if __name__ == "__main__":
    main()
