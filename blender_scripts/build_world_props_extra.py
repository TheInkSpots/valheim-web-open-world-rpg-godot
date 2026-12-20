"""Build remaining organic biome trees, plants/crops, rocks, ores & monuments."""
import math
import os
import sys
import bmesh
from mathutils import Vector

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
from build_world_props import (
    add_foliage_cluster,
    add_leaf_blade,
    add_roots,
    add_tapered_branch,
)


def _export(rel_path, name, build_fn, mats_spec):
    reset_scene()
    mats = [make_material(f"{name}_{i}", *spec) for i, spec in enumerate(mats_spec)]
    obj = new_mesh_obj(name)
    bm = bmesh.new()
    build_fn(bm)
    finalize_bmesh(obj, bm, mats)
    export_glb(rel_path, [obj])


def _build_ancient_tree(bm):
    add_roots(bm, 5, 1.05, 1.35, 0.34, mat_index=0, seed=2)
    add_tapered_branch(
        bm,
        [(0.0, 0.0, -0.16), (0.18, 0.08, 1.1), (-0.12, 0.22, 2.6), (0.34, 0.14, 4.1), (0.58, 0.24, 5.1)],
        [0.62, 0.44, 0.38, 0.28, 0.16],
        segs=7,
        mat_index=0,
    )
    limbs = [
        ([(0.08, 0.16, 3.0), (0.95, 0.55, 3.85), (1.58, 0.80, 4.10)], [0.22, 0.13, 0.06]),
        ([(-0.08, 0.18, 3.1), (-0.92, -0.45, 3.90), (-1.45, -0.78, 3.72)], [0.21, 0.12, 0.06]),
        ([(0.20, 0.12, 3.7), (-0.52, 0.88, 4.45), (-0.92, 1.35, 4.25)], [0.18, 0.11, 0.05]),
        ([(0.32, 0.10, 4.0), (0.84, -0.78, 4.55), (1.24, -1.25, 4.22)], [0.16, 0.10, 0.05]),
    ]
    for pts, rads in limbs:
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
    clumps = [
        ((0.62, 0.24, 5.35), 1.32, 1.24, 0.84, 1),
        ((1.45, 0.72, 4.30), 0.96, 0.88, 0.72, 2),
        ((-1.28, -0.68, 4.02), 1.02, 0.94, 0.76, 3),
        ((-0.78, 1.24, 4.48), 0.92, 0.96, 0.70, 4),
        ((1.08, -1.12, 4.40), 0.88, 0.88, 0.68, 5),
        # Hanging moss drapes
        ((1.55, 0.82, 3.60), 0.42, 0.42, 0.82, 6),
        ((-1.42, -0.76, 3.28), 0.44, 0.40, 0.88, 7),
        ((-0.90, 1.32, 3.72), 0.38, 0.38, 0.76, 8),
        ((0.0, 0.05, 4.45), 1.15, 1.08, 0.78, 9),
    ]
    for c, rx, ry, rz, sd in clumps:
        add_foliage_cluster(bm, c, rx, ry, rz, subdivisions=1, roughness=0.28, seed=sd, mat_index=1)


