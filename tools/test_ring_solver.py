import json
import unittest
from collections import deque
from dataclasses import replace
from pathlib import Path
from math import atan2, dist, radians

from check_levels import CATALOG
from ring_solver import Puzzle, Ring, covers, crossing_angles, crossing_points, minimum_clearance, rings_from_level


def ring(x, y, radius, start=0, width=0, step=0):
    gaps = ((radians(start), radians(width)),) if width else ()
    return Ring((x, y), radius, gaps, step)


class RingSolverTest(unittest.TestCase):
    def test_crossings_and_tangencies(self):
        first, second = ring(0, 0, 5), ring(6, 0, 3)
        points = crossing_points(first, second)
        self.assertEqual(len(points), 2)
        for point in points:
            self.assertAlmostEqual(dist(point, first.center), 5)
            self.assertAlmostEqual(dist(point, second.center), 3)
        for offset in (0, 1, 2, 8, 9):
            self.assertEqual(crossing_points(first, ring(offset, 0, 3)), ())
        self.assertEqual(crossing_points(first, first), ())

    def test_cover_wraps_and_moves_with_step(self):
        wrapped = ring(0, 0, 5, 350, 20)
        self.assertTrue(all(covers(wrapped, radians(angle), 0) for angle in (350, 0, 10)))
        self.assertFalse(covers(wrapped, radians(11), 0))
        self.assertTrue(covers(wrapped, radians(30), 1))
        self.assertFalse(covers(wrapped, 0, 1))

    def test_clearance_includes_future_steps(self):
        angle = atan2(4, 3)
        first = Ring((0, 0), 5, ((angle - radians(30), radians(10)),))
        rings = (first, ring(6, 0, 5))
        self.assertFalse(covers(first, angle, 0))
        self.assertAlmostEqual(minimum_clearance(rings, crossing_angles(rings)), 0)

    def test_free_rule_requires_one_crossing_per_neighbor(self):
        gaps = ((radians(45), radians(10)), (radians(120), radians(12)))
        left, right = ring(-6, 0, 5), ring(6, 0, 5)
        blocked = Puzzle((Ring((0, 0), 5, gaps[:1]), left, right), ())
        self.assertEqual(blocked.remaining(blocked.settled_initial), 0b111)
        free = Puzzle((Ring((0, 0), 5, gaps), left, right), ())
        self.assertEqual(free.settled_initial, 0)

    def test_turn_opens_both_crossings_for_either_neighbor_index(self):
        for holder_id in (0, 1):
            with self.subTest(holder=holder_id):
                held_id = 1 - holder_id
                holder = replace(ring(0, 0, 5, 305, 110, 11), chain=(held_id,))
                held = ring(6, 0, 5)
                rings = (holder, held) if holder_id == 0 else (held, holder)
                puzzle = Puzzle(rings, ())
                self.assertEqual(puzzle.initial, puzzle.settled_initial)
                self.assertEqual(puzzle.swallow_steps[holder_id][held_id], 1)
                self.assertNotEqual(puzzle.turn(puzzle.initial, holder_id, -1), 0)
                self.assertEqual(puzzle.turn(puzzle.initial, holder_id, 1), 0)
                self.assertEqual(puzzle.solve(1), [(holder_id, 1)])

    def test_astar_matches_plain_bfs_on_every_board_with_at_most_five_rings(self):
        for level in json.loads(CATALOG.read_text(encoding="utf-8"))["levels"]:
            if len(level["rings"]) > 5:
                continue
            with self.subTest(level=level["id"]):
                puzzle = Puzzle(rings_from_level(level), level["gear_links"])
                start = puzzle.settled_initial
                queue = deque([(start, 0)])
                visited = {start}
                shortest = None
                while queue:
                    state, distance = queue.popleft()
                    if state == 0:
                        shortest = distance
                        break
                    if distance == level["move_limit"]:
                        continue
                    for _, candidate in puzzle.successors(state):
                        if candidate not in visited:
                            visited.add(candidate)
                            queue.append((candidate, distance + 1))
                solution = puzzle.solve(level["move_limit"])
                self.assertIsNotNone(shortest)
                self.assertIsNotNone(solution)
                self.assertEqual(len(solution), shortest)

    def test_gear_rotates_direct_partners_and_wraps(self):
        puzzle = Puzzle(
            (ring(0, 0, 5, step=11), ring(6, 0, 5), ring(12, 0, 5), ring(6, 6, 5)),
            ((0, 1), (1, 2), (0, 3)),
        )
        state = puzzle.turn(puzzle.settled_initial, 0, 1)
        self.assertEqual([puzzle.step_at(state, i) for i in range(4)], [0, 11, 0, 11])
        state = puzzle.turn(state, 1, -1)
        self.assertEqual([puzzle.step_at(state, i) for i in range(4)], [1, 10, 1, 11])

    def test_astar_cascades_on_final_move_and_rejects_losing_paths(self):
        puzzle = Puzzle(
            (ring(154, 253, 108, -28, 70, 10), ring(300, 143, 103, -36, 66, 4),
             ring(446, 253, 108, -29, 42, 0), ring(300, 363, 103, -25, 57, 7)),
            ((0, 1),),
        )
        state = puzzle.turn(puzzle.settled_initial, 0, 1)
        self.assertEqual(puzzle.remaining(state), 0b1100)
        self.assertIsNone(puzzle.solve(2))
        solution = puzzle.solve(3)
        self.assertEqual(len(solution), 3)
        self.assertTrue(puzzle.replay(solution, 3))
        self.assertFalse(puzzle.replay(solution, 2))
        self.assertFalse(puzzle.replay([(0, 1), (0, 1)], 3))
        self.assertFalse(puzzle.replay([(2, 1), (2, 1), (0, 1)], 3))
        self.assertEqual(puzzle.random_win_ratio(3, 4, 32), puzzle.random_win_ratio(3, 4, 32))

    def test_popped_rotation_is_canonical_and_links_ignore_popped_gears(self):
        puzzle = Puzzle((ring(0, 0, 5), ring(6, 0, 5), ring(32, 0, 5, step=4)), ((0, 2),))
        self.assertEqual(puzzle.remaining(puzzle.settled_initial), 0b011)
        self.assertEqual(puzzle.step_at(puzzle.settled_initial, 2), 0)
        turned = puzzle.turn(puzzle.settled_initial, 0, 1)
        self.assertEqual(puzzle.step_at(turned, 2), 0)
        self.assertEqual(puzzle.step_at(turned, 0), 1)


    def test_cross_engine_mechanic_cases(self):
        path = Path(__file__).resolve().parents[1] / "data/levels/mechanic_cases.json"
        for fixture in json.loads(path.read_text(encoding="utf-8")):
            with self.subTest(case=fixture["name"]):
                puzzle = Puzzle(rings_from_level(fixture), fixture["gear_links"])
                state = puzzle.settled_initial
                for (ring_id, direction), expected in zip(fixture["moves"], fixture["expected"], strict=True):
                    successor = puzzle.turn(state, ring_id, direction)
                    if expected is None:
                        self.assertIsNone(successor)
                        continue
                    state = successor
                    self.assertEqual(list(puzzle.active[puzzle.remaining(state)]), expected["remaining"])
                    self.assertEqual(list(puzzle.active[puzzle.frozen(state)]), expected["frozen"])
                    self.assertEqual([puzzle.step_at(state, i) for i in range(puzzle.count)], expected["steps"])

    def test_lock_blocks_gear_rotation_until_key_is_removed(self):
        frozen = Ring((6, 0), 5, (), ice=True)
        locked = Ring((12, 0), 5, (), lock=0)
        puzzle = Puzzle((ring(0, 0, 5), frozen, locked), ((0, 1), (0, 2)))
        state = puzzle.turn(puzzle.settled_initial, 0, 1)
        self.assertEqual(puzzle.step_at(state, 2), 0)
        self.assertIsNone(puzzle.turn(state, 2, 1))
        self.assertEqual(puzzle.frozen(state), 0b010)


if __name__ == "__main__":
    unittest.main()
