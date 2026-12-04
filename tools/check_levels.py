"""Validate catalog geometry, difficulty metadata, and shortest solutions."""

import json
from dataclasses import replace
from itertools import combinations
from math import asin, degrees, dist, hypot, inf, isfinite, radians, sin, tau
from pathlib import Path
from time import perf_counter

from level_patterns import PATTERNS, matches
from ring_solver import (STEP_ANGLE, STEP_COUNT, Puzzle, SearchBudgetExceeded, angle_difference, crossing_angles,
                         minimum_clearance, rings_from_level)

CATALOG = Path(__file__).resolve().parents[1] / "data" / "levels" / "catalog.json"
BOARD_WIDTH = 600
BOARD_HEIGHT = 530
EDGE_MARGIN = 24
RING_STROKE_RADIUS = 17
RING_EXTENT = RING_STROKE_RADIUS + 0.86  # Includes the renderer's antialias fringe.
MIN_GAP_OPENING = 6
MIN_SOLID_ARC = radians(90)
MIN_GAP_SEPARATION = radians(150)
MIN_DOUBLE_GAP_SWEEP = 30
GAP_CLEARANCE = radians(3)
LEVEL_COUNT = 300
INTRO = {"gear": 8, "double_gap": 16, "chain": 31, "ice": 46, "key_lock": 61}
CHAPTER_RANGES = (
    (1, 4), (3, 6), (5, 8), (6, 10), (8, 12),
    (8, 12), (9, 13), (9, 13), (10, 14), (10, 14),
    (11, 15), (11, 15), (11, 16), (12, 16), (12, 16),
)


def is_hard(level):
    # The chapter midpoint is a breather; the final board is a challenge.
    return level >= 120 and level % 20 == 0


def move_slack(level):
    return 3 if level <= 40 else 1 if is_hard(level) else 2


def require(condition, message):
    if not condition:
        raise ValueError(message)


def number(value):
    return type(value) in (int, float) and isfinite(value)


def layout_signature(rings):
    """Identify the same circle arrangement under reordering and rigid transforms."""
    return tuple(sorted(
        (ring.radius, tuple(sorted(
            (other.radius, round(dist(ring.center, other.center) ** 2, 6))
            for other in rings if other is not ring
        ))) for ring in rings
    ))


def inside_board(ring):
    x, y = ring.center
    reach = ring.radius + RING_STROKE_RADIUS + EDGE_MARGIN
    return reach <= x <= BOARD_WIDTH - reach and reach <= y <= BOARD_HEIGHT - reach


def contact_probes(neighbors, crossings, index):
    """Crossing angles and neighbor footprints, paired at each detent."""
    for neighbor, angles in neighbors.items():
        pair = tuple((angle, RING_EXTENT / max(0.2, abs(sin(angle - other))))
                     for angle, other in zip(angles, crossings[neighbor][index]))
        for step in range(STEP_COUNT):
            yield tuple(((angle - step * STEP_ANGLE) % tau, footprint)
                        for angle, footprint in pair)


def gap_opening(radius, gap, probes):
    """Minimum clear distance on the more open side of each covered crossing."""
    start, sweep = gap
    opening = inf
    for angle, footprint in probes:
        offset = (angle - start) % tau
        if offset <= sweep:
            opening = min(opening, max(offset, sweep - offset) * radius - footprint)
    return opening


def contact_opening(radius, gaps, pairs):
    """Minimum clearance on both sides of each crossing when both are open."""
    opening = inf
    for pair in pairs:
        clearances = []
        for angle, footprint in pair:
            for start, sweep in gaps:
                offset = (angle - start) % tau
                if offset <= sweep:
                    clearances.append(min(offset, sweep - offset) * radius - footprint)
                    break
        if len(clearances) == 2:
            opening = min(opening, *clearances)
    return opening


def gap_separation(gaps):
    if len(gaps) < 2:
        return inf
    (start, sweep), (other, other_sweep) = gaps
    return abs(angle_difference(start + sweep / 2, other + other_sweep / 2))


def solid_arc(radius, gaps):
    """Shortest uninterrupted centerline between rounded caps, in radians."""
    if len(gaps) < 2:
        return inf
    (start, sweep), (other, other_sweep) = gaps
    separation = (other - start) % tau
    cap_trim = asin(RING_STROKE_RADIUS / radius)
    return min(separation - sweep, tau - separation - other_sweep) - 2 * cap_trim


def mechanics(level):
    rings = level["rings"]
    return {
        "gear": bool(level["gear_links"]),
        "double_gap": any(len(ring["gaps"]) == 2 for ring in rings),
        "chain": any(ring.get("chain") for ring in rings),
        "ice": any(ring.get("ice") for ring in rings),
        "key_lock": any("lock" in ring for ring in rings),
    }