def _build_birch_tree(bm):
    add_roots(bm, 4, 0.65, 0.78, 0.20, mat_index=0, seed=4)
    add_tapered_branch(
        bm,
        [(0.0, 0.0, -0.14), (-0.06, 0.04, 1.3), (0.08, -0.04, 2.9), (-0.05, 0.06, 4.5), (0.04, 0.02, 5.9)],
        [0.34, 0.25, 0.20, 0.14, 0.07],
        segs=6,
        mat_index=0,
    )
    limbs = [
        ([(0.04, -0.02, 3.6), (0.68, 0.36, 4.45), (1.08, 0.54, 5.15)], [0.12, 0.07, 0.03]),
        ([(-0.02, 0.03, 3.9), (-0.64, -0.34, 4.75), (-1.02, -0.52, 5.38)], [0.11, 0.07, 0.03]),
        ([(0.0, 0.04, 4.3), (-0.28, 0.62, 5.05), (-0.42, 0.96, 5.65)], [0.10, 0.06, 0.03]),
        ([(0.02, -0.02, 4.1), (0.36, -0.58, 4.88), (0.62, -0.92, 5.45)], [0.10, 0.06, 0.03]),
    ]
    for pts, rads in limbs:
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
    clumps = [
        ((0.0, 0.0, 5.55), 1.05, 0.98, 0.82, 1, 1),
        ((0.92, 0.44, 5.05), 0.78, 0.74, 0.62, 2, 1),
        ((-0.90, -0.44, 5.28), 0.80, 0.76, 0.64, 3, 1),
        ((-0.38, 0.86, 5.52), 0.72, 0.76, 0.60, 4, 1),
        ((0.55, -0.82, 5.32), 0.74, 0.72, 0.60, 5, 1),
        ((0.05, 0.04, 6.55), 0.96, 0.92, 0.80, 6, 2),
        ((0.02, -0.04, 7.28), 0.62, 0.58, 0.54, 7, 2),
        ((1.12, 0.56, 5.48), 0.66, 0.62, 0.52, 8, 2),
        ((-1.08, -0.54, 5.72), 0.68, 0.62, 0.54, 9, 2),
        ((-0.44, 1.02, 5.95), 0.62, 0.66, 0.52, 10, 2),
        ((0.68, -0.96, 5.75), 0.62, 0.60, 0.52, 11, 2),
        ((0.56, 0.52, 6.18), 0.68, 0.64, 0.56, 12, 2),
    ]
    for c, rx, ry, rz, sd, mi in clumps:
        add_foliage_cluster(bm, c, rx, ry, rz, subdivisions=1, roughness=0.25, seed=sd, mat_index=mi)


def _build_yggdrasil_shoot(bm):
    add_roots(bm, 5, 0.95, 1.15, 0.25, mat_index=0, seed=5)
    # Gently spiraling world-tree trunk
    pts = []
    rads = []
    for i in range(7):
        t = i / 6.0
        ang = t * math.pi * 1.15
        rad_spiral = 0.22 * math.sin(t * math.pi)
        pts.append((math.cos(ang) * rad_spiral, math.sin(ang) * rad_spiral, -0.14 + t * 5.8))
        rads.append(0.42 * (1.0 - t * 0.65))
    add_tapered_branch(bm, pts, rads, segs=6, mat_index=0)
    for ang, z0 in ((0.4, 3.6), (2.5, 4.0), (4.6, 4.3)):
        dx, dy = math.cos(ang), math.sin(ang)
        add_tapered_branch(
            bm,
            [(dx * 0.12, dy * 0.12, z0), (dx * 0.85, dy * 0.85, z0 + 0.85), (dx * 1.38, dy * 1.38, z0 + 1.45)],
            [0.16, 0.10, 0.05],
            segs=5,
            mat_index=0,
        )
        add_foliage_cluster(bm, (dx * 1.32, dy * 1.32, z0 + 1.55), 0.92, 0.88, 0.68, subdivisions=1, roughness=0.24, seed=int(z0 * 10), mat_index=1)
    add_foliage_cluster(bm, (0.0, 0.0, 5.95), 1.35, 1.28, 0.88, subdivisions=1, roughness=0.24, seed=17, mat_index=1)
    add_foliage_cluster(bm, (0.15, -0.12, 6.72), 0.82, 0.78, 0.62, subdivisions=1, roughness=0.22, seed=19, mat_index=2)


