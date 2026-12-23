"""Build remaining structural pieces, deer rug & 6 station upgrade props."""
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


def _export(rel_path, name, build_fn, mats_spec):
    reset_scene()
    mats = [make_material(f"{name}_{i}", *spec) for i, spec in enumerate(mats_spec)]
    obj = new_mesh_obj(name)
    bm = bmesh.new()
    build_fn(bm)
    finalize_bmesh(obj, bm, mats)
    export_glb(rel_path, [obj])


def _make_glass_material(name, rgb=(165, 224, 245), alpha=0.38):
    mat = make_material(name, rgb, 0.12, 0.0, None, 1.0, "noise", 64, 499)
    if mat.node_tree is not None:
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is not None and "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
    if hasattr(mat, "surface_render_method"):
        mat.surface_render_method = "BLENDED"
    elif hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def _export_multi(rel_path, name, parts_spec, mats_spec, extra_mats=None):
    reset_scene()
    mats = [make_material(f"{name}_{i}", *spec) for i, spec in enumerate(mats_spec)]
    if extra_mats:
        for fn in extra_mats:
            mats.append(fn())
    objs = []
    for part_name, loc, build_fn in parts_spec:
        obj = new_mesh_obj(part_name)
        obj.location = loc
        bm = bmesh.new()
        build_fn(bm)
        finalize_bmesh(obj, bm, mats)
        objs.append(obj)
    export_glb(rel_path, objs)


