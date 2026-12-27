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


def add_leaf_bough_spray(bm, center, radius, height, frond_count=7, seed=1, mat_index=1, droop=0.18):
    """Layered 3D botanical foliage spray: overlapping arched multi-lobed leaf boughs fanning in 3D
    instead of sphere blobs, creating realistic ragged forest silhouettes while staying opaque & light."""
    c = Vector(center)
    for i in range(frond_count):
        t_layer = float(i) / max(1.0, float(frond_count))
        ang = i * 2.399963 + seed * 1.13  # Golden-angle phyllotaxis prevents symmetry/grid patterns
        pitch = -0.18 + t_layer * 0.72 + math.sin(i * 3.1 + seed) * 0.14
        r_len = radius * (0.78 + 0.34 * (0.5 + 0.5 * math.sin(i * 2.7 + seed * 1.7)))
        w_frond = r_len * (0.48 + 0.12 * math.cos(i * 1.9 + seed))
        h_arch = height * (0.32 + 0.36 * t_layer)

        fwd = Vector((math.cos(ang), math.sin(ang), 0.0))
        side = Vector((-fwd.y, fwd.x, 0.0))
        up = Vector((0.0, 0.0, 1.0))

        base = c + Vector((0.0, 0.0, (t_layer - 0.38) * height * 0.72)) - fwd * (r_len * 0.14)
        mid = base + fwd * (r_len * 0.54) + up * (math.sin(pitch) * r_len * 0.38 + h_arch * 0.34)
        tip = base + fwd * r_len + up * (math.sin(pitch) * r_len * 0.42 - droop * r_len)

        # 3D arched diamond/tented leaf bough (upper ridge + side wings + subtle underside depth)
        v_base = bm.verts.new(base)
        v_mid_top = bm.verts.new(mid + up * (height * 0.22))
        v_mid_bot = bm.verts.new(mid - up * (height * 0.14))
        v_mid_l = bm.verts.new(mid - side * w_frond - up * (height * 0.04))
        v_mid_r = bm.verts.new(mid + side * w_frond - up * (height * 0.04))
        v_tip = bm.verts.new(tip)

        # Outward-facing solid prism facets (8 tris per spray, solid for shadows & opaque foliage shader)
        for tri in (
            (v_base, v_mid_r, v_mid_top),
            (v_base, v_mid_top, v_mid_l),
            (v_base, v_mid_l, v_mid_bot),
            (v_base, v_mid_bot, v_mid_r),
            (v_mid_top, v_mid_r, v_tip),
            (v_mid_top, v_tip, v_mid_l),
            (v_mid_bot, v_mid_l, v_tip),
            (v_mid_bot, v_tip, v_mid_r),
        ):
            f = bm.faces.new(tri)
            f.material_index = mat_index


def add_hanging_moss_curtain(bm, anchor, length, width, seed=1, mat_index=1):
    """Tapered multi-strip hanging moss veil draping vertically from swamp limbs."""
    a = Vector(anchor)
    for k in range(2):
        ang = seed * 1.3 + k * (math.pi * 0.5)
        side = Vector((math.cos(ang), math.sin(ang), 0.0)) * (width * 0.5)
        ortho = Vector((-math.sin(ang), math.cos(ang), 0.0)) * (width * 0.16)
        p0 = a
        p1 = a + Vector((math.sin(seed + k) * 0.12, math.cos(seed + k) * 0.12, -length * 0.55))
        p2 = a + Vector((math.sin(seed + k + 1.1) * 0.18, math.cos(seed + k + 1.1) * 0.18, -length))
        v0 = bm.verts.new(p0 + side)
        v1 = bm.verts.new(p0 - side)
        v2 = bm.verts.new(p1 - side * 0.7 + ortho)
        v3 = bm.verts.new(p1 + side * 0.7 + ortho)
        v4 = bm.verts.new(p2)
        for verts_f in ((v0, v1, v2, v3), (v3, v2, v4)):
            f = bm.faces.new(verts_f)
            f.material_index = mat_index