def _build_ashwood_tree(bm):
    add_roots(bm, 4, 0.92, 1.18, 0.28, mat_index=0, seed=6)
    add_tapered_branch(
        bm,
        [(0.0, 0.0, -0.14), (-0.12, 0.08, 1.2), (0.16, -0.10, 2.5), (-0.14, 0.14, 3.9), (0.08, 0.04, 5.1)],
        [0.44, 0.34, 0.26, 0.19, 0.09],
        segs=6,
        mat_index=0,
    )
    limbs = [
        ([(0.06, -0.06, 3.2), (0.76, 0.36, 4.05), (1.35, 0.52, 4.78)], [0.16, 0.10, 0.04]),
        ([(-0.08, 0.10, 3.5), (-0.72, -0.34, 4.25), (-1.28, -0.58, 4.92)], [0.15, 0.09, 0.04]),
        ([(0.0, 0.06, 4.1), (-0.34, 0.68, 4.75), (-0.54, 1.12, 5.38)], [0.12, 0.07, 0.03]),
        ([(0.04, -0.04, 3.8), (0.48, -0.62, 4.48), (0.78, -0.98, 5.05)], [0.12, 0.07, 0.03]),
    ]
    for pts, rads in limbs:
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
    # Glowing ember seams nestled at forks
    for ex, ey, ez in ((0.32, 0.16, 3.55), (-0.30, -0.14, 3.82), (0.10, 0.12, 4.42)):
        add_foliage_cluster(bm, (ex, ey, ez), 0.18, 0.16, 0.22, subdivisions=0, roughness=0.25, seed=int(ez * 10), mat_index=1)
    # Sparse charred ember-tinged ash crown clusters
    for c, rx, ry, rz, sd in (
        ((1.28, 0.50, 4.88), 0.68, 0.62, 0.42, 21),
        ((-1.22, -0.56, 5.02), 0.66, 0.60, 0.40, 22),
        ((-0.48, 1.06, 5.42), 0.58, 0.54, 0.36, 23),
        ((0.12, 0.05, 5.35), 0.72, 0.68, 0.44, 24),
    ):
        add_foliage_cluster(bm, c, rx, ry, rz, subdivisions=1, roughness=0.30, seed=sd, mat_index=2)


def _build_berry_bush(bm):
    # Branching woody stems rooted below ground
    for ang in (0.2, 1.8, 3.3, 4.9):
        dx, dy = math.cos(ang), math.sin(ang)
        add_tapered_branch(
            bm,
            [(0.0, 0.0, -0.05), (dx * 0.24, dy * 0.24, 0.28), (dx * 0.42, dy * 0.42, 0.56)],
            [0.08, 0.05, 0.03],
            segs=5,
            mat_index=0,
        )
    # Overlapping organic leafy clusters
    clumps = [
        ((0.0, 0.0, 0.42), 0.58, 0.56, 0.40, 1),
        ((0.42, 0.22, 0.36), 0.38, 0.36, 0.30, 2),
        ((-0.40, 0.28, 0.38), 0.40, 0.36, 0.30, 3),
        ((-0.26, -0.38, 0.34), 0.36, 0.38, 0.28, 4),
        ((0.34, -0.32, 0.36), 0.36, 0.34, 0.28, 5),
        ((0.16, 0.40, 0.52), 0.34, 0.32, 0.28, 6),
        ((-0.18, -0.10, 0.64), 0.36, 0.34, 0.28, 7),
        ((0.14, 0.08, 0.72), 0.32, 0.30, 0.26, 8),
        ((-0.34, -0.04, 0.56), 0.30, 0.30, 0.24, 9),
    ]
    for c, rx, ry, rz, sd in clumps:
        add_foliage_cluster(bm, c, rx, ry, rz, subdivisions=1, roughness=0.26, seed=sd, mat_index=1)
    # 14 round ruby berries clustered cleanly on the outside of the foliage
    berries = [
        (0.72, 0.28, 0.48), (0.60, 0.48, 0.40), (0.76, 0.14, 0.34),
        (-0.70, 0.40, 0.46), (-0.58, 0.56, 0.36), (-0.38, 0.62, 0.56),
        (-0.44, -0.66, 0.42), (-0.24, -0.68, 0.32),
        (0.58, -0.52, 0.44), (0.44, -0.62, 0.34),
        (0.28, 0.22, 0.80), (-0.16, 0.02, 0.81),
        (-0.60, -0.10, 0.62), (0.34, 0.64, 0.58),
    ]
    for bx, by, bz in berries:
        add_foliage_cluster(bm, (bx, by, bz), 0.078, 0.078, 0.078, subdivisions=0, roughness=0.04, seed=1, mat_index=2)


