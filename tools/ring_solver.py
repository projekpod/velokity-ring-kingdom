"""Exact A* for the rules in scripts/rings/ring_puzzle.gd."""

from functools import lru_cache
from heapq import heappop, heappush
from dataclasses import dataclass
from math import atan2, hypot, pi, radians, sqrt, tau
from random import Random

STEP_COUNT = 12
STEP_ANGLE = tau / STEP_COUNT
GAP_EPSILON = 0.000001
RANDOM_TRIALS = 1024
IMPOSSIBLE = 10_000


class SearchBudgetExceeded(Exception):
    """A candidate exceeds the generator or checker expansion budget."""


@dataclass(frozen=True)
class Ring:
    center: tuple
    radius: float
    gaps: tuple  # (start, sweep), in radians
    step: int = 0
    chain: tuple = ()
    ice: bool = False
    lock: int = -1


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
             tuple(tuple(map(radians, gap)) for gap in ring["gaps"]), ring["step"],
             tuple(ring.get("chain", ())), ring.get("ice", False), ring.get("lock", -1))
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
        self.packed_masks = tuple(
            sum(15 << shift for bit, shift in zip(self.bits, self.shifts) if mask & bit)
            for mask in range(1 << self.count)
        )
        self.ice = sum(bit for bit, ring in zip(self.bits, rings) if ring.ice)
        self.locks = tuple(1 << ring.lock if ring.lock >= 0 else 0 for ring in rings)
        self.dependencies = tuple(
            sum(1 << other for other in ring.chain) | lock for ring, lock in zip(rings, self.locks)
        )
        crossings = crossing_angles(rings) if crossings is None else crossings
        own_blockers = []
        swallow_steps = []
        for ring, neighbors in zip(rings, crossings):
            blocked_at_step = [0] * STEP_COUNT
            open_at_both = [0] * self.count
            for neighbor, (first, second) in neighbors.items():
                for step in range(STEP_COUNT):
                    opens_first = covers(ring, first, step)
                    opens_second = covers(ring, second, step)
                    if opens_first and opens_second:
                        open_at_both[neighbor] |= 1 << step
                    elif not opens_first and not opens_second:
                        blocked_at_step[step] |= self.bits[neighbor]
            own_blockers.append(tuple(blocked_at_step))
            swallow_steps.append(tuple(open_at_both))
        # The own-gap masks are combined with neighbors' detents in settle().
        self.blockers = tuple(own_blockers)
        self.swallow_steps = tuple(swallow_steps)
        self.neighbors = tuple(sum(1 << neighbor for neighbor in row) for row in crossings)
        self.affected = tuple(bit | sum(self.bits[other] for other, steps in enumerate(row) if steps)
                              for bit, row in zip(self.bits, self.swallow_steps))
        optional = [sum(self.bits[other] for other in range(self.count) if self.swallow_steps[other][ring])
                    for ring in range(self.count)]
        self.relaxed_blockers = tuple(tuple(blockers & ~optional[ring] for blockers in row)
                                      for ring, row in enumerate(self.blockers))
        gears = [[] for _ in rings]
        for first, second in gear_links:
            gears[first].append(second)
            gears[second].append(first)
        self.gears = tuple(tuple(partners) for partners in gears)
        self.scale = 1 + max(map(len, self.gears), default=0)
        self.weight = tuple(1 if partners else self.scale for partners in self.gears)
        self.active = tuple(
            tuple(index for index, bit in enumerate(self.bits) if active & bit)
            for active in range(1 << self.count)
        )
        self.initial = self.state_for([ring.step for ring in rings])
        self.settled_initial = self.settle(self.initial)
        self._costs = [{} for _ in rings]

    def state_for(self, steps):
        rotations = sum((step % STEP_COUNT) << shift for step, shift in zip(steps, self.shifts))
        return (self.ice << (self.rotation_bits + self.count)) | (self.all_rings << self.rotation_bits) | rotations

    def remaining(self, state):
        return (state >> self.rotation_bits) & self.all_rings

    def frozen(self, state):
        return state >> (self.rotation_bits + self.count)

    def step_at(self, state, ring):
        return (state >> self.shifts[ring]) & 15

    def settle(self, state, candidates=None):
        active = self.remaining(state)
        frozen = self.frozen(state)
        candidates = active if candidates is None else candidates & active
        while candidates:
            wave = 0
            for ring in self.active[candidates & ~frozen]:
                if self.dependencies[ring] & active:
                    continue
                blocked_by = self.blockers[ring][self.step_at(state, ring)] & active
                for other in self.active[blocked_by]:
                    if not self.swallow_steps[other][ring] & (1 << self.step_at(state, other)):
                        break
                else:
                    wave |= self.bits[ring]
            if not wave:
                break
            active ^= wave
            state &= ~((wave << self.rotation_bits) | self.packed_masks[wave])
            candidates = active
        return state

    def successors(self, state):
        frozen = self.frozen(state)
        for ring in self.active[self.remaining(state)]:
            directions = (1,) if frozen & self.bits[ring] else (1, -1)
            for direction in directions:
                candidate = self.turn(state, ring, direction)
                if candidate is not None:
                    yield (ring, direction), candidate

    def legal(self, state, ring):
        active = self.remaining(state)
        return bool(active & self.bits[ring]) and not self.locks[ring] & active

    def turn(self, state, ring, direction):
        """Return the settled successor, or None for an unavailable action."""
        if not 0 <= ring < self.count or direction not in (-1, 1) or not self.legal(state, ring):
            return None
        active = self.remaining(state)
        frozen = self.frozen(state)
        bit = self.bits[ring]
        if frozen & bit:
            return self.settle(state ^ (bit << (self.rotation_bits + self.count)), bit)
        shift = self.shifts[ring]
        previous = self.step_at(state, ring)
        state += ((previous + direction) % STEP_COUNT - previous) << shift
        candidates = self.affected[ring]
        for partner in self.gears[ring]:
            bit = self.bits[partner]
            if (active & ~frozen & bit) and not self.locks[partner] & active:
                shift = self.shifts[partner]
                previous = self.step_at(state, partner)
                state += ((previous - direction) % STEP_COUNT - previous) << shift
                candidates |= self.affected[partner]
        return self.settle(state, candidates)

    def removal_distances(self, ring, active):
        neighbors = active & self.neighbors[ring]
        table = self._costs[ring]
        if neighbors not in table:
            allowed = [step for step, blockers in enumerate(self.relaxed_blockers[ring]) if not blockers & neighbors]
            table[neighbors] = tuple(
                min((min(abs(step - end), STEP_COUNT - abs(step - end)) for end in allowed), default=IMPOSSIBLE)
                for step in range(STEP_COUNT)
            )
        return table[neighbors]

    def solve(self, move_limit, *, start=None, budget=None):
        """Return a shortest solution within the limit using an admissible removal-order relaxation."""
        start = self.settled_initial if start is None else start

        @lru_cache(maxsize=100_000)
        def relaxed(active, rotations):
            # Treat any neighbor that could swallow both crossings as already open.
            # This can only reduce the rotations needed for each removal. The
            # cheapest removal order also ignores gear synchronization, charging
            # each geared rotation a fraction so one actual move never costs more than one.
            if not active:
                return 0
            best = IMPOSSIBLE
            for ring in self.active[active]:
                if self.dependencies[ring] & active:
                    continue
                required = self.removal_distances(ring, active)[self.step_at(rotations, ring)] * self.weight[ring]
                if required < best:
                    rest = active ^ self.bits[ring]
                    best = min(best, required + relaxed(rest, rotations & self.packed_masks[rest]))
            return best

        def bound(state):
            rotations = relaxed(self.remaining(state), state & self.rotation_mask)
            return (rotations + self.scale - 1) // self.scale + self.frozen(state).bit_count()

        seen = {start: (0, None, None)}
        frontier = [(bound(start), 0, start)]
        expanded = 0
        while frontier:
            estimate, negative_cost, state = heappop(frontier)
            cost = -negative_cost
            if estimate > move_limit:
                break
            if seen[state][0] != cost:
                continue
            if not state:
                path = []
                while seen[state][1] is not None:
                    _, state, action = seen[state]
                    path.append(action)
                return path[::-1]
            if cost >= move_limit:
                continue
            expanded += 1
            if budget is not None and expanded > budget:
                raise SearchBudgetExceeded
            for action, candidate in self.successors(state):
                if candidate in seen and seen[candidate][0] <= cost + 1:
                    continue
                priority = cost + 1 + bound(candidate)
                if priority <= move_limit:
                    seen[candidate] = (cost + 1, state, action)
                    heappush(frontier, (priority, -(cost + 1), candidate))
        return None

    def replay(self, solution, move_limit):
        state = self.settled_initial
        if len(solution) > move_limit:
            return False
        for ring, direction in solution:
            state = self.turn(state, ring, direction)
            if state is None:
                return False
        return state == 0

    def random_win_ratio(self, move_limit, seed, trials=RANDOM_TRIALS):
        rng = Random(seed)
        wins = 0
        for _ in range(trials):
            state = self.settled_initial
            for _ in range(move_limit):
                choices = [ring for ring in self.active[self.remaining(state)] if self.legal(state, ring)]
                if not choices:
                    break
                state = self.turn(state, rng.choice(choices), rng.choice((1, -1)))
            wins += state == 0
        return wins / trials
