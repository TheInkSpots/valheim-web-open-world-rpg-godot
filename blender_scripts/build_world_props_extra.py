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
    add_hanging_moss_curtain,
    add_leaf_blade,
    add_leaf_bough_spray,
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
    # Tall gnarled swamp patriarch (~12.6m tall) with wide roots, twisted limbs & hanging moss curtains
    add_roots(bm, 6, 1.85, 2.25, 0.44, mat_index=0, seed=2)
    add_tapered_branch(
        bm,
        [
            (0.0, 0.0, -0.28),
            (0.28, 0.14, 2.0),
            (-0.22, 0.36, 4.6),
            (0.45, 0.22, 7.2),
            (0.82, 0.38, 9.6),
        ],
        [0.82, 0.58, 0.48, 0.34, 0.18],
        segs=7,
        mat_index=0,
    )
    limbs = [
        ([(0.12, 0.24, 5.2), (1.65, 0.92, 6.8), (3.15, 1.55, 7.6)], [0.28, 0.17, 0.08]),
        ([(-0.14, 0.28, 5.5), (-1.75, -0.82, 7.0), (-3.05, -1.45, 7.2)], [0.27, 0.16, 0.08]),
        ([(0.28, 0.20, 6.5), (-0.95, 1.68, 8.0), (-1.85, 2.75, 8.2)], [0.24, 0.14, 0.07]),
        ([(0.48, 0.16, 7.2), (1.48, -1.48, 8.5), (2.45, -2.55, 8.4)], [0.22, 0.13, 0.06]),
        ([(0.65, 0.30, 8.4), (-0.45, -1.10, 9.8), (-0.95, -1.95, 10.6)], [0.18, 0.10, 0.05]),
    ]
    for idx_l, (pts, rads) in enumerate(limbs):
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
        tip = pts[-1]
        add_leaf_bough_spray(bm, (tip[0], tip[1], tip[2] + 0.45), 2.15, 1.35, frond_count=6, seed=10 + idx_l, mat_index=1, droop=0.28)
        add_hanging_moss_curtain(bm, (tip[0] * 0.88, tip[1] * 0.88, tip[2] - 0.15), 2.35, 0.65, seed=20 + idx_l, mat_index=1)
        mid = pts[1]
        add_hanging_moss_curtain(bm, (mid[0], mid[1], mid[2] - 0.20), 1.90, 0.55, seed=30 + idx_l, mat_index=1)
    for pos, rad, hgt, sd in (
        ((0.82, 0.38, 10.2), 2.65, 1.65, 41),
        ((0.25, 0.15, 11.4), 1.95, 1.40, 42),
        ((0.95, 0.50, 12.1), 1.25, 1.00, 43),
    ):
        add_leaf_bough_spray(bm, pos, rad, hgt, frond_count=6, seed=sd, mat_index=1, droop=0.26)


def _build_birch_tree(bm):
    # Tall slender white-bark birch (~13.8m tall) with graceful twin-forked limbs & airy golden-lime sprays
    add_roots(bm, 5, 1.05, 1.25, 0.25, mat_index=0, seed=4)
    add_tapered_branch(
        bm,
        [
            (0.0, 0.0, -0.22),
            (-0.08, 0.06, 2.2),
            (0.12, -0.06, 4.8),
            (-0.08, 0.10, 7.6),
            (0.06, 0.04, 10.2),
            (0.02, -0.02, 12.2),
        ],
        [0.44, 0.32, 0.26, 0.19, 0.12, 0.05],
        segs=6,
        mat_index=0,
    )
    limbs = [
        ([(0.06, -0.04, 5.8), (1.15, 0.62, 7.4), (2.05, 1.05, 8.9)], [0.16, 0.09, 0.04]),
        ([(-0.04, 0.06, 6.4), (-1.10, -0.58, 8.1), (-1.95, -0.98, 9.5)], [0.15, 0.09, 0.04]),
        ([(0.0, 0.08, 7.2), (-0.52, 1.12, 8.8), (-0.95, 1.95, 10.3)], [0.14, 0.08, 0.04]),
        ([(0.04, -0.04, 7.8), (0.68, -1.08, 9.3), (1.28, -1.85, 10.8)], [0.13, 0.08, 0.035]),
        ([(0.04, 0.02, 9.0), (0.85, 0.82, 10.6), (1.35, 1.32, 11.9)], [0.11, 0.06, 0.03]),
        ([(-0.02, 0.04, 9.5), (-0.82, 0.55, 11.0), (-1.28, 0.88, 12.2)], [0.10, 0.06, 0.03]),
    ]
    for idx_l, (pts, rads) in enumerate(limbs):
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
        tip = pts[-1]
        mid = pts[1]
        add_leaf_bough_spray(bm, (mid[0], mid[1], mid[2] + 0.45), 1.45, 1.15, frond_count=5, seed=10 + idx_l, mat_index=1, droop=0.14)
        add_leaf_bough_spray(bm, (tip[0], tip[1], tip[2] + 0.35), 1.65, 1.25, frond_count=6, seed=30 + idx_l, mat_index=2, droop=0.12)
    for pos, rad, hgt, mi, sd in (
        ((0.02, 0.0, 11.2), 1.95, 1.50, 1, 61),
        ((0.06, 0.04, 12.5), 1.55, 1.30, 2, 62),
        ((0.0, -0.04, 13.4), 1.00, 0.90, 2, 63),
    ):
        add_leaf_bough_spray(bm, pos, rad, hgt, frond_count=6, seed=sd, mat_index=mi, droop=0.10)