def _build_ancient_sapling(bm):
    add_roots(bm, 4, 0.32, 0.52, 0.12, mat_index=0, seed=7)
    add_tapered_branch(
        bm,
        [(0.0, 0.0, -0.06), (0.04, 0.02, 0.32), (-0.06, 0.04, 0.68), (0.02, 0.0, 0.92)],
        [0.18, 0.13, 0.09, 0.05],
        segs=5,
        mat_index=0,
    )
    add_tapered_branch(bm, [(0.02, 0.02, 0.42), (0.28, 0.16, 0.72)], [0.08, 0.04], segs=5, mat_index=0)
    add_tapered_branch(bm, [(-0.02, 0.02, 0.48), (-0.26, -0.14, 0.78)], [0.08, 0.04], segs=5, mat_index=0)
    for c, rx, ry, rz, sd in (
        ((0.02, 0.0, 0.98), 0.34, 0.32, 0.28, 31),
        ((0.28, 0.16, 0.76), 0.24, 0.22, 0.20, 32),
        ((-0.26, -0.14, 0.82), 0.25, 0.22, 0.20, 33),
    ):
        add_foliage_cluster(bm, c, rx, ry, rz, subdivisions=1, roughness=0.22, seed=sd, mat_index=1)


def _build_flax_patch(bm):
    # 12 organically arching stalks, slender side leaves, and 5-petal blue flax flowers
    for i in range(12):
        ang = (i / 12.0) * math.tau + (i % 3) * 0.22
        r0 = 0.08 + (i % 4) * 0.11
        bx, by = math.cos(ang) * r0, math.sin(ang) * r0
        lean = 0.14 + (i % 3) * 0.09
        h = 0.82 + (i % 5) * 0.11
        dx, dy = math.cos(ang), math.sin(ang)
        pts = [
            (bx, by, -0.04),
            (bx + dx * lean * 0.35, by + dy * lean * 0.35, h * 0.45),
            (bx + dx * lean * 0.85, by + dy * lean * 0.85, h * 0.82),
            (bx + dx * lean * 1.25, by + dy * lean * 1.25, h),
        ]
        add_tapered_branch(bm, pts, [0.026, 0.020, 0.015, 0.010], segs=4, mat_index=0)
        # Side leaf blades
        add_leaf_blade(bm, pts[1], 0.26, 0.06, 0.75, ang + 0.9, mat_index=0)
        add_leaf_blade(bm, pts[2], 0.22, 0.05, 0.85, ang - 1.1, mat_index=0)
        # 5-petal flat diamond sky-blue flax flower + golden center (compact for WebGL)
        tip = Vector(pts[-1])
        for p_idx in range(5):
            pa = p_idx * (math.tau / 5.0) + ang
            d = Vector((math.cos(pa), math.sin(pa), 0.14)).normalized()
            side = Vector((-math.sin(pa), math.cos(pa), 0.0))
            v0 = bm.verts.new(tip + d * 0.015)
            v1 = bm.verts.new(tip + d * 0.062 + side * 0.042 + Vector((0.0, 0.0, 0.010)))
            v2 = bm.verts.new(tip + d * 0.126 + Vector((0.0, 0.0, -0.008)))
            v3 = bm.verts.new(tip + d * 0.062 - side * 0.042 + Vector((0.0, 0.0, 0.010)))
            f = bm.faces.new((v0, v1, v2, v3))
            f.material_index = 1
        add_bm_box(bm, tip + Vector((0.0, 0.0, 0.020)), (0.048, 0.048, 0.032), mat_index=2)


