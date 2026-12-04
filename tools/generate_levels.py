"""Build the deterministic 300-level catalog."""

import json
from dataclasses import replace
from itertools import combinations
from math import cos, degrees, dist, radians, sin, tau
from random import Random

from check_levels import (CATALOG, CHAPTER_RANGES, GAP_CLEARANCE, INTRO, MIN_GAP_OPENING,
                          MIN_DOUBLE_GAP_SWEEP, MIN_GAP_SEPARATION, MIN_SOLID_ARC, contact_opening,
                          contact_probes,
                          gap_opening, gap_separation, inside_board, is_hard,
                          layout_signature, move_slack, solid_arc, validate_catalog)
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


def pick_gaps(rng, radius, neighbors, pairs, double):
    probes = tuple(probe for pair in pairs for probe in pair)
    # The edges repeat every 30 degrees. Test their phases once per ring.
    angles = [angle % (tau / 12) for pair in neighbors.values() for angle in pair]
    period = tau / 12
    safe = [phase for phase in range(30)
            if all(abs((angle - radians(phase) + period / 2) % period - period / 2)
                   >= GAP_CLEARANCE + radians(0.015) for angle in angles)]
    widths = (40, 44, 48, 52, 56, 60, 64, 70, 76, 82, 88, 90, 97, 104, 110)
    if double:
        widths = (MIN_DOUBLE_GAP_SWEEP, 34, 36, 38) + widths
    options = [(phase, width) for phase in safe for width in widths
               if (phase + width) % 30 in safe
               and gap_opening(radius, (radians(phase), radians(width)), probes) >= MIN_GAP_OPENING]
    rng.shuffle(options)
    for phase, width in options:
        start = phase + rng.randrange(12) * 30
        primary = radians(start), radians(width)
        if contact_opening(radius, (primary,), pairs) < MIN_GAP_OPENING:
            continue
        if not double:
            return (primary,)
        for other, sweep in options:
            nearest = round((start + 180 - other) / 30)
            for detent in (nearest, nearest - 1, nearest + 1):
                secondary = radians((other + detent * 30) % 360), radians(sweep)
                gaps = primary, secondary
                if (solid_arc(radius, gaps) >= MIN_SOLID_ARC
                        and gap_separation(gaps) >= MIN_GAP_SEPARATION
                        and contact_opening(radius, gaps, pairs) >= MIN_GAP_OPENING):
                    return gaps
    return ()


def selected_mechanics(level):
    choices = {name for name, debut in INTRO.items() if level == debut}
    for name, period, phase in (("gear", 3, 0), ("double_gap", 3, 1), ("chain", 3, 2),
                                ("ice", 3, 0), ("key_lock", 3, 1)):
        if level > INTRO[name] and (level % period == phase or level >= 71 and level % 4 == 0):
            choices.add(name)
    return choices


def make_level(index, pattern, rings, gears, path):
    slack = move_slack(index)
    limit = len(path) + slack
    specs = []
    for ring in rings:
        spec = {"center": ring.center, "radius": ring.radius,
                "gaps": [[round(degrees(angle), 6) for angle in gap] for gap in ring.gaps], "step": ring.step}
        for name, value, default in (("chain", ring.chain, ()), ("ice", ring.ice, False), ("lock", ring.lock, -1)):
            if value != default:
                spec[name] = value
        specs.append(spec)
    level = {"id": index, "pattern": pattern, "rings": specs, "gear_links": gears,
             "move_limit": limit, "optimum": len(path), "slack": slack, "solution": path}
    if is_hard(index):
        level["hard"] = True
    return level


def first_level(rng):
    circles = [Ring((226, 265), 116, ()), Ring((375, 265), 112, ())]
    crossing = crossing_angles(circles)
    probes = [tuple(contact_probes(row, crossing, i)) for i, row in enumerate(crossing)]
    # Retain a simple one-move tutorial, with new circles and new gap widths.
    for _ in range(3000):
        rings = [replace(ring, gaps=pick_gaps(rng, ring.radius, neighbors, probes[i], False),
                         step=rng.randrange(12))
                 for i, (ring, neighbors) in enumerate(zip(circles, crossing))]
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


