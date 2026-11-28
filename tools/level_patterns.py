"""Geometry templates used to generate and validate level layouts."""

from math import cos, pi, sin, tau

PATTERNS = ("chain", "triangle", "zigzag", "diamond", "cluster", "two_rows", "flower")

COUNTS = {
    "chain": (2, 3, 4, 5, 6),
    "triangle": (3, 6),
    "diamond": (4, 8),
    "flower": (5, 6, 7, 8),
    "two_rows": (4, 5, 6, 7, 8),
    "zigzag": (3, 4, 5, 6, 7, 8),
    "cluster": (3, 4, 5, 6, 7, 8),
}


def centers(pattern, count):
    if pattern in ("chain", "zigzag"):
        stride = min(154, 392 / (count - 1))
        return [((i - (count - 1) / 2) * stride,
                 (42 if pattern == "zigzag" else 16) * (-1) ** i) for i in range(count)]
    if pattern in ("triangle", "diamond"):
        corners = 3 if pattern == "triangle" else 4
        width, height = (121, 105) if corners == 3 else (144, 105)
        scale = 1.36 if count > corners else 1
        points = [(width * scale * cos(-pi / 2 + tau * i / corners),
                   height * scale * sin(-pi / 2 + tau * i / corners)) for i in range(corners)]
        if count > corners:
            return [(x, y) for index, point in enumerate(points)
                    for x, y in (point, tuple((a + b) / 2 for a, b in zip(point, points[(index + 1) % corners])))]
        return points
    if pattern == "two_rows":
        return [((i - (size - 1) / 2) * 112 + (row - 0.5) * 25, (row - 0.5) * 142)
                for row, size in enumerate(((count + 1) // 2, count // 2)) for i in range(size)]
    if pattern == "flower":
        return [(0, 0)] + [(143 * cos(tau * i / (count - 1)), 125 * sin(tau * i / (count - 1)))
                          for i in range(count - 1)]
    cluster = [(-119, 28), (-15, -85), (96, -53), (102, 70),
               (-33, 96), (-145, -91), (162, -140), (157, 163)]
    return cluster[:count]


def matches(pattern, rings):
    """Fit a rotation, translation and uniform scale, allowing authored jitter."""
    if len(rings) not in COUNTS[pattern]:
        return False
    template = [complex(x, y) for x, y in centers(pattern, len(rings))]
    actual = [complex(*ring.center) for ring in rings]
    template_mean = sum(template) / len(template)
    actual_mean = sum(actual) / len(actual)
    template = [point - template_mean for point in template]
    actual = [point - actual_mean for point in actual]
    scale = sum(point.conjugate() * center for point, center in zip(template, actual)) / sum(
        abs(point) ** 2 for point in template
    )
    return max(abs(point * scale - center) for point, center in zip(template, actual)) <= 17