def _build_barley_patch(bm):
    # 15 gracefully arching golden barley stalks with drooping leaf blades & tapered grain ears
    for i in range(15):
        ang = (i / 15.0) * math.tau + (i % 4) * 0.16
        r0 = 0.06 + (i % 4) * 0.12
        bx, by = math.cos(ang) * r0, math.sin(ang) * r0
        lean = 0.18 + (i % 3) * 0.10
        h = 0.78 + (i % 5) * 0.10
        dx, dy = math.cos(ang), math.sin(ang)
        p0 = (bx, by, -0.04)
        p1 = (bx + dx * lean * 0.38, by + dy * lean * 0.38, h * 0.45)
        p2 = (bx + dx * lean * 0.92, by + dy * lean * 0.92, h * 0.80)
        p3 = (bx + dx * lean * 1.48, by + dy * lean * 1.48, h * 0.94)
        add_tapered_branch(bm, [p0, p1, p2], [0.028, 0.022, 0.016], segs=4, mat_index=0)
        # Bearded tapered grain ear nodding gently outward
        ear_mid = ((p2[0] + p3[0]) * 0.5, (p2[1] + p3[1]) * 0.5, (p2[2] + p3[2]) * 0.5 + 0.06)
        add_tapered_branch(bm, [p2, ear_mid, p3], [0.036, 0.058, 0.016], segs=5, mat_index=1)
        add_leaf_blade(bm, p1, 0.30, 0.055, 0.92, ang + 0.6, mat_index=0)


