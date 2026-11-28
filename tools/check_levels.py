"""Validate catalog geometry, difficulty metadata, and shortest solutions."""

import json
from itertools import combinations
from math import degrees, dist, hypot, isfinite, radians
from pathlib import Path
from time import perf_counter

from ring_solver import Puzzle, crossing_angles, minimum_clearance, rings_from_level

CATALOG = Path(__file__).resolve().parents[1] / "data" / "levels" / "catalog.json"
BOARD_WIDTH = 600
BOARD_HEIGHT = 530
EDGE_MARGIN = 24
RING_STROKE_RADIUS = 17
GAP_CLEARANCE = radians(3)
LEVEL_COUNT = 60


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


def validate_level(level, number_in_catalog, layouts):
    require(type(level["id"]) is int and level["id"] == number_in_catalog, "wrong level ID")
    require(isinstance(level["rings"], list) and 2 <= len(level["rings"]) <= 5, "expected 2–5 rings")
    for ring in level["rings"]:
        center, radius, gap, step = (ring[key] for key in ("center", "radius", "gap", "step"))
        require(isinstance(center, list) and len(center) == 2 and all(map(number, center)), "invalid center")
        require(number(radius) and radius > 0, "invalid radius")
        require(isinstance(gap, list) and len(gap) == 2 and all(map(number, gap))
                and 0 <= gap[0] < 360 and 0 < gap[1] < 360, "invalid gap arc in degrees")
        require(type(step) is int and 0 <= step < 12, "invalid starting step")

    rings = rings_from_level(level)
    require(all(map(inside_board, rings)), "ring violates the 24 px board margin")
    for first, second in combinations(rings, 2):
        distance = hypot(first.center[0] - second.center[0], first.center[1] - second.center[1])
        require(min(abs(distance - edge) for edge in
                    (abs(first.radius - second.radius), first.radius + second.radius)) > 0.001,
                "coincident circles or near tangency could change the crossing count")
    crossings = crossing_angles(rings)
    require(all(crossings), "every ring must cross another ring")
    clearance = minimum_clearance(rings, crossings)
    require(clearance >= GAP_CLEARANCE, f"gap-edge clearance is {degrees(clearance):.3f}°, needs ≥3°")
    signature = layout_signature(rings)
    require(signature not in layouts, f"same layout as level {layouts.get(signature)}")

    links = level["gear_links"]
    require(isinstance(links, list), "invalid gear list")
    unique_links = set()
    for pair in links:
        require(isinstance(pair, list) and len(pair) == 2 and all(type(index) is int for index in pair)
                and 0 <= pair[0] < pair[1] < len(rings), "invalid gear endpoints")
        key = tuple(pair)
        require(key not in unique_links, "duplicate gear link")
        unique_links.add(key)

    puzzle = Puzzle(rings, links, crossings)
    require(puzzle.initial == puzzle.settled_initial, "rings release before the first move")
    limit, optimum, slack = (level[key] for key in ("move_limit", "optimum", "slack"))
    require(all(type(value) is int for value in (limit, optimum, slack))
            and 1 <= optimum <= 12 and 1 <= slack <= 3, "invalid move budget")
    require(limit == optimum + slack, "move limit must equal optimum + slack")
    path = puzzle.solve(limit)
    require(path is not None, "puzzle cannot be solved within the move limit")
    require(len(path) == optimum, f"BFS optimum is {len(path)}, catalog says {optimum}")

    solution = level["solution"]
    require(isinstance(solution, list) and len(solution) == optimum, "missing optimal solution")
    for move in solution:
        require(isinstance(move, list) and len(move) == 2 and all(type(value) is int for value in move)
                and 0 <= move[0] < len(rings) and move[1] in (-1, 1), "invalid solution move")
    require(puzzle.replay(solution, optimum), "stored optimal solution does not win")
    difficulty = level["difficulty"]
    for key, expected in (("optimum", optimum), ("ring_count", len(rings)), ("gear_count", len(links))):
        require(type(difficulty[key]) is int and difficulty[key] == expected, f"incorrect difficulty {key}")
    ratio = difficulty["random_win_ratio"]
    require(number(ratio) and ratio == puzzle.random_win_ratio(limit, number_in_catalog),
            "incorrect random-win ratio")

    if number_in_catalog <= 5:
        require(len(rings) <= 3 and optimum <= 3 and slack == 3, "invalid tutorial difficulty")
    if number_in_catalog <= 8:
        require(bool(links) == (number_in_catalog == 8), "gear links must debut at level 8")
    layouts[signature] = number_in_catalog
    return clearance


def validate_catalog(catalog):
    require(type(catalog["version"]) is int and catalog["version"] == 2, "expected schema version 2")
    levels = catalog["levels"]
    require(isinstance(levels, list) and len(levels) == LEVEL_COUNT, "expected 60 levels")
    layouts = {}
    clearances = []
    for index, level in enumerate(levels, 1):
        try:
            clearances.append(validate_level(level, index, layouts))
        except (KeyError, TypeError, ValueError) as error:
            raise ValueError(f"Level {index}: {error}") from error
    require(10 <= levels[-1]["optimum"] <= 12 and levels[-1]["slack"] == 1, "invalid finale difficulty")
    require(all(current["slack"] <= previous["slack"] for previous, current in zip(levels, levels[1:])),
            "slack must not increase")
    return min(clearances)


def main():
    start = perf_counter()
    try:
        minimum = validate_catalog(json.loads(CATALOG.read_text(encoding="utf-8")))
    except (KeyError, OSError, TypeError, ValueError) as error:
        raise SystemExit(f"Invalid catalog: {error}") from error
    print(f"Verified {LEVEL_COUNT} schema-2 levels with BFS in {perf_counter() - start:.2f}s "
          f"(minimum gap-edge clearance {degrees(minimum):.3f}°).")


if __name__ == "__main__":
    main()