def validate_level(level, number_in_catalog, layouts):
    require(type(level["id"]) is int and level["id"] == number_in_catalog, "wrong level ID")
    require(level["pattern"] in PATTERNS, "invalid layout pattern")
    scale = level.get("board_scale", 1)
    require(number(scale) and 1 <= scale, "invalid board scale")
    specs = level["rings"]
    require(isinstance(specs, list) and 2 <= len(specs) <= 8, "expected 2–8 rings")
    for index, ring in enumerate(specs):
        center, radius, gaps, step = (ring[key] for key in ("center", "radius", "gaps", "step"))
        require(isinstance(center, list) and len(center) == 2 and all(map(number, center)), "invalid center")
        require(number(radius) and 60 - 1e-8 <= radius / scale <= 120 + 1e-8, "radius must be 60–120 px")
        require(isinstance(gaps, list) and 1 <= len(gaps) <= 2, "expected one or two gaps")
        min_sweep = MIN_DOUBLE_GAP_SWEEP if len(gaps) == 2 else 40
        for gap in gaps:
            require(isinstance(gap, list) and len(gap) == 2 and all(map(number, gap))
                    and 0 <= gap[0] < 360 and min_sweep <= gap[1] <= 110,
                    f"invalid {min_sweep}–110° gap arc")
        if len(gaps) == 2:
            separation = (gaps[1][0] - gaps[0][0]) % 360
            require(gaps[0][1] < separation < 360 - gaps[1][1], "gaps overlap or touch")
        require(type(step) is int and 0 <= step < 12, "invalid starting step")
        chain = ring.get("chain", [])
        require(isinstance(chain, list) and len(chain) <= 2
                and all(type(other) is int and 0 <= other < len(specs) and other != index for other in chain)
                and len(set(chain)) == len(chain), "invalid chain endpoints")
        lock = ring.get("lock", -1)
        require(type(lock) is int and (lock == -1 or 0 <= lock < len(specs) and lock != index), "invalid key index")
        require(type(ring.get("ice", False)) is bool, "invalid ice flag")

    rings = rings_from_level(level)
    stage_rings = [replace(ring, center=tuple(coordinate / scale for coordinate in ring.center),
                           radius=ring.radius / scale) for ring in rings]
    require(all(map(inside_board, stage_rings)), "ring violates the 24 px board margin")
    for first, second in combinations(rings, 2):
        distance = hypot(first.center[0] - second.center[0], first.center[1] - second.center[1])
        require(min(abs(distance - edge) for edge in
                    (abs(first.radius - second.radius), first.radius + second.radius)) > 0.001,
                "coincident circles or near tangency could change the crossing count")
    crossings = crossing_angles(rings)
    require(all(crossings), "every ring must cross another ring")
    clearance = minimum_clearance(rings, crossings)
    require(clearance >= GAP_CLEARANCE, f"gap-edge clearance is {degrees(clearance):.3f}°, needs ≥3°")
    for index, ring in enumerate(rings):
        pairs = tuple(contact_probes(crossings[index], crossings, index))
        probes = tuple(probe for pair in pairs for probe in pair)
        # The shader measures lengths in board space. Use portrait pixels at the gate.
        opening = min(gap_opening(ring.radius, gap, probes) for gap in ring.gaps) / scale
        require(opening >= MIN_GAP_OPENING,
                f"ring {index + 1} gap opening is {opening:.3f} px, needs ≥{MIN_GAP_OPENING} px")
        arc = solid_arc(ring.radius, ring.gaps)
        require(arc >= MIN_SOLID_ARC, f"ring {index + 1} solid arc is {degrees(arc):.3f}°, needs ≥90°")
        require(gap_separation(ring.gaps) >= MIN_GAP_SEPARATION,
                f"ring {index + 1} gap centers need a separation of ≥150°")
        clear = contact_opening(ring.radius, ring.gaps, pairs) / scale
        require(clear >= MIN_GAP_OPENING,
                f"ring {index + 1} both-crossing clearance is {clear:.3f} px, needs ≥{MIN_GAP_OPENING} px")
    signature = layout_signature(stage_rings)
    require(signature not in layouts, f"same layout as level {layouts.get(signature)}")
    require(matches(level["pattern"], stage_rings), "ring arrangement does not match the declared pattern")

    links = level["gear_links"]
    require(isinstance(links, list), "invalid gear list")
    unique_links = set()
    for pair in links:
        require(isinstance(pair, list) and len(pair) == 2 and all(type(index) is int for index in pair)
                and 0 <= pair[0] < pair[1] < len(rings), "invalid gear endpoints")
        key = tuple(pair)
        require(key not in unique_links, "duplicate gear link")
        unique_links.add(key)
    for name, active in mechanics(level).items():
        if number_in_catalog <= INTRO[name]:
            require(active == (number_in_catalog == INTRO[name]), f"{name} must debut at level {INTRO[name]}")

    puzzle = Puzzle(rings, links, crossings)
    require(puzzle.initial == puzzle.settled_initial, "rings release before the first move")
    limit, optimum, slack = (level[key] for key in ("move_limit", "optimum", "slack"))
    chapter = (number_in_catalog - 1) // 20
    low, high = CHAPTER_RANGES[chapter]
    require(all(type(value) is int for value in (limit, optimum, slack)) and low <= optimum <= high,
            "invalid chapter move budget")
    require(level.get("hard", False) is is_hard(number_in_catalog), "incorrect hard-level label")
    require(slack == move_slack(number_in_catalog), "incorrect slack for level")
    require(limit == optimum + slack, "move limit must equal optimum + slack")
    try:
        path = puzzle.solve(optimum, budget=4000)
    except SearchBudgetExceeded as error:
        raise ValueError("A* exceeds expansion budget") from error
    require(path is not None and len(path) == optimum, "catalog optimum does not match A*")
    solution = level["solution"]
    require(isinstance(solution, list) and len(solution) == optimum, "missing optimal solution")
    for move in solution:
        require(isinstance(move, list) and len(move) == 2 and all(type(value) is int for value in move)
                and 0 <= move[0] < len(rings) and move[1] in (-1, 1), "invalid solution move")
    require(puzzle.replay(solution, limit), "stored optimal solution does not win")
    layouts[signature] = number_in_catalog
    return clearance