def _build_yggdrasil_shoot(bm):
    # Majestic spiraling world-tree shoot (~14.8m tall) with sweeping candelabra limbs & luminous crown
    add_roots(bm, 6, 1.65, 1.95, 0.36, mat_index=0, seed=5)
    pts = []
    rads = []
    for i in range(9):
        t = i / 8.0
        ang = t * math.pi * 1.35
        rad_spiral = 0.38 * math.sin(t * math.pi)
        pts.append((math.cos(ang) * rad_spiral, math.sin(ang) * rad_spiral, -0.25 + t * 11.8))
        rads.append(0.58 * (1.0 - t * 0.72))
    add_tapered_branch(bm, pts, rads, segs=7, mat_index=0)
    for idx_b, (ang, z0, reach, rise) in enumerate((
        (0.3, 6.2, 2.8, 3.2),
        (1.6, 6.9, 2.6, 3.3),
        (2.8, 7.5, 2.7, 3.1),
        (4.1, 8.2, 2.5, 3.0),
        (5.3, 8.9, 2.2, 2.8),
    )):
        dx, dy = math.cos(ang), math.sin(ang)
        p0 = (dx * 0.18, dy * 0.18, z0)
        p1 = (dx * reach * 0.58, dy * reach * 0.58, z0 + rise * 0.52)
        p2 = (dx * reach, dy * reach, z0 + rise)
        add_tapered_branch(bm, [p0, p1, p2], [0.22, 0.13, 0.06], segs=5, mat_index=0)
        add_leaf_bough_spray(bm, (p2[0], p2[1], p2[2] + 0.35), 1.95, 1.35, frond_count=6, seed=10 + idx_b, mat_index=1, droop=0.14)
    add_leaf_bough_spray(bm, (0.0, 0.0, 12.2), 2.55, 1.65, frond_count=7, seed=17, mat_index=1, droop=0.12)
    add_leaf_bough_spray(bm, (0.12, -0.10, 13.8), 1.65, 1.35, frond_count=6, seed=19, mat_index=2, droop=0.08)


def _build_ashwood_tree(bm):
    # Tall scorched volcanic Ashwood tree (~12.4m tall) with jagged branches, ember seams & ash-leaf crowns
    add_roots(bm, 5, 1.55, 1.85, 0.36, mat_index=0, seed=6)
    add_tapered_branch(
        bm,
        [
            (0.0, 0.0, -0.25),
            (-0.18, 0.12, 2.1),
            (0.24, -0.16, 4.6),
            (-0.20, 0.22, 7.2),
            (0.12, 0.06, 9.8),
            (-0.04, 0.08, 11.4),
        ],
        [0.60, 0.45, 0.35, 0.25, 0.15, 0.07],
        segs=6,
        mat_index=0,
    )
    limbs = [
        ([(0.10, -0.08, 5.4), (1.35, 0.65, 7.1), (2.55, 1.05, 8.6)], [0.21, 0.13, 0.05]),
        ([(-0.12, 0.16, 6.0), (-1.38, -0.62, 7.6), (-2.48, -1.12, 9.1)], [0.20, 0.12, 0.05]),
        ([(0.0, 0.12, 7.0), (-0.68, 1.35, 8.6), (-1.18, 2.25, 10.1)], [0.17, 0.10, 0.04]),
        ([(0.08, -0.08, 7.4), (0.95, -1.25, 9.0), (1.65, -2.10, 10.4)], [0.17, 0.10, 0.04]),
        ([(0.08, 0.04, 8.8), (0.65, 0.85, 10.4), (1.05, 1.38, 11.6)], [0.13, 0.07, 0.03]),
    ]
    for idx_l, (pts, rads) in enumerate(limbs):
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
        tip = pts[-1]
        add_leaf_bough_spray(bm, (tip[0], tip[1], tip[2] + 0.25), 1.55, 1.05, frond_count=5, seed=20 + idx_l, mat_index=2, droop=0.20)
    # Glowing ember cracks nestled at trunk forks
    for ex, ey, ez in ((0.42, 0.22, 6.0), (-0.40, -0.18, 6.7), (0.18, 0.20, 8.0), (-0.12, -0.14, 9.4)):
        add_foliage_cluster(bm, (ex, ey, ez), 0.22, 0.20, 0.30, subdivisions=0, roughness=0.25, seed=int(ez * 10), mat_index=1)
    add_leaf_bough_spray(bm, (0.04, 0.06, 11.7), 1.75, 1.15, frond_count=6, seed=29, mat_index=2, droop=0.18)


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
