"""Check the six authored planet groups without a Godot runtime."""

from pathlib import Path
import math
import re
from decimal import Decimal

ROOT = Path(__file__).resolve().parents[1]
PLANETS = ROOT / "03 data/planets"
MEMORY = ROOT / "03 data/memory"
SCENES = ROOT / "05 components/planets"
GROUPS = ("blue", "purple", "red", "orange", "yellow", "green")
SIZES = (5, 5, 6, 6, 7, 7)
STARTS = (0, 5, 10, 16, 22, 29)


def match(pattern, text):
    found = re.search(pattern, text)
    assert found, pattern
    return found


def main():
    catalog = (PLANETS / "catalog.tres").read_text(encoding="utf-8")
    ids = re.findall(r'path="res://03 data/planets/([a-z]+)\.tres"', catalog)
    assert len(ids) == 36 and len(set(ids)) == 36, ids
    points = []
    targets = []
    colors = ("blue", "red", "yellow", "green", "orange", "purple")
    for index, planet_id in enumerate(ids):
        source = (PLANETS / f"{planet_id}.tres").read_text(encoding="utf-8")
        assert "fragment_respawn_interval_range =" not in source, planet_id
        assert "fragment_respawn_acceleration_enabled = false" not in source, planet_id
        assert 'Color("' not in source, planet_id
        assert 'previous_galactic_positions = Array[Vector2]([' in source, planet_id
        group = match(r'group_id = &"([a-z]+)"', source).group(1)
        group_index = next(i for i, start in enumerate(STARTS) if start <= index < start + SIZES[i])
        assert group == GROUPS[group_index], (planet_id, group)
        pos = match(r'galactic_position = Vector2\(([-\d.]+), ([-\d.]+)\)', source)
        points.append((float(pos.group(1)), float(pos.group(2))))
        target = Decimal(match(r'exploration_target = "([\de.]+)"', source).group(1))
        targets.append(target)
        assert index == 0 or target > targets[index - 1]
        assert f'res://05 components/planets/{group}/{planet_id}.tscn' in source
        scene = SCENES / group / f"{planet_id}.tscn"
        assert scene.exists()
        assert 'Color("' not in scene.read_text(encoding="utf-8"), scene
        for suffix in ("origin", "trace", "echo") if index >= 10 else ("origin",):
            memory = (MEMORY / f"{planet_id}_{suffix}.tres").read_text(encoding="utf-8")
            assert f'fragment_id = &"{planet_id}_{suffix}"' in memory
            if suffix != "origin":
                level = int(match(r'base_level = (\d+)', memory).group(1))
                requirement = int(match(r'base_restoration_requirement = (\d+)', memory).group(1))
                assert requirement == level * 150
        if index >= 10:
            memory = (MEMORY / f"{planet_id}_origin.tres").read_text(encoding="utf-8")
            assert f'"{group}": ' in memory
            assert all(f'"{color}": ' in memory for color in colors)

    distances = [math.dist(points[i - 1], points[i]) for i in range(1, len(points))]
    intra = [d for i, d in enumerate(distances, 1) if i not in STARTS]
    inter = [d for i, d in enumerate(distances, 1) if i in STARTS]
    assert 48 <= min(intra) <= max(intra) <= 95, intra
    windows = ((145, 175), (175, 210), (225, 260), (470, 530), (650, 710))
    assert all(low <= distance <= high for distance, (low, high) in zip(inter, windows)), inter
    assert all(math.ceil(distance * 5) <= 2000 for distance in distances[:21]), distances[:21]
    assert math.ceil(math.dist(points[0], points[5]) * 5) * 2 <= 2000
    assert math.ceil(inter[3] * 5) <= 2000 * 1.15**2
    assert math.ceil(inter[4] * 5) <= 2000 * 1.15**4
    centers = []
    for start, count in zip(STARTS, SIZES):
        cluster = points[start:start + count]
        center = tuple(sum(point[axis] for point in cluster) / count for axis in (0, 1))
        centers.append(center)
        radii = [math.dist(point, center) for point in cluster]
        assert min(radii) <= 25 and 70 <= max(radii) <= 105, cluster
        assert min(math.dist(cluster[i], cluster[j]) for i in range(count) for j in range(i + 1, count)) >= 45, cluster
    assert all(math.dist(centers[i], centers[j]) > 190 for i in range(6) for j in range(i + 1, 6))
    for group_index, start in enumerate(STARTS):
        for next_group in range(group_index + 1, 6):
            other_start = STARTS[next_group]
            assert min(math.dist(a, b) for a in points[start:start + SIZES[group_index]] for b in points[other_start:other_start + SIZES[next_group]]) > 108
    bounds = (-520, -348, 536, 564)
    for planet_id, (x, y) in zip(ids, points):
        source = (PLANETS / f"{planet_id}.tres").read_text(encoding="utf-8")
        radius = float(match(r'radius = ([\d.]+)', source).group(1))
        assert bounds[0] <= x - radius and x + radius <= bounds[2]
        assert bounds[1] <= y - radius and y + radius <= bounds[3]
    for boundary, color in ((10, "red"), (16, "orange"), (22, "yellow"), (29, "green")):
        first = (MEMORY / f"{ids[boundary]}_origin.tres").read_text(encoding="utf-8")
        bridge = (MEMORY / f"{ids[boundary - 1]}_{'aurora' if boundary == 10 else 'trace'}.tres").read_text(encoding="utf-8")
        cost = int(match(rf'"{color}": (\d+)', first).group(1))
        reward = int(match(rf'"{color}": (\d+)', bridge).group(1))
        assert reward >= cost, (color, reward, cost)
    config = (ROOT / "03 data/config/memory_system.tres").read_text(encoding="utf-8")
    assert "PackedFloat32Array(0.5, 1, 2, 4)" in config
    assert "fragment_respawn_interval_range = Vector2(180.0, 300.0)" in config
    print(f"36 planets, 6 groups {SIZES}; internal {min(intra):.1f}-{max(intra):.1f}, boundaries {[round(x, 1) for x in inter]}; targets {targets[0]:,}-{targets[-1]:,}")


if __name__ == "__main__":
    main()
