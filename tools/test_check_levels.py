import copy
import json
import unittest
from random import Random

from check_levels import validate_level
from generate_levels import generate_level


class LevelValidationTest(unittest.TestCase):
    def setUp(self):
        level, _ = generate_level(Random(0), 1, 1, set())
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

    def test_move_limit_must_match_slack(self):
        self.level["move_limit"] += 1
        with self.assertRaisesRegex(ValueError, r"optimum \+ slack"):
            validate_level(self.level, 1, {})

    def test_clearance_initial_releases_and_board_margin(self):
        for key, value, error in (("gap", [47, 42], "clearance"),
                                  ("step", 1, "before the first move"),
                                  ("center", [151, 265], "board margin")):
            with self.subTest(key=key):
                level = copy.deepcopy(self.level)
                level["rings"][0][key] = value
                with self.assertRaisesRegex(ValueError, error):
                    validate_level(level, 1, {})

    def test_published_optimum_is_independently_verified(self):
        self.level["optimum"] += 1
        self.level["move_limit"] += 1
        with self.assertRaisesRegex(ValueError, "BFS optimum is 1"):
            validate_level(self.level, 1, {})

    def test_isolated_circles_are_rejected(self):
        self.level["rings"][0]["center"] = [175, 265]
        self.level["rings"][1]["center"] = [425, 265]
        with self.assertRaisesRegex(ValueError, "every ring must cross"):
            validate_level(self.level, 1, {})


if __name__ == "__main__":
    unittest.main()