def generate_level(rng, index, target, layouts, pattern=None, mechanics=None, previous=None):
    if index == 1:
        return first_level(rng)
    pattern = pattern or PATTERNS[(index - 1) % len(PATTERNS)]
    if index == 100:
        pattern = "two_rows"
    ceiling = min(8, 4 + index // 14 + int(19 <= index < 28))
    allowed = [count for count in COUNTS[pattern] if count <= ceiling]
    if index in (19, 23):
        allowed = [6]
    if not allowed:
        allowed = [COUNTS[pattern][0]]
    if mechanics is None:
        mechanics = selected_mechanics(index)
    if previous and previous["pattern"] == pattern:
        allowed = [count for count in allowed if count != len(previous["rings"])]

    for attempt in range(1600 if index <= 100 else 3600):
        count = rng.choice(allowed)
        if index > 100 and target >= 12 and attempt % 5 < 3:
            count = max(allowed)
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
        probes = [tuple(contact_probes(row, crossing, slot)) for slot, row in enumerate(crossing)]
        rings = [replace(ring, gaps=pick_gaps(rng, ring.radius, row, probes[slot], False))
                 for slot, (ring, row) in enumerate(zip(circles, crossing))]
        if not all(ring.gaps for ring in rings):
            continue
        if "double_gap" in mechanics:
            for slot in sorted(order, key=lambda slot: -rings[slot].radius):
                gaps = pick_gaps(rng, rings[slot].radius, crossing[slot], probes[slot], True)
                if gaps:
                    rings[slot] = replace(rings[slot], gaps=gaps)
                    break
            else:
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
        if index > 100 and "ice" in mechanics and "gear" in mechanics:
            edges = [edge for edge in edges if order[0] in edge]
        gears = [rng.choice(edges)] if "gear" in mechanics else []
        puzzle = Puzzle(rings, gears, crossing)
        steps = [[step for step, blocked in enumerate(row) if blocked or ring.ice or ring.chain or ring.lock >= 0]
                 for row, ring in zip(puzzle.blockers, rings)]
        if not all(steps):
            continue
        for _ in range(9):
            initial_steps = [rng.choice(row) for row in steps]
            initial = puzzle.state_for(initial_steps)
            if initial != puzzle.settle(initial):
                continue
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
    # Separate streams preserve the first 100 boards and keep later choices independent
    # of the number of geometry candidates A* rejects.
    schedule = Random(SEED + 1)
    mechanics_pool = ("gear", "double_gap", "chain", "ice", "key_lock")
    pairs = (("ice", "gear"), ("chain", "key_lock"), ("double_gap", "ice"))
    offsets = (1, 2, 2, 3, 0, 2, 3, 3, 4, 1, 2, 3, 3, 4, 1, 3, 3, 4)
    for chapter in range(5, len(CHAPTER_RANGES)):
        low, high = CHAPTER_RANGES[chapter]
        pair_slots = dict(zip(schedule.sample(range(20), len(pairs)), pairs))
        targets = tuple(min(high, low + offset) for offset in offsets) + (high, high - 1)
        for slot, target in enumerate(targets):
            index = chapter * 20 + slot + 1
            mechanics = set(schedule.sample(mechanics_pool, 2 if slot in (4, 9, 14) else schedule.randint(2, 4)))
            mechanics.update(pair_slots.get(slot, ()))
            previous = levels[-1]
            recent = {level["pattern"] for level in levels[-9:]}
            patterns = list(PATTERNS)
            schedule.shuffle(patterns)
            for pattern in patterns:
                if len(recent | {pattern}) < 4:
                    continue
                if target >= 13 and max(COUNTS[pattern]) < 5:
                    continue
                try:
                    level = generate_level(Random(SEED + index), index, target, layouts, pattern, mechanics, previous)
                except RuntimeError:
                    continue
                break
            else:
                raise RuntimeError(f"No level {index} with optimum {target} and mechanics {sorted(mechanics)}")
            levels.append(level)
            layouts.add(layout_signature(rings_from_level(level)))
            print(f"Level {index:03}: optimum {target}, {len(level['rings'])} rings, {level['pattern']}", flush=True)
    encoded = ",\n".join("    " + json.dumps(level, ensure_ascii=False) for level in levels)
    catalog = '{\n  "version": 3,\n  "levels": [\n' + encoded + "\n  ]\n}\n"
    validate_catalog(json.loads(catalog))
    CATALOG.write_text(catalog, encoding="utf-8")


if __name__ == "__main__":
    main()
