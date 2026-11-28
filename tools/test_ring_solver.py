import unittest
from math import atan2, dist, radians

from ring_solver import Puzzle, Ring, covers, crossing_angles, crossing_points, minimum_clearance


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

    def test_gear_rotates_direct_partners_and_wraps(self):
        puzzle = Puzzle(
            (ring(0, 0, 5, step=11), ring(6, 0, 5), ring(12, 0, 5), ring(6, 6, 5)),
            ((0, 1), (1, 2), (0, 3)),
        )
        state = puzzle.turn(puzzle.settled_initial, 0, 1)
        self.assertEqual([puzzle.step_at(state, i) for i in range(4)], [0, 11, 0, 11])
        state = puzzle.turn(state, 1, -1)
        self.assertEqual([puzzle.step_at(state, i) for i in range(4)], [1, 10, 1, 11])

    def test_bfs_cascades_on_final_move_and_rejects_losing_paths(self):
        puzzle = Puzzle(
            (ring(154, 253, 108, -38, 76, 10), ring(300, 143, 103, -38, 76, 4),
             ring(446, 253, 108, -38, 76, 0), ring(300, 363, 103, -38, 76, 7)),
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


if __name__ == "__main__":
    unittest.main()