def validate_catalog(catalog):
    require(type(catalog["version"]) is int and catalog["version"] == 3, "expected schema version 3")
    levels = catalog["levels"]
    require(isinstance(levels, list) and len(levels) == LEVEL_COUNT, f"expected {LEVEL_COUNT} levels")
    layouts = {}
    clearances = []
    for index, level in enumerate(levels, 1):
        try:
            clearances.append(validate_level(level, index, layouts))
        except (KeyError, TypeError, ValueError) as error:
            raise ValueError(f"Level {index}: {error}") from error
    require({level["pattern"] for level in levels} == set(PATTERNS), "catalog must cover every layout pattern")
    require({len(level["rings"]) for level in levels} == set(range(2, 9)), "catalog must cover counts 2–8")
    require(sum(len(level["rings"]) >= 6 for level in levels[:23]) >= 2,
            "the opening 23 levels need at least two boards with six or more rings")
    opening_widths = {width for level in levels[:23] for ring in level["rings"] for _, width in ring["gaps"]}
    require(len(opening_widths) >= 6, "the opening 23 levels need varied gap widths")
    require(sum(len({ring["radius"] for ring in level["rings"]}) > 1 for level in levels) * 10 >= 3 * LEVEL_COUNT,
            "at least 30% of levels must use mixed radii")
    for start in range(LEVEL_COUNT - 9):
        require(len({level["pattern"] for level in levels[start:start + 10]}) >= 4,
                f"levels {start + 1}–{start + 10} have fewer than four layouts")
    for previous, current in zip(levels, levels[1:]):
        require((previous["pattern"], len(previous["rings"])) != (current["pattern"], len(current["rings"])),
                "consecutive levels have the same layout and ring count")
    for index in range(4, LEVEL_COUNT, 5):
        require(levels[index]["optimum"] < levels[index - 1]["optimum"], f"level {index + 1} must be a breather")
    require(any(sum(mechanics(level).values()) >= 4 for level in levels[61:100]), "missing combined mechanics")
    for start in range(100, LEVEL_COUNT, 20):
        chapter = levels[start:start + 20]
        low, high = CHAPTER_RANGES[start // 20]
        require({level["optimum"] for level in chapter} >= {low, high},
                f"chapter {start // 20 + 1} must reach both ends of its move range")
        require(chapter[-1]["optimum"] >= high - 1, "hard finale must be near the chapter maximum")
        active = [mechanics(level) for level in chapter]
        for first, second in (("ice", "gear"), ("chain", "key_lock"), ("double_gap", "ice")):
            require(any(board[first] and board[second] for board in active), f"missing {first}+{second} in chapter")
    return min(clearances)


def main():
    start = perf_counter()
    try:
        minimum = validate_catalog(json.loads(CATALOG.read_text(encoding="utf-8")))
    except (KeyError, OSError, TypeError, ValueError) as error:
        raise SystemExit(f"Invalid catalog: {error}") from error
    print(f"Verified {LEVEL_COUNT} schema-3 levels with A* in {perf_counter() - start:.2f}s "
          f"(minimum gap-edge clearance {degrees(minimum):.3f}°).")


if __name__ == "__main__":
    main()