def build_all():
    wood = ((132, 92, 54), 0.88, 0.0, None, 1.0, "planks", 128, 401)
    core = ((88, 56, 34), 0.90, 0.0, None, 1.0, "wood", 128, 402)
    thatch = ((176, 146, 84), 0.94, 0.0, None, 1.0, "thatch", 128, 403)
    stone = ((136, 138, 144), 0.90, 0.0, None, 1.0, "stone", 128, 404)
    iron = ((74, 78, 86), 0.48, 0.82, None, 1.0, "noise", 128, 405)
    marble = ((44, 42, 52), 0.56, 0.15, None, 1.0, "stone", 128, 406)
    brass = ((196, 152, 68), 0.36, 0.85, None, 1.0, "noise", 128, 407)
    hide = ((156, 114, 72), 0.92, 0.0, None, 1.0, "fur", 128, 408)
    water = ((62, 138, 198), 0.18, 0.0, None, 1.0, "noise", 128, 409)
    violet = ((164, 88, 246), 0.22, 0.0, (164, 88, 246), 1.8, "noise", 128, 410)
    herb = ((78, 148, 58), 0.86, 0.0, None, 1.0, "noise", 128, 411)

    # Structural pieces
    _export("buildings/structures/wood_floor.glb", "WoodFloor", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.10), (2.0, 2.0, 0.18), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, -0.82, 0.04), (2.0, 0.14, 0.08), mat_index=1),
        add_bm_box(bm, (0.0, 0.82, 0.04), (2.0, 0.14, 0.08), mat_index=1),
    ), [wood, core])
    _export("buildings/structures/wood_floor_1x1.glb", "WoodFloor1x1", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.10), (1.0, 1.0, 0.18), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, -0.38, 0.04), (1.0, 0.12, 0.08), mat_index=1),
        add_bm_box(bm, (0.0, 0.38, 0.04), (1.0, 0.12, 0.08), mat_index=1),
    ), [wood, core])
    _export("buildings/structures/wood_wall.glb", "WoodWall", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (2.0, 0.20, 2.0), bevel=0.02, mat_index=0),
        add_bm_box(bm, (-0.90, 0.0, 1.0), (0.18, 0.24, 2.0), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.90, 0.0, 1.0), (0.18, 0.24, 2.0), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 1.92), (2.0, 0.24, 0.16), bevel=0.02, mat_index=1),
    ), [wood, core])
    _export("buildings/structures/wood_half_wall.glb", "WoodHalfWall", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.50), (2.0, 0.20, 1.0), bevel=0.02, mat_index=0),
        add_bm_box(bm, (-0.90, 0.0, 0.50), (0.18, 0.24, 1.0), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.90, 0.0, 0.50), (0.18, 0.24, 1.0), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 0.94), (2.0, 0.24, 0.12), bevel=0.02, mat_index=1),
    ), [wood, core])

    def _build_wood_stair(bm):
        steps = 8
        for i in range(steps):
            t = (i + 0.5) / steps
            sy = -1.0 + t * 2.0
            sz = (i + 0.5) * (2.0 / steps)
            add_bm_box(bm, (0.0, sy, sz), (1.88, 0.28, 0.12), bevel=0.015, mat_index=0)
        for sx in (-0.92, 0.92):
            add_bm_box(bm, (sx, 0.0, 0.96), (0.14, 2.78, 0.26), rot_euler=(math.radians(45.0), 0.0, 0.0), bevel=0.02, mat_index=1)

    _export("buildings/structures/wood_stair.glb", "WoodStair", _build_wood_stair, [wood, core])

    def _build_wood_ladder(bm):
        for sx in (-0.42, 0.42):
            add_bm_box(bm, (sx, 0.0, 1.0), (0.12, 2.82, 0.14), rot_euler=(math.radians(45.0), 0.0, 0.0), bevel=0.015, mat_index=1)
        rungs = 8
        for i in range(rungs):
            t = (i + 0.5) / rungs
            sy = -1.0 + t * 2.0
            sz = (i + 0.5) * (2.0 / rungs)
            add_bm_box(bm, (0.0, sy, sz), (0.86, 0.18, 0.07), bevel=0.01, mat_index=0)

    _export("buildings/structures/wood_ladder.glb", "WoodLadder", _build_wood_ladder, [wood, core])

    def _build_stone_stair(bm):
        steps = 6
        step_h = 2.0 / steps
        step_d = 2.0 / steps
        for i in range(steps):
            h = (i + 1) * step_h
            sy = -1.0 + (i + 0.5) * step_d
            add_bm_box(bm, (0.0, sy, h * 0.5), (2.0, step_d + 0.02, h), bevel=0.025, mat_index=0)

    _export("buildings/structures/stone_stair.glb", "StoneStair", _build_stone_stair, [stone])

    _export("buildings/structures/wood_roof_26.glb", "WoodRoof26", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.52), (2.10, 2.34, 0.24), rot_euler=(math.radians(26.565), 0.0, 0.0), bevel=0.03, mat_index=0),
        add_bm_box(bm, (-0.96, 0.0, 0.40), (0.14, 2.34, 0.14), rot_euler=(math.radians(26.565), 0.0, 0.0), mat_index=1),
        add_bm_box(bm, (0.96, 0.0, 0.40), (0.14, 2.34, 0.14), rot_euler=(math.radians(26.565), 0.0, 0.0), mat_index=1),
    ), [thatch, core])
    _export("buildings/structures/wood_roof_45.glb", "WoodRoof45", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.02), (2.10, 2.94, 0.24), rot_euler=(math.radians(45.0), 0.0, 0.0), bevel=0.03, mat_index=0),
        add_bm_box(bm, (-0.96, 0.0, 0.90), (0.14, 2.94, 0.14), rot_euler=(math.radians(45.0), 0.0, 0.0), mat_index=1),
        add_bm_box(bm, (0.96, 0.0, 0.90), (0.14, 2.94, 0.14), rot_euler=(math.radians(45.0), 0.0, 0.0), mat_index=1),
    ), [thatch, core])

    # Furniture: Table, Bench, Larger Chests
    bm_green = ((42, 76, 62), 0.36, 0.78, None, 1.0, "noise", 128, 412)
    _export("buildings/furniture/wood_table.glb", "WoodTable", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.76), (1.96, 1.06, 0.10), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.26), (1.68, 0.22, 0.08), mat_index=1),
        add_bm_box(bm, (-0.78, 0.0, 0.36), (0.14, 0.86, 0.72), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.78, 0.0, 0.36), (0.14, 0.86, 0.72), bevel=0.015, mat_index=1),
    ), [wood, core])
    _export("buildings/furniture/wood_bench.glb", "WoodBench", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.44), (1.76, 0.46, 0.09), bevel=0.02, mat_index=0),
        add_bm_box(bm, (-0.66, 0.0, 0.20), (0.14, 0.40, 0.40), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.66, 0.0, 0.20), (0.14, 0.40, 0.40), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 0.18), (1.28, 0.12, 0.07), mat_index=1),
    ), [wood, core])
    _export("buildings/furniture/reinforced_chest.glb", "ReinforcedChest", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.30), (1.34, 0.80, 0.60), bevel=0.025, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.69), (1.38, 0.84, 0.22), bevel=0.05, mat_index=0, taper_top=0.84),
        add_bm_box(bm, (-0.52, 0.0, 0.44), (0.10, 0.88, 0.80), bevel=0.01, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 0.44), (0.09, 0.88, 0.80), bevel=0.01, mat_index=1),
        add_bm_box(bm, (0.52, 0.0, 0.44), (0.10, 0.88, 0.80), bevel=0.01, mat_index=1),
        add_bm_box(bm, (0.0, 0.44, 0.56), (0.18, 0.07, 0.20), bevel=0.01, mat_index=2),
    ), [core, iron, brass])
    _export("buildings/furniture/blackmetal_chest.glb", "BlackmetalChest", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.32), (1.44, 0.84, 0.64), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.73), (1.48, 0.88, 0.24), bevel=0.05, mat_index=0, taper_top=0.82),
        add_bm_box(bm, (-0.60, 0.0, 0.46), (0.12, 0.92, 0.84), bevel=0.015, mat_index=1),
        add_bm_box(bm, (-0.20, 0.0, 0.46), (0.09, 0.92, 0.84), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.20, 0.0, 0.46), (0.09, 0.92, 0.84), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.60, 0.0, 0.46), (0.12, 0.92, 0.84), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.0, 0.46, 0.58), (0.22, 0.08, 0.24), bevel=0.015, mat_index=2),
    ), [marble, bm_green, brass])
    _export("buildings/structures/wood_post.glb", "WoodPost", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (0.28, 0.28, 2.0), bevel=0.03, mat_index=0),
    ), [core])
    _export("buildings/structures/wood_beam_h.glb", "WoodBeamH", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.12), (2.0, 0.24, 0.24), bevel=0.025, mat_index=0),
    ), [core])
    _export("buildings/structures/wood_beam_26.glb", "WoodBeam26", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.50), (2.24, 0.24, 0.24), rot_euler=(0.0, -math.radians(26.565), 0.0), bevel=0.025, mat_index=0),
    ), [core])
    _export("buildings/structures/wood_beam_45.glb", "WoodBeam45", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.00), (2.83, 0.24, 0.24), rot_euler=(0.0, -math.radians(45.0), 0.0), bevel=0.025, mat_index=0),
    ), [core])
    _export("buildings/structures/wood_pole_1m.glb", "WoodPole1m", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.50), (0.26, 0.26, 1.0), bevel=0.025, mat_index=0),
    ), [core])
    _export("buildings/structures/wood_pole_4m.glb", "WoodPole4m", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 2.00), (0.28, 0.28, 4.0), bevel=0.03, mat_index=0),
    ), [core])
    _export("buildings/structures/core_wood_beam_h.glb", "CoreWoodBeamH", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.15), 0.15, 0.15, 4.0, segs=8, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=0),
    ), [core])
    _export("buildings/structures/core_wood_beam_26.glb", "CoreWoodBeam26", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.90), 0.15, 0.15, 4.02, segs=8, rot_euler=(0.0, math.pi * 0.5 - math.radians(26.565), 0.0), mat_index=0),
    ), [core])
    _export("buildings/structures/wood_iron_beam_h.glb", "WoodIronBeamH", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.16), (2.0, 0.30, 0.30), bevel=0.025, mat_index=0),
        add_bm_box(bm, (-0.65, 0.0, 0.16), (0.12, 0.34, 0.34), mat_index=1),
        add_bm_box(bm, (0.65, 0.0, 0.16), (0.12, 0.34, 0.34), mat_index=1),
    ), [core, iron])
    _export("buildings/structures/wood_iron_beam_45.glb", "WoodIronBeam45", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.00), (2.83, 0.30, 0.30), rot_euler=(0.0, -math.radians(45.0), 0.0), bevel=0.025, mat_index=0),
        add_bm_box(bm, (-0.60, 0.0, 0.40), (0.12, 0.34, 0.34), rot_euler=(0.0, -math.radians(45.0), 0.0), mat_index=1),
        add_bm_box(bm, (0.60, 0.0, 1.60), (0.12, 0.34, 0.34), rot_euler=(0.0, -math.radians(45.0), 0.0), mat_index=1),
    ), [core, iron])
    _export("buildings/structures/wood_roof.glb", "WoodRoof", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.18), (2.1, 2.1, 0.30), bevel=0.04, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.06), (2.04, 0.20, 0.12), mat_index=1),
    ), [thatch, core])
    _export("buildings/structures/core_wood_pole.glb", "CoreWoodPole", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 2.0), 0.17, 0.15, 4.0, segs=8, mat_index=0),
    ), [core])
    _export("buildings/structures/stone_wall.glb", "StoneWall", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (2.0, 0.60, 2.0), bevel=0.04, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.12), (2.06, 0.66, 0.24), bevel=0.03, mat_index=0),
    ), [stone])
    _export("buildings/structures/wood_iron_beam.glb", "WoodIronBeam", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (0.34, 0.34, 2.0), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.35), (0.38, 0.38, 0.12), mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 1.65), (0.38, 0.38, 0.12), mat_index=1),
    ), [core, iron])
    _export("buildings/structures/black_marble_block.glb", "BlackMarbleBlock", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (2.0, 0.80, 2.0), bevel=0.04, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 1.88), (2.06, 0.86, 0.18), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 0.12), (2.06, 0.86, 0.18), bevel=0.02, mat_index=1),
    ), [marble, brass])

    # Doors (hinged DoorLeaf pivots at exact jamb edges)
    _export_multi("buildings/structures/wood_door.glb", "WoodDoor", [
        ("DoorFrame", (0.0, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (-0.89, 0.0, 1.0), (0.22, 0.24, 2.0), bevel=0.02, mat_index=1),
            add_bm_box(bm, (0.89, 0.0, 1.0), (0.22, 0.24, 2.0), bevel=0.02, mat_index=1),
            add_bm_box(bm, (0.0, 0.0, 1.89), (2.0, 0.24, 0.22), bevel=0.02, mat_index=1),
        )),
        ("DoorLeaf", (-0.78, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (0.78, 0.0, 0.89), (1.52, 0.10, 1.76), bevel=0.015, mat_index=0),
            add_bm_box(bm, (0.78, -0.06, 0.42), (1.44, 0.04, 0.14), mat_index=1),
            add_bm_box(bm, (0.78, -0.06, 1.38), (1.44, 0.04, 0.14), mat_index=1),
            add_bm_box(bm, (0.08, -0.065, 0.42), (0.16, 0.03, 0.08), mat_index=2),
            add_bm_box(bm, (0.08, -0.065, 1.38), (0.16, 0.03, 0.08), mat_index=2),
            add_bm_box(bm, (1.32, -0.085, 0.90), (0.08, 0.06, 0.22), mat_index=2),
            add_bm_box(bm, (1.32, 0.085, 0.90), (0.08, 0.06, 0.22), mat_index=2),
        )),
    ], [wood, core, iron])

    _export_multi("buildings/structures/iron_gate.glb", "IronGate", [
        ("DoorFrame", (0.0, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (-0.89, 0.0, 1.0), (0.22, 0.26, 2.0), bevel=0.02, mat_index=0),
            add_bm_box(bm, (0.89, 0.0, 1.0), (0.22, 0.26, 2.0), bevel=0.02, mat_index=0),
            add_bm_box(bm, (0.0, 0.0, 1.89), (2.0, 0.26, 0.22), bevel=0.02, mat_index=0),
        )),
        ("DoorLeaf", (-0.78, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (0.04, 0.0, 0.89), (0.08, 0.08, 1.76), mat_index=1),
            add_bm_box(bm, (1.52, 0.0, 0.89), (0.08, 0.08, 1.76), mat_index=1),
            add_bm_box(bm, (0.78, 0.0, 0.14), (1.54, 0.09, 0.12), mat_index=1),
            add_bm_box(bm, (0.78, 0.0, 0.90), (1.54, 0.09, 0.12), mat_index=1),
            add_bm_box(bm, (0.78, 0.0, 1.66), (1.54, 0.09, 0.12), mat_index=1),
            add_bm_cyl(bm, (0.30, 0.0, 0.90), 0.032, 0.032, 1.56, segs=6, mat_index=1),
            add_bm_cyl(bm, (0.54, 0.0, 0.90), 0.032, 0.032, 1.56, segs=6, mat_index=1),
            add_bm_cyl(bm, (0.78, 0.0, 0.90), 0.032, 0.032, 1.56, segs=6, mat_index=1),
            add_bm_cyl(bm, (1.02, 0.0, 0.90), 0.032, 0.032, 1.56, segs=6, mat_index=1),
            add_bm_cyl(bm, (1.26, 0.0, 0.90), 0.032, 0.032, 1.56, segs=6, mat_index=1),
            add_bm_box(bm, (1.36, -0.075, 0.90), (0.12, 0.06, 0.14), mat_index=2),
        )),
    ], [stone, iron, brass])

    _export_multi("buildings/structures/darkwood_gate.glb", "DarkwoodGate", [
        ("DoorFrame", (0.0, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (-1.08, 0.0, 1.1), (0.24, 0.28, 2.2), bevel=0.025, mat_index=0),
            add_bm_box(bm, (1.08, 0.0, 1.1), (0.24, 0.28, 2.2), bevel=0.025, mat_index=0),
            add_bm_box(bm, (0.0, 0.0, 2.08), (2.4, 0.30, 0.24), bevel=0.025, mat_index=0),
            add_bm_box(bm, (0.0, 0.0, 2.18), (1.3, 0.32, 0.12), mat_index=1),
        )),
        ("DoorLeaf_L", (-0.96, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (0.47, 0.0, 0.98), (0.92, 0.12, 1.94), bevel=0.015, mat_index=0),
            add_bm_box(bm, (0.47, -0.07, 0.45), (0.86, 0.04, 0.12), mat_index=1),
            add_bm_box(bm, (0.47, -0.07, 1.50), (0.86, 0.04, 0.12), mat_index=1),
            add_bm_box(bm, (0.80, -0.095, 0.98), (0.08, 0.06, 0.24), mat_index=1),
        )),
        ("DoorLeaf_R", (0.96, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (-0.47, 0.0, 0.98), (0.92, 0.12, 1.94), bevel=0.015, mat_index=0),
            add_bm_box(bm, (-0.47, -0.07, 0.45), (0.86, 0.04, 0.12), mat_index=1),
            add_bm_box(bm, (-0.47, -0.07, 1.50), (0.86, 0.04, 0.12), mat_index=1),
            add_bm_box(bm, (-0.80, -0.095, 0.98), (0.08, 0.06, 0.24), mat_index=1),
        )),
    ], [core, brass])

    # Windows (framed cutouts / crystal glass pane)
    _export("buildings/structures/wood_window.glb", "WoodWindow", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.42), (2.0, 0.20, 0.84), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 1.82), (2.0, 0.20, 0.36), bevel=0.02, mat_index=0),
        add_bm_box(bm, (-0.74, 0.0, 1.24), (0.52, 0.20, 0.84), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.74, 0.0, 1.24), (0.52, 0.20, 0.84), bevel=0.02, mat_index=0),
        # Sill, lintel & open shutters
        add_bm_box(bm, (0.0, 0.0, 0.84), (1.16, 0.30, 0.10), bevel=0.015, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 1.64), (1.16, 0.28, 0.10), bevel=0.015, mat_index=1),
        add_bm_box(bm, (-0.72, -0.14, 1.24), (0.36, 0.06, 0.78), bevel=0.01, mat_index=1),
        add_bm_box(bm, (0.72, -0.14, 1.24), (0.36, 0.06, 0.78), bevel=0.01, mat_index=1),
    ), [wood, core])

    _export_multi("buildings/structures/glass_window.glb", "GlassWindow", [
        ("GlassWindow", (0.0, 0.0, 0.0), lambda bm: (
            add_bm_box(bm, (0.0, 0.0, 0.36), (2.0, 0.20, 0.72), bevel=0.02, mat_index=0),
            add_bm_box(bm, (0.0, 0.0, 1.84), (2.0, 0.20, 0.32), bevel=0.02, mat_index=0),
            add_bm_box(bm, (-0.80, 0.0, 1.20), (0.40, 0.20, 0.96), bevel=0.02, mat_index=0),
            add_bm_box(bm, (0.80, 0.0, 1.20), (0.40, 0.20, 0.96), bevel=0.02, mat_index=0),
            add_bm_box(bm, (0.0, 0.0, 1.20), (0.08, 0.12, 0.96), mat_index=1),
            add_bm_box(bm, (0.0, 0.0, 1.20), (1.20, 0.12, 0.08), mat_index=1),
            add_bm_box(bm, (0.0, 0.0, 0.72), (1.30, 0.28, 0.08), mat_index=1),
            add_bm_box(bm, (0.0, 0.0, 1.68), (1.30, 0.28, 0.08), mat_index=1),
            # Translucent crystal pane
            add_bm_box(bm, (0.0, 0.0, 1.20), (1.16, 0.04, 0.92), mat_index=2),
        )),
    ], [wood, core], extra_mats=[lambda: _make_glass_material("CrystalGlass")])

    _export("buildings/structures/stone_arch_window.glb", "StoneArchWindow", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.38), (2.0, 0.60, 0.76), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 1.84), (2.0, 0.60, 0.32), bevel=0.03, mat_index=0),
        add_bm_box(bm, (-0.74, 0.0, 1.22), (0.52, 0.60, 0.92), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.74, 0.0, 1.22), (0.52, 0.60, 0.92), bevel=0.03, mat_index=0),
        # Stepped arch shoulders + iron window bars
        add_bm_box(bm, (-0.38, 0.0, 1.58), (0.24, 0.56, 0.24), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.38, 0.0, 1.58), (0.24, 0.56, 0.24), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.78), (1.10, 0.64, 0.08), mat_index=0),
        add_bm_cyl(bm, (-0.22, 0.0, 1.22), 0.03, 0.03, 0.88, segs=6, mat_index=1),
        add_bm_cyl(bm, (0.22, 0.0, 1.22), 0.03, 0.03, 0.88, segs=6, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 1.20), (1.02, 0.05, 0.05), mat_index=1),
    ), [stone, iron])

    # Rug
    _export("buildings/furniture/deer_rug.glb", "DeerRug", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.03), (1.45, 1.15, 0.05), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, 0.56, 0.035), (0.42, 0.36, 0.05), bevel=0.02, mat_index=0),
        add_bm_box(bm, (-0.70, 0.42, 0.03), (0.32, 0.24, 0.04), mat_index=0),
        add_bm_box(bm, (0.70, 0.42, 0.03), (0.32, 0.24, 0.04), mat_index=0),
        add_bm_box(bm, (-0.70, -0.42, 0.03), (0.32, 0.24, 0.04), mat_index=0),
        add_bm_box(bm, (0.70, -0.42, 0.03), (0.32, 0.24, 0.04), mat_index=0),
    ), [hide])

    # 6 Station Upgrades
    _export("buildings/upgrades/chopping_block.glb", "ChoppingBlock", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.34), 0.36, 0.32, 0.68, segs=8, mat_index=0),
        add_bm_box(bm, (0.04, 0.0, 0.72), (0.04, 0.20, 0.16), rot_euler=(0.0, 0.25, 0.0), mat_index=1),
        add_bm_cyl(bm, (0.14, 0.0, 0.86), 0.025, 0.025, 0.48, segs=6, rot_euler=(0.0, 0.55, 0.0), mat_index=2),
    ), [core, iron, wood])
    _export("buildings/upgrades/tanning_rack.glb", "TanningRack", lambda bm: (
        add_bm_cyl(bm, (-0.42, 0.0, 0.48), 0.04, 0.035, 0.98, segs=6, rot_euler=(0.2, 0.0, 0.0), mat_index=0),
        add_bm_cyl(bm, (0.42, 0.0, 0.48), 0.04, 0.035, 0.98, segs=6, rot_euler=(0.2, 0.0, 0.0), mat_index=0),
        add_bm_cyl(bm, (0.0, 0.06, 0.86), 0.04, 0.04, 0.98, segs=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=0),
        add_bm_box(bm, (0.0, 0.06, 0.48), (0.72, 0.05, 0.62), bevel=0.015, mat_index=1),
    ), [wood, hide])
    _export("buildings/upgrades/forge_cooler.glb", "ForgeCooler", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.34), (0.92, 0.64, 0.64), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.64), (0.78, 0.50, 0.08), mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 0.24), (0.96, 0.68, 0.08), mat_index=2),
    ), [wood, water, iron])
    _export("buildings/upgrades/smiths_anvil.glb", "SmithsAnvil", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.26), 0.32, 0.30, 0.52, segs=8, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.66), (0.68, 0.28, 0.26), bevel=0.025, mat_index=1),
        add_bm_cyl(bm, (0.44, 0.0, 0.68), 0.12, 0.02, 0.32, segs=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=1),
    ), [core, iron])
    _export("buildings/upgrades/black_forge_cooler.glb", "BlackForgeCooler", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.36), (0.92, 0.66, 0.68), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.68), (0.76, 0.50, 0.08), mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 0.36), (0.96, 0.70, 0.08), mat_index=2),
    ), [marble, violet, brass])
    _export("buildings/upgrades/spice_rack.glb", "SpiceRack", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.52), (0.92, 0.24, 0.08), mat_index=0),
        add_bm_cyl(bm, (-0.28, 0.0, 0.34), 0.09, 0.05, 0.28, segs=6, mat_index=1),
        add_bm_cyl(bm, (0.0, 0.0, 0.32), 0.09, 0.05, 0.30, segs=6, mat_index=2),
        add_bm_cyl(bm, (0.28, 0.0, 0.34), 0.09, 0.05, 0.28, segs=6, mat_index=1),
    ), [wood, herb, brass])


if __name__ == "__main__":
    build_all()
