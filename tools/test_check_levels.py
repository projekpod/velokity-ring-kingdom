import copy
import json
import unittest
from math import degrees
from random import Random

from check_levels import validate_level
from generate_levels import generate_level
from ring_solver import crossing_angles, rings_from_level


class LevelValidationTest(unittest.TestCase):
    def setUp(self):
        level = generate_level(Random(0), 1, 1, set())
        self.level = json.loads(json.dumps(level))

    def test_valid_level_and_duplicate_layout(self):
        layouts = {}
        validate_level(self.level, 1, layouts)
        duplicate = copy.deepcopy(self.level)
        duplicate["rings"].reverse()
        for ring in duplicate["rings"]:
            ring["center"][0] += 10
        with self.assertRaisesRegex(ValueError, "same layout"):
            validate_level(duplicate, 1, layouts)

    def test_pattern_metadata_must_match_geometry(self):
        self.level["pattern"] = "flower"
        with self.assertRaisesRegex(ValueError, "declared pattern"):
            validate_level(self.level, 1, {})

    def test_move_limit_must_match_slack(self):
        self.level["move_limit"] += 1
        with self.assertRaisesRegex(ValueError, r"optimum \+ slack"):
            validate_level(self.level, 1, {})

    def test_clearance_initial_releases_and_board_margin(self):
        edge = degrees(crossing_angles(rings_from_level(self.level))[0][1][0]) % 360
        released = (self.level["rings"][0]["step"] + 1) % 12
        for key, value, error in (("gaps", [[edge, 42]], "clearance"),
                                  ("step", released, "before the first move"),
                                  ("center", [120, 265], "board margin")):
            with self.subTest(key=key):
                level = copy.deepcopy(self.level)
                level["rings"][0][key] = value
                with self.assertRaisesRegex(ValueError, error):
                    validate_level(level, 1, {})

    def test_neighbor_footprint_can_hide_a_gap_at_another_detent(self):
        self.level["rings"][0].update(center=[186, 265], gaps=[[1, 40]], step=4)
        self.level["rings"][1].update(center=[412, 265], gaps=[[0, 60]])
        with self.assertRaisesRegex(ValueError, r"ring 1 gap opening.*needs ≥6 px"):
            validate_level(self.level, 1, {})

    def test_rounded_caps_trim_the_solid_arc_between_two_gaps(self):
        # Opposite 90° gaps leave two nominal 90° arcs before cap trims.
        self.level["rings"][0]["gaps"] = [[4, 90], [184, 90]]
        with self.assertRaisesRegex(ValueError, r"ring 1 solid arc.*needs ≥90°"):
            validate_level(self.level, 1, {})

    def test_both_crossings_open_requires_clearance_at_both_caps(self):
        # One-sided opening passes T10d, but a cap still reaches the foot of
        # the adjacent tube when both crossings lie in this gap at one detent.
        self.level["rings"][0]["gaps"] = [[2, 110]]
        with self.assertRaisesRegex(ValueError, r"ring 1 both-crossing clearance.*needs ≥6 px"):
            validate_level(self.level, 1, {})

    def test_published_optimum_is_independently_verified(self):
        self.level["optimum"] += 1
        self.level["move_limit"] += 1
        with self.assertRaisesRegex(ValueError, "catalog optimum does not match A"):
            validate_level(self.level, 1, {})

    def test_isolated_circles_are_rejected(self):
        self.level["rings"][0]["center"] = [175, 265]
        self.level["rings"][1]["center"] = [425, 265]
        with self.assertRaisesRegex(ValueError, "every ring must cross"):
            validate_level(self.level, 1, {})


if __name__ == "__main__":
    unittest.main()