def add_conifer_tier(bm, z_base, radius, droop, bough_count, mat_index=1, seed=1, bark_index=0):
    """Whorl of sweeping multi-segmented conifer boughs with upturned tips and layered needle skirts."""
    for i in range(bough_count):
        ang = (i / float(bough_count)) * math.tau + (seed * 0.79) + math.sin(i * 2.3 + seed) * 0.16
        r_var = radius * (0.84 + 0.28 * (0.5 + 0.5 * math.sin(i * 3.7 + seed * 1.3)))
        droop_var = droop * (0.85 + 0.25 * (0.5 + 0.5 * math.cos(i * 2.9 + seed)))
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        perp = Vector((-d.y, d.x, 0.0))
        z0 = z_base + 0.18 * (i % 2)
        root = Vector((0.0, 0.0, z0)) + d * 0.12
        # Sweeping arch: dips gently in middle, lifts slightly at outer needle tip like real spruce/pine
        mid = root + d * (r_var * 0.55) + Vector((0.0, 0.0, -droop_var * 0.68))
        tip = root + d * r_var + Vector((0.0, 0.0, -droop_var * 0.52))
        w0 = radius * 0.18
        w1 = radius * 0.34
        h0 = max(0.16, radius * 0.15)
        h1 = max(0.11, radius * 0.12)

        ring_r = [
            bm.verts.new(root + Vector((0.0, 0.0, h0))),
            bm.verts.new(root + perp * w0),
            bm.verts.new(root + Vector((0.0, 0.0, -h0 * 0.42))),
            bm.verts.new(root - perp * w0),
        ]
        ring_m = [
            bm.verts.new(mid + Vector((0.0, 0.0, h1))),
            bm.verts.new(mid + perp * w1 + Vector((0.0, 0.0, -0.09))),
            bm.verts.new(mid + Vector((0.0, 0.0, -h1 * 0.50))),
            bm.verts.new(mid - perp * w1 + Vector((0.0, 0.0, -0.09))),
        ]
        v_tip = bm.verts.new(tip)

        for k in range(4):
            kn = (k + 1) % 4
            f1 = bm.faces.new((ring_r[k], ring_r[kn], ring_m[kn], ring_m[k]))
            f1.material_index = mat_index
            f2 = bm.faces.new((ring_m[k], ring_m[kn], v_tip))
            f2.material_index = mat_index
        f_cap = bm.faces.new(list(reversed(ring_r)))
        f_cap.material_index = bark_index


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
    # 1. Tall Beech Tree (Meadows, ~13.2m tall) — buttressed roots, tall sinuous trunk, primary+secondary limbs,
    #    and layered 3D botanical leaf-bough sprays in shade & sunlit green tones.
    reset_scene()
    m_bark = make_material("tr_bark", (102, 74, 48), roughness=0.92, pattern="wood", seed=201)
    m_leaf_in = make_material("tr_beech_dark", (46, 102, 36), roughness=0.88, pattern="leaf", seed=202)
    m_leaf_hi = make_material("tr_beech_sun", (88, 156, 56), roughness=0.84, pattern="leaf", seed=208)
    obj = new_mesh_obj("BeechTree")
    bm = bmesh.new()
    add_roots(bm, 6, 1.45, 1.75, 0.36, mat_index=0, seed=1)
    add_tapered_branch(
        bm,
        [
            (0.0, 0.0, -0.25),
            (0.06, -0.04, 1.6),
            (-0.10, 0.12, 3.8),
            (0.08, 0.06, 6.0),
            (-0.04, -0.04, 8.2),
            (0.02, 0.04, 10.2),
        ],
        [0.64, 0.46, 0.38, 0.30, 0.20, 0.10],
        segs=7,
        mat_index=0,
    )
    # 5 primary boughs + forked secondary sub-branches
    bough_specs = [
        (0.35, 5.2, 3.2, 3.0),
        (1.65, 5.6, 3.0, 3.2),
        (2.90, 5.4, 3.3, 2.9),
        (4.15, 6.0, 2.9, 3.1),
        (5.40, 6.4, 2.7, 3.2),
    ]
    canopy_anchors = []
    for idx_b, (ang, z0, reach, rise) in enumerate(bough_specs):
        dx, dy = math.cos(ang), math.sin(ang)
        p0 = (dx * 0.18, dy * 0.18, z0)
        p1 = (dx * reach * 0.52, dy * reach * 0.52, z0 + rise * 0.56)
        p2 = (dx * reach, dy * reach, z0 + rise)
        add_tapered_branch(bm, [p0, p1, p2], [0.22, 0.13, 0.06], segs=5, mat_index=0)
        canopy_anchors.append((p2, 1.95, 1.45, 2, 10 + idx_b))
        canopy_anchors.append(((p1[0] * 1.15, p1[1] * 1.15, p1[2] + 0.55), 1.65, 1.20, 1, 30 + idx_b))
        # Forked secondary twig limb
        for side_sign in (-1.0, 1.0):
            sa = ang + side_sign * 0.58
            sdx, sdy = math.cos(sa), math.sin(sa)
            sp_tip = (p1[0] + sdx * 1.55, p1[1] + sdy * 1.55, p1[2] + 1.25)
            add_tapered_branch(bm, [p1, sp_tip], [0.11, 0.045], segs=4, mat_index=0)
            canopy_anchors.append((sp_tip, 1.55, 1.15, 2 if side_sign > 0 else 1, 50 + idx_b * 2 + (1 if side_sign > 0 else 0)))
    # Upper central crown tiers
    canopy_anchors.extend([
        ((0.0, 0.0, 9.2), 2.35, 1.70, 1, 71),
        ((0.35, -0.25, 10.6), 2.05, 1.55, 2, 72),
        ((-0.25, 0.30, 11.7), 1.60, 1.30, 2, 73),
        ((0.05, 0.02, 12.6), 1.05, 0.95, 2, 74),
    ])
    for pos, rad, hgt, mi, sd in canopy_anchors:
        add_leaf_bough_spray(bm, pos, rad * 1.08, hgt, frond_count=4, seed=sd, mat_index=mi, droop=0.16)
    finalize_bmesh(obj, bm, [m_bark, m_leaf_in, m_leaf_hi])
    export_glb("world/trees/beech_tree.glb", [obj])

    # 2. Towering Nordic Pine Tree (Black Forest / Mountains, ~16.5m tall) —
    #    flared roots, bare lower dead stubs, 11 sweeping conifer frond whorls & sharp spruce spire.
    reset_scene()
    m_bark = make_material("pn_bark", (82, 52, 34), roughness=0.94, pattern="wood", seed=203)
    m_need_dk = make_material("pn_need_dark", (26, 68, 34), roughness=0.92, pattern="leaf", seed=204)
    m_need_lt = make_material("pn_need_sun", (46, 104, 48), roughness=0.88, pattern="leaf", seed=209)
    obj = new_mesh_obj("PineTree")
    bm = bmesh.new()
    add_roots(bm, 5, 1.20, 1.45, 0.32, mat_index=0, seed=3)
    add_tapered_branch(
        bm,
        [
            (0.0, 0.0, -0.25),
            (0.04, -0.02, 3.2),
            (-0.06, 0.04, 7.0),
            (0.04, -0.03, 11.2),
            (-0.02, 0.02, 14.4),
            (0.0, 0.0, 16.0),
        ],
        [0.54, 0.40, 0.30, 0.20, 0.11, 0.04],
        segs=7,
        mat_index=0,
    )
    # Weathered bare lower dead-branch stubs for authentic tall Nordic pine silhouette
    for si in range(5):
        sang = si * 1.32 + 0.4
        sz = 2.1 + si * 0.48
        sdx, sdy = math.cos(sang), math.sin(sang)
        add_tapered_branch(
            bm,
            [(sdx * 0.25, sdy * 0.25, sz), (sdx * 0.95, sdy * 0.95, sz - 0.22)],
            [0.08, 0.03],
            segs=4,
            mat_index=0,
        )
    tiers = [
        (4.30, 3.65, 1.25, 8, 1, 1),
        (5.45, 3.35, 1.15, 8, 1, 2),
        (6.60, 3.05, 1.05, 7, 1, 3),
        (7.75, 2.75, 0.95, 7, 1, 4),
        (8.90, 2.45, 0.85, 7, 1, 5),
        (10.00, 2.12, 0.74, 6, 2, 6),
        (11.10, 1.80, 0.64, 6, 2, 7),
        (12.15, 1.48, 0.54, 6, 2, 8),
        (13.15, 1.16, 0.44, 5, 2, 9),
        (14.10, 0.86, 0.34, 5, 2, 10),
        (14.95, 0.58, 0.22, 4, 2, 11),
    ]
    for zb, rad, drp, cnt, mi, sd in tiers:
        add_conifer_tier(bm, zb, rad, drp, cnt, mat_index=mi, seed=sd, bark_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 15.85), 0.34, 0.02, 1.45, segs=6, mat_index=2)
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