def build_all():
    sw_bark = ((68, 56, 44), 0.94, 0.0, None, 1.0, "wood", 128, 501)
    sw_moss = ((60, 88, 46), 0.92, 0.0, None, 1.0, "leaf", 128, 502)
    birch_b = ((226, 222, 214), 0.82, 0.0, None, 1.0, "birch", 128, 503)
    birch_l1 = ((192, 146, 42), 0.88, 0.0, None, 1.0, "leaf", 128, 504)
    birch_l2 = ((232, 192, 62), 0.84, 0.0, None, 1.0, "leaf", 128, 524)
    ygg_b = ((132, 108, 152), 0.80, 0.0, None, 1.0, "wood", 128, 505)
    ygg_g = ((226, 184, 72), 0.34, 0.0, (226, 184, 72), 1.1, "leaf", 128, 506)
    ygg_hi = ((252, 222, 118), 0.24, 0.0, (252, 222, 118), 1.6, "leaf", 128, 526)
    ash_b = ((42, 36, 34), 0.94, 0.0, None, 1.0, "wood", 128, 507)
    ember = ((248, 92, 34), 0.22, 0.0, (248, 92, 34), 2.0, "noise", 128, 508)
    ash_crown = ((62, 46, 42), 0.92, 0.0, (124, 48, 22), 0.35, "leaf", 128, 528)
    bush_g = ((52, 114, 46), 0.90, 0.0, None, 1.0, "leaf", 128, 509)
    berry_r = ((218, 42, 54), 0.42, 0.0, None, 1.0, "noise", 128, 510)
    flax_c = ((122, 174, 238), 0.62, 0.0, None, 1.0, "noise", 128, 511)
    flax_ctr = ((244, 206, 78), 0.55, 0.0, None, 1.0, "noise", 128, 521)
    barley_s = ((178, 162, 68), 0.84, 0.0, None, 1.0, "wood", 128, 512)
    barley_e = ((232, 192, 74), 0.78, 0.0, None, 1.0, "leaf", 128, 522)
    sap_g = ((74, 224, 98), 0.25, 0.0, (74, 224, 98), 1.8, "leaf", 128, 513)
    bone = ((218, 208, 184), 0.72, 0.0, None, 1.0, "bone", 128, 514)
    violet = ((168, 86, 242), 0.25, 0.0, (168, 86, 242), 1.8, "noise", 128, 515)
    ice = ((136, 214, 250), 0.22, 0.0, (108, 204, 248), 1.2, "stone", 128, 516)
    stone = ((108, 112, 118), 0.90, 0.0, None, 1.0, "stone", 128, 517)
    rune_r = ((242, 68, 42), 0.20, 0.0, (242, 68, 42), 2.0, "noise", 128, 518)
    wood = ((118, 82, 48), 0.88, 0.0, None, 1.0, "wood", 128, 519)

    # Extra Organic Trees
    _export("world/trees/ancient_tree.glb", "AncientTree", _build_ancient_tree, [sw_bark, sw_moss])
    _export("world/trees/birch_tree.glb", "BirchTree", _build_birch_tree, [birch_b, birch_l1, birch_l2])
    _export("world/trees/yggdrasil_shoot.glb", "YggdrasilShoot", _build_yggdrasil_shoot, [ygg_b, ygg_g, ygg_hi])
    _export("world/trees/ashwood_tree.glb", "AshwoodTree", _build_ashwood_tree, [ash_b, ember, ash_crown])

    # Upgraded Organic Bushes & Crops
    _export("world/bushes/berry_bush.glb", "BerryBush", _build_berry_bush, [sw_bark, bush_g, berry_r])
    _export("world/bushes/ancient_sapling.glb", "AncientSapling", _build_ancient_sapling, [sw_bark, sap_g])
    _export("world/bushes/flax_patch.glb", "FlaxPatch", _build_flax_patch, [bush_g, flax_c, flax_ctr])
    _export("world/bushes/barley_patch.glb", "BarleyPatch", _build_barley_patch, [barley_s, barley_e])

    # Special Rocks & Ores (unchanged)
    _export("world/rocks/bone_pile.glb", "BonePile", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.22), (1.15, 0.95, 0.38), bevel=0.10, mat_index=0),
        add_bm_box(bm, (0.24, 0.18, 0.48), (0.34, 0.34, 0.32), bevel=0.07, mat_index=0),
        add_bm_cyl(bm, (-0.32, -0.18, 0.40), 0.06, 0.05, 0.72, segs=6, rot_euler=(0.7, 0.5, 0.0), mat_index=0),
    ), [bone])
    _export("world/rocks/dragon_nest.glb", "DragonNest", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.20), 0.92, 0.78, 0.40, segs=9, mat_index=0),
        add_bm_cyl(bm, (0.0, 0.0, 0.68), 0.28, 0.16, 0.68, segs=8, mat_index=1),
    ), [wood, violet])
    _export("world/rocks/jotunn_shrine.glb", "JotunnShrine", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.48), (1.05, 1.05, 0.96), bevel=0.08, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 1.18), (0.42, 0.42, 0.48), bevel=0.10, mat_index=1),
    ), [stone, ice])
    _export("world/ores/flametal_spire.glb", "FlametalSpire", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 1.05), 0.92, 0.32, 2.1, segs=7, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 1.25), (0.38, 0.38, 0.95), bevel=0.06, mat_index=1),
    ), [ash_b, ember])
    _export("world/ores/frost_glacier.glb", "FrostGlacier", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 1.15), 0.88, 0.22, 2.3, segs=6, mat_index=0),
        add_bm_cyl(bm, (0.55, 0.25, 0.72), 0.44, 0.12, 1.4, segs=6, rot_euler=(0.15, 0.22, 0.0), mat_index=0),
    ), [ice])

    # Monuments & Utilities (unchanged)
    _export("world/altars/sacrificial_stone.glb", "SacrificialStone", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 2.10), (1.50, 0.75, 4.20), bevel=0.10, mat_index=0, taper_top=0.84),
        add_bm_box(bm, (0.0, 0.40, 2.30), (0.14, 0.18, 0.28), mat_index=1),
    ), [stone, ash_b])
    _export("world/altars/forsaken_altar.glb", "ForsakenAltar", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.28), 1.65, 1.48, 0.56, segs=8, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.68), (0.95, 0.95, 0.24), bevel=0.04, mat_index=1),
    ), [stone, rune_r])
    _export("world/altars/vegvisir.glb", "Vegvisir", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.15), (0.85, 0.42, 2.30), bevel=0.06, mat_index=0, taper_top=0.88),
        add_bm_box(bm, (0.0, 0.22, 1.25), (0.42, 0.04, 0.88), mat_index=1),
    ), [stone, rune_r])
    _export("world/altars/gravestone.glb", "Gravestone", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.62), (0.80, 0.35, 1.24), bevel=0.08, mat_index=0, taper_top=0.82),
        add_bm_box(bm, (0.0, 0.18, 0.72), (0.28, 0.04, 0.48), mat_index=1),
    ), [stone, sap_g])


if __name__ == "__main__":
    build_all()
