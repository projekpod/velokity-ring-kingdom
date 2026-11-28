"""Exact breadth-first search for the rules in scripts/rings/ring_puzzle.gd."""

from collections import deque
from dataclasses import dataclass
from math import atan2, hypot, pi, radians, sqrt, tau
from random import Random

STEP_COUNT = 12
STEP_ANGLE = tau / STEP_COUNT
GAP_EPSILON = 0.000001
RANDOM_TRIALS = 1024


@dataclass(frozen=True)
class Ring:
    center: tuple
    radius: float
    gaps: tuple  # (start, sweep), in radians
    step: int = 0


def angle_difference(first, second):
    return (second - first + pi) % tau - pi


def crossing_points(first, second):
    x, y = first.center
    dx, dy = second.center[0] - x, second.center[1] - y
    distance = hypot(dx, dy)
    if distance <= abs(first.radius - second.radius) or distance >= first.radius + second.radius:
        return ()
    ux, uy = dx / distance, dy / distance
    along = (first.radius ** 2 - second.radius ** 2 + distance ** 2) / (2 * distance)
    height = sqrt(max(0, first.radius ** 2 - along ** 2))
    mx, my = x + ux * along, y + uy * along
    return (mx + uy * height, my - ux * height), (mx - uy * height, my + ux * height)


def crossing_angles(rings):
    crossings = [{} for _ in rings]
    for first, ring in enumerate(rings):
        for second in range(first + 1, len(rings)):
            points = crossing_points(ring, rings[second])
            if points:
                for index, neighbor in ((first, second), (second, first)):
                    x, y = rings[index].center
                    crossings[index][neighbor] = tuple(atan2(py - y, px - x) for px, py in points)
    return crossings


def covers(ring, angle, step):
    return any(
        abs(angle_difference(start + sweep / 2 + step * STEP_ANGLE, angle))
        <= sweep / 2 + GAP_EPSILON
        for start, sweep in ring.gaps
    )


def minimum_clearance(rings, crossings):
    return min(
        (abs(angle_difference(edge + step * STEP_ANGLE, angle))
         for ring, neighbors in zip(rings, crossings)
         for angles in neighbors.values()
         for angle in angles
         for start, sweep in ring.gaps
         for edge in (start, start + sweep)
         for step in range(STEP_COUNT)),
        default=pi,
    )


def rings_from_level(level):
    return [
        Ring(tuple(ring["center"]), ring["radius"],
             (tuple(map(radians, ring["gap"])),), ring["step"])
        for ring in level["rings"]
    ]


class Puzzle:
    def __init__(self, rings, gear_links, crossings=None):
        self.count = len(rings)
        self.rotation_bits = 4 * self.count
        self.rotation_mask = (1 << self.rotation_bits) - 1
        self.all_rings = (1 << self.count) - 1
        self.shifts = tuple(4 * index for index in range(self.count))
        self.bits = tuple(1 << index for index in range(self.count))
        rotations = sum((ring.step % STEP_COUNT) << shift for ring, shift in zip(rings, self.shifts))
        self.initial = (self.all_rings << self.rotation_bits) | rotations

        crossings = crossing_angles(rings) if crossings is None else crossings
        # A table lookup gives the neighbors still blocking each ring at each step.
        self.blockers = tuple(
            tuple(sum(1 << neighbor for neighbor, angles in neighbors.items()
                      if not any(covers(ring, angle, step) for angle in angles))
                  for step in range(STEP_COUNT))
            for ring, neighbors in zip(rings, crossings)
        )
        gears = [[] for _ in rings]
        for first, second in gear_links:
            gears[first].append(second)
            gears[second].append(first)
        self.gears = tuple(tuple(partners) for partners in gears)
        self.active = tuple(
            tuple(index for index, bit in enumerate(self.bits) if active & bit)
            for active in range(1 << self.count)
        )
        self.settled_initial = self.settle(self.initial, self.all_rings)

    def remaining(self, state):
        return state >> self.rotation_bits

    def step_at(self, state, ring):
        return (state >> self.shifts[ring]) & 15

    def settle(self, state, candidates):
        active = state >> self.rotation_bits
        while candidates:
            wave = 0
            for ring in self.active[candidates]:
                shift = self.shifts[ring]
                if not (self.blockers[ring][(state >> shift) & 15] & active):
                    wave |= self.bits[ring]
            if not wave:
                break
            # Compute the whole wave at once, then check every survivor.
            active ^= wave
            state ^= wave << self.rotation_bits
            for ring in self.active[wave]:
                state &= ~(15 << self.shifts[ring])
            candidates = active
        return state

    def turn(self, state, ring, direction):
        """Apply a legal one-step turn to a settled state and resolve its waves."""
        active = state >> self.rotation_bits
        shift = self.shifts[ring]
        previous = (state >> shift) & 15
        current = (previous + direction) % STEP_COUNT
        state += (current - previous) << shift
        candidates = self.bits[ring]
        for gear in self.gears[ring]:
            bit = self.bits[gear]
            if active & bit:
                shift = self.shifts[gear]
                previous = (state >> shift) & 15
                state += ((previous - direction) % STEP_COUNT - previous) << shift
                candidates |= bit
        # A turn can only start a wave at one of the rings whose gap moved.
        return self.settle(state, candidates)

    def solve(self, move_limit, *, start=None):
        """Return a shortest solution within move_limit, or None."""
        if start is None:
            start = self.settled_initial
        if not start:
            return []
        seen = {start: None}
        frontier = deque([(start, 0)])
        while frontier:
            state, depth = frontier.popleft()
            if depth == move_limit:
                break
            for ring in self.active[self.remaining(state)]:
                for direction in (1, -1):
                    candidate = self.turn(state, ring, direction)
                    if not candidate:
                        path = [(ring, direction)]
                        while seen[state] is not None:
                            state, move = seen[state]
                            path.append(move)
                        return path[::-1]
                    if candidate not in seen:
                        seen[candidate] = (state, (ring, direction))
                        frontier.append((candidate, depth + 1))
        return None

    def replay(self, solution, move_limit):
        state = self.settled_initial
        if len(solution) > move_limit:
            return False
        for ring, direction in solution:
            if ring not in self.active[self.remaining(state)] or direction not in (-1, 1):
                return False
            state = self.turn(state, ring, direction)
        # Cascades are already settled. An empty board wins even at the limit.
        return state == 0

    def random_win_ratio(self, move_limit, seed, trials=RANDOM_TRIALS):
        rng = Random(seed)
        wins = 0
        for _ in range(trials):
            state = self.settled_initial
            for _ in range(move_limit):
                if not state:
                    break
                ring = rng.choice(self.active[self.remaining(state)])
                state = self.turn(state, ring, rng.choice((1, -1)))
            wins += state == 0
        return wins / trials
