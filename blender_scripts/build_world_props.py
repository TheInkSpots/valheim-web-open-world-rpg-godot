"""Build sculpted low-poly Valheim trees, ore boulder & all 4 sailing ships.

Exports:
- assets/models/world/trees/beech_tree.glb
- assets/models/world/trees/pine_tree.glb
- assets/models/world/ores/ore_boulder.glb
- assets/models/world/ships/ship_raft.glb
- assets/models/world/ships/ship_karve.glb
- assets/models/world/ships/ship_longship.glb
- assets/models/world/ships/ship_drakkar.glb
"""
import math
import os
import sys
import bmesh

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from common_rig_utils import (
    reset_scene,
    make_material,
    new_mesh_obj,
    add_bm_box,
    add_bm_cyl,
    finalize_bmesh,
    export_glb,
)


def build_trees_and_ores():
    # 1. Beech Tree (Meadows)
    reset_scene()
    m_bark = make_material("tr_bark", (104, 76, 48), roughness=0.92, pattern="wood", seed=201)
    m_leaf = make_material("tr_beech", (68, 134, 52), roughness=0.88, pattern="noise", seed=202)
    obj = new_mesh_obj("BeechTree")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 2.2), 0.44, 0.24, 4.4, segs=7, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 5.2), 2.1, 0.75, 2.2, segs=7, mat_index=1)
    add_bm_cyl(bm, (0.0, 0.0, 6.7), 1.5, 0.12, 1.8, segs=7, mat_index=1)
    add_bm_cyl(bm, (0.8, 0.3, 4.7), 1.15, 0.25, 1.6, segs=6, mat_index=1)
    add_bm_cyl(bm, (-0.75, -0.35, 4.9), 1.2, 0.22, 1.7, segs=6, mat_index=1)
    finalize_bmesh(obj, bm, [m_bark, m_leaf])
    export_glb("world/trees/beech_tree.glb", [obj])

    # 2. Pine Tree (Black Forest / Mountains)
    reset_scene()
    m_bark = make_material("pn_bark", (78, 52, 34), roughness=0.94, pattern="wood", seed=203)
    m_need = make_material("pn_need", (38, 86, 44), roughness=0.92, pattern="noise", seed=204)
    obj = new_mesh_obj("PineTree")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 3.0), 0.40, 0.18, 6.0, segs=7, mat_index=0)
    for zz, rb, hh in ((3.2, 2.4, 2.4), (5.0, 1.9, 2.4), (6.7, 1.4, 2.3), (8.2, 0.85, 2.0)):
        add_bm_cyl(bm, (0.0, 0.0, zz), rb, 0.08, hh, segs=7, mat_index=1)
    finalize_bmesh(obj, bm, [m_bark, m_need])
    export_glb("world/trees/pine_tree.glb", [obj])

    # 3. Faceted Ore Boulder
    reset_scene()
    m_rock = make_material("or_rock", (142, 144, 150), roughness=0.92, pattern="stone", seed=205)
    obj = new_mesh_obj("OreBoulder")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.55), (2.1, 1.9, 1.2), rot_euler=(0.08, 0.12, 0.4), bevel=0.35, mat_index=0, taper_top=0.72)
    add_bm_box(bm, (0.65, -0.45, 0.40), (1.1, 1.1, 0.85), rot_euler=(-0.1, 0.2, 0.9), bevel=0.22, mat_index=0)
    finalize_bmesh(obj, bm, [m_rock])
    export_glb("world/ores/ore_boulder.glb", [obj])


def _build_ship(rel_name, length, width, hull_h, hull_rgb, prow_curl=False, shields=False, ironclad=False):
    reset_scene()
    m_hull = make_material(rel_name + "_hull", hull_rgb, roughness=0.84, pattern="planks", seed=210)
    m_trim = make_material(rel_name + "_trim", (74, 52, 34) if not ironclad else (62, 66, 74), roughness=0.65, metallic=0.65 if ironclad else 0.1, seed=211)
    m_shield = make_material(rel_name + "_sh", (166, 48, 36), roughness=0.75, seed=212)
    obj = new_mesh_obj(rel_name)
    bm = bmesh.new()

    hl = length * 0.5
    # Deck & curved hull sides
    add_bm_box(bm, (0.0, 0.0, hull_h * 0.45), (width, length * 0.78, hull_h * 0.85), bevel=0.14, mat_index=0)
    for sx in (-1.0, 1.0):
        add_bm_box(bm, (sx * (width * 0.46), 0.0, hull_h * 0.75), (0.20, length * 0.76, hull_h * 0.52), bevel=0.04, mat_index=1)
    # Tapered bow (+Y -> Godot -Z) & stern (-Y -> Godot +Z)
    add_bm_box(bm, (0.0, hl * 0.82, hull_h * 0.65), (width * 0.56, length * 0.24, hull_h * 0.9), bevel=0.10, mat_index=0, taper_top=0.65)
    add_bm_box(bm, (0.0, -hl * 0.82, hull_h * 0.65), (width * 0.56, length * 0.24, hull_h * 0.9), bevel=0.10, mat_index=0, taper_top=0.65)
    if prow_curl:
        add_bm_cyl(bm, (0.0, hl * 0.96, hull_h * 1.45), 0.22, 0.10, hull_h * 1.8, segs=6, rot_euler=(-0.38, 0.0, 0.0), mat_index=1)
        add_bm_cyl(bm, (0.0, -hl * 0.94, hull_h * 1.25), 0.18, 0.08, hull_h * 1.4, segs=6, rot_euler=(0.35, 0.0, 0.0), mat_index=1)
    # Side shields rack on Longship/Drakkar
    if shields:
        count = 5 if length > 12.0 else 4
        for i in range(count):
            yy = -length * 0.26 + i * (length * 0.52 / max(1, count - 1))
            for sx in (-1.0, 1.0):
                add_bm_cyl(bm, (sx * (width * 0.54), yy, hull_h * 0.82), 0.36, 0.36, 0.08, segs=10, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=2)
    # Rudder paddle at stern
    add_bm_box(bm, (width * 0.32, -hl * 0.88, 0.35), (0.12, 0.42, 1.15), rot_euler=(0.25, 0.0, 0.0), mat_index=1)

    finalize_bmesh(obj, bm, [m_hull, m_trim, m_shield])
    export_glb(f"world/ships/{rel_name}.glb", [obj])


def build_all():
    build_trees_and_ores()
    _build_ship("ship_raft", 3.8, 2.4, 0.45, (148, 108, 62), False, False, False)
    _build_ship("ship_karve", 6.2, 2.8, 0.85, (158, 104, 54), True, False, False)
    _build_ship("ship_longship", 10.5, 3.6, 1.15, (124, 72, 42), True, True, False)
    _build_ship("ship_drakkar", 13.5, 4.4, 1.45, (72, 50, 48), True, True, True)


if __name__ == "__main__":
    build_all()
