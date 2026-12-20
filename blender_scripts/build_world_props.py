"""Build sculpted organic low-poly Valheim trees, ore boulder & all 4 sailing ships.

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
from mathutils import Matrix, Vector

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


def _ortho_basis(tangent):
    t = tangent.normalized()
    up = Vector((0.0, 0.0, 1.0)) if abs(t.z) < 0.92 else Vector((1.0, 0.0, 0.0))
    side = t.cross(up).normalized()
    ortho = side.cross(t).normalized()
    return side, ortho


def add_tapered_branch(bm, points, radii, segs=6, mat_index=0):
    """Build a curving, tapering capped tube along 3D polyline `points`."""
    rings = []
    n = len(points)
    for i in range(n):
        p = Vector(points[i])
        r = radii[i]
        if i == 0:
            tan = Vector(points[1]) - p
        elif i == n - 1:
            tan = p - Vector(points[i - 1])
        else:
            tan = Vector(points[i + 1]) - Vector(points[i - 1])
        if tan.length_squared < 1e-6:
            tan = Vector((0.0, 0.0, 1.0))
        side, ortho = _ortho_basis(tan)
        ring = []
        for s in range(segs):
            ang = s * (math.tau / segs)
            offset = (side * math.cos(ang) + ortho * math.sin(ang)) * r
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_index

    if len(rings[0]) >= 3:
        f_bot = bm.faces.new(list(reversed(rings[0])))
        f_bot.material_index = mat_index
    if len(rings[-1]) >= 3:
        f_top = bm.faces.new(rings[-1])
        f_top.material_index = mat_index


def add_foliage_cluster(bm, center, rx, ry, rz, subdivisions=1, roughness=0.22, seed=1, mat_index=1):
    """Organic irregular leafy clump (icosphere perturbed with deterministic 3D waves)."""
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=1.0)
    verts = res["verts"]
    c = Vector(center)
    for v in verts:
        p = v.co
        bump = (
            math.sin(p.x * 3.1 + p.y * 2.3 + seed * 1.7) * 0.50
            + math.cos(p.y * 4.1 - p.z * 2.9 + seed * 2.3) * 0.35
            + math.sin(p.z * 5.3 + p.x * 3.7 - seed * 0.9) * 0.15
        )
        scale = 1.0 + bump * roughness
        z_val = p.z * rz * scale
        if p.z < 0.0:
            z_val *= 0.68 # Slightly flatter canopy underside like real sunlit crowns
        v.co = c + Vector((p.x * rx * scale, p.y * ry * scale, z_val))
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_index
    return verts


def add_conifer_tier(bm, z_base, radius, droop, bough_count, mat_index=1, seed=1):
    """Ring of downward-drooping tapered conifer frond wedges staggered around the trunk."""
    for i in range(bough_count):
        ang = (i / float(bough_count)) * math.tau + (seed * 0.67) + math.sin(i * 2.1 + seed) * 0.14
        r_var = radius * (0.86 + 0.24 * (0.5 + 0.5 * math.sin(i * 3.7 + seed * 1.3)))
        droop_var = droop * (0.88 + 0.24 * (0.5 + 0.5 * math.cos(i * 2.9 + seed)))
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        perp = Vector((-d.y, d.x, 0.0))
        root = Vector((0.0, 0.0, z_base + 0.16 * (i % 2))) + d * 0.14
        mid = root + d * (r_var * 0.52) + Vector((0.0, 0.0, -droop_var * 0.42))
        tip = root + d * r_var + Vector((0.0, 0.0, -droop_var))
        w0 = radius * 0.24
        w1 = radius * 0.34
        h0 = max(0.18, radius * 0.17)
        h1 = max(0.10, radius * 0.11)

        # Build a 4-vertex arched frond diamond at root, mid, and pointed tip
        ring_r = [
            bm.verts.new(root + Vector((0.0, 0.0, h0))),
            bm.verts.new(root + perp * w0),
            bm.verts.new(root + Vector((0.0, 0.0, -h0 * 0.45))),
            bm.verts.new(root - perp * w0),
        ]
        ring_m = [
            bm.verts.new(mid + Vector((0.0, 0.0, h1))),
            bm.verts.new(mid + perp * w1 + Vector((0.0, 0.0, -0.06))),
            bm.verts.new(mid + Vector((0.0, 0.0, -h1 * 0.55))),
            bm.verts.new(mid - perp * w1 + Vector((0.0, 0.0, -0.06))),
        ]
        v_tip = bm.verts.new(tip)

        for k in range(4):
            kn = (k + 1) % 4
            f1 = bm.faces.new((ring_r[k], ring_r[kn], ring_m[kn], ring_m[k]))
            f1.material_index = mat_index
            f2 = bm.faces.new((ring_m[k], ring_m[kn], v_tip))
            f2.material_index = mat_index
        f_cap = bm.faces.new(list(reversed(ring_r)))
        f_cap.material_index = mat_index


def add_leaf_blade(bm, base_pos, length, width, tilt_rad, yaw_rad, mat_index=0):
    """Slender arched tapered leaf blade."""
    b = Vector(base_pos)
    fwd = Vector((math.cos(yaw_rad), math.sin(yaw_rad), 0.0))
    side = Vector((-fwd.y, fwd.x, 0.0))
    up = Vector((0.0, 0.0, 1.0))

    p0 = b
    p1 = b + fwd * (math.sin(tilt_rad) * length * 0.45) + up * (math.cos(tilt_rad) * length * 0.48)
    p2 = p1 + fwd * (math.sin(tilt_rad + 0.55) * length * 0.36) + up * (math.cos(tilt_rad + 0.55) * length * 0.34)
    p3 = p2 + fwd * (math.sin(tilt_rad + 1.05) * length * 0.24) + up * (math.cos(tilt_rad + 1.05) * length * 0.16)

    v0l = bm.verts.new(p0 - side * width * 0.35)
    v0r = bm.verts.new(p0 + side * width * 0.35)
    v1l = bm.verts.new(p1 - side * width * 0.55)
    v1r = bm.verts.new(p1 + side * width * 0.55)
    v2l = bm.verts.new(p2 - side * width * 0.32)
    v2r = bm.verts.new(p2 + side * width * 0.32)
    v_tip = bm.verts.new(p3)

    for face_verts in ((v0l, v0r, v1r, v1l), (v1l, v1r, v2r, v2l), (v2l, v2r, v_tip)):
        f = bm.faces.new(face_verts)
        f.material_index = mat_index


def add_roots(bm, count, start_z, spread, root_r, mat_index=0, seed=1):
    for i in range(count):
        ang = (i / float(count)) * math.tau + seed * 0.4
        dx, dy = math.cos(ang), math.sin(ang)
        pts = [
            (dx * root_r * 0.35, dy * root_r * 0.35, start_z),
            (dx * spread * 0.52, dy * spread * 0.52, start_z * 0.36),
            (dx * spread, dy * spread, -0.14),
        ]
        add_tapered_branch(bm, pts, [root_r, root_r * 0.62, root_r * 0.22], segs=5, mat_index=mat_index)


def build_trees_and_ores():
    # 1. Beech Tree (Meadows) — flared roots, curved trunk, forked limbs, 2-tone leafy crown
    reset_scene()
    m_bark = make_material("tr_bark", (102, 74, 48), roughness=0.92, pattern="wood", seed=201)
    m_leaf_in = make_material("tr_beech_dark", (52, 110, 40), roughness=0.88, pattern="leaf", seed=202)
    m_leaf_hi = make_material("tr_beech_sun", (86, 152, 56), roughness=0.84, pattern="leaf", seed=208)
    obj = new_mesh_obj("BeechTree")
    bm = bmesh.new()
    add_roots(bm, 4, 0.85, 1.05, 0.28, mat_index=0, seed=1)
    add_tapered_branch(
        bm,
        [(0.0, 0.0, -0.14), (0.04, -0.02, 0.9), (-0.06, 0.08, 2.2), (0.05, 0.04, 3.6), (0.0, 0.0, 4.7)],
        [0.48, 0.36, 0.30, 0.24, 0.16],
        segs=7,
        mat_index=0,
    )
    boughs = [
        ([(0.02, 0.04, 3.1), (0.65, 0.38, 3.9), (1.28, 0.62, 4.65)], [0.19, 0.12, 0.06]),
        ([(-0.02, 0.05, 3.3), (-0.72, -0.32, 4.1), (-1.32, -0.58, 4.85)], [0.18, 0.11, 0.06]),
        ([(0.03, 0.02, 3.5), (-0.34, 0.68, 4.3), (-0.58, 1.24, 5.05)], [0.16, 0.10, 0.05]),
        ([(0.02, -0.02, 3.4), (0.42, -0.66, 4.15), (0.82, -1.16, 4.75)], [0.16, 0.10, 0.05]),
    ]
    for pts, rads in boughs:
        add_tapered_branch(bm, pts, rads, segs=5, mat_index=0)
    clumps = [
        # Inner shaded canopy
        ((0.0, 0.0, 4.9), 1.45, 1.38, 1.05, 1, 1),
        ((0.95, 0.45, 4.55), 1.05, 0.95, 0.78, 2, 1),
        ((-0.95, -0.42, 4.75), 1.12, 1.02, 0.82, 3, 1),
        ((-0.42, 0.92, 4.85), 0.98, 1.08, 0.76, 4, 1),
        ((0.62, -0.88, 4.60), 1.02, 0.96, 0.78, 5, 1),
        # Sunlit outer/upper crown clusters
        ((0.05, -0.05, 6.15), 1.32, 1.24, 0.98, 6, 2),
        ((0.0, 0.08, 7.05), 0.86, 0.82, 0.72, 7, 2),
        ((1.35, 0.62, 5.10), 0.88, 0.82, 0.66, 8, 2),
        ((-1.32, -0.58, 5.25), 0.90, 0.84, 0.68, 9, 2),
        ((-0.55, 1.28, 5.42), 0.84, 0.88, 0.66, 10, 2),
        ((0.88, -1.12, 5.18), 0.84, 0.80, 0.64, 11, 2),
        ((0.76, 0.86, 5.75), 0.86, 0.82, 0.66, 12, 2),
        ((-0.82, 0.42, 5.82), 0.88, 0.78, 0.66, 13, 2),
        ((0.28, -0.74, 5.95), 0.80, 0.84, 0.64, 14, 2),
    ]
    for c, rx, ry, rz, sd, mi in clumps:
        add_foliage_cluster(bm, c, rx, ry, rz, subdivisions=1, roughness=0.24, seed=sd, mat_index=mi)
    finalize_bmesh(obj, bm, [m_bark, m_leaf_in, m_leaf_hi])
    export_glb("world/trees/beech_tree.glb", [obj])

    # 2. Pine Tree (Black Forest / Mountains) — gnarled roots, tall trunk, 6 drooping frond tiers
    reset_scene()
    m_bark = make_material("pn_bark", (76, 50, 32), roughness=0.94, pattern="wood", seed=203)
    m_need_dk = make_material("pn_need_dark", (30, 72, 36), roughness=0.92, pattern="leaf", seed=204)
    m_need_lt = make_material("pn_need_sun", (48, 102, 48), roughness=0.88, pattern="leaf", seed=209)
    obj = new_mesh_obj("PineTree")
    bm = bmesh.new()
    add_roots(bm, 4, 0.72, 0.92, 0.24, mat_index=0, seed=3)
    add_tapered_branch(
        bm,
        [(0.0, 0.0, -0.14), (0.02, 0.0, 2.0), (-0.04, 0.03, 4.5), (0.02, -0.02, 6.8), (0.0, 0.0, 8.7)],
        [0.42, 0.30, 0.22, 0.14, 0.05],
        segs=6,
        mat_index=0,
    )
    tiers = [
        (2.45, 2.65, 0.92, 7, 1, 1),
        (3.55, 2.30, 0.80, 7, 1, 2),
        (4.65, 1.92, 0.68, 6, 1, 3),
        (5.70, 1.56, 0.56, 6, 2, 4),
        (6.70, 1.18, 0.44, 5, 2, 5),
        (7.60, 0.78, 0.30, 5, 2, 6),
    ]
    for zb, rad, drp, cnt, mi, sd in tiers:
        add_conifer_tier(bm, zb, rad, drp, cnt, mat_index=mi, seed=sd)
    add_bm_cyl(bm, (0.0, 0.0, 8.65), 0.38, 0.03, 1.35, segs=6, mat_index=2)
    finalize_bmesh(obj, bm, [m_bark, m_need_dk, m_need_lt])
    export_glb("world/trees/pine_tree.glb", [obj])

    # 3. Faceted Ore Boulder (unchanged silhouette)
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
    add_bm_box(bm, (0.0, 0.0, hull_h * 0.45), (width, length * 0.78, hull_h * 0.85), bevel=0.14, mat_index=0)
    for sx in (-1.0, 1.0):
        add_bm_box(bm, (sx * (width * 0.46), 0.0, hull_h * 0.75), (0.20, length * 0.76, hull_h * 0.52), bevel=0.04, mat_index=1)
    add_bm_box(bm, (0.0, hl * 0.82, hull_h * 0.65), (width * 0.56, length * 0.24, hull_h * 0.9), bevel=0.10, mat_index=0, taper_top=0.65)
    add_bm_box(bm, (0.0, -hl * 0.82, hull_h * 0.65), (width * 0.56, length * 0.24, hull_h * 0.9), bevel=0.10, mat_index=0, taper_top=0.65)
    if prow_curl:
        add_bm_cyl(bm, (0.0, hl * 0.96, hull_h * 1.45), 0.22, 0.10, hull_h * 1.8, segs=6, rot_euler=(-0.38, 0.0, 0.0), mat_index=1)
        add_bm_cyl(bm, (0.0, -hl * 0.94, hull_h * 1.25), 0.18, 0.08, hull_h * 1.4, segs=6, rot_euler=(0.35, 0.0, 0.0), mat_index=1)
    if shields:
        count = 5 if length > 12.0 else 4
        for i in range(count):
            yy = -length * 0.26 + i * (length * 0.52 / max(1, count - 1))
            for sx in (-1.0, 1.0):
                add_bm_cyl(bm, (sx * (width * 0.54), yy, hull_h * 0.82), 0.36, 0.36, 0.08, segs=10, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=2)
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
