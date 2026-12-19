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
    _export("buildings/structures/wood_wall.glb", "WoodWall", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (2.0, 0.20, 2.0), bevel=0.02, mat_index=0),
        add_bm_box(bm, (-0.90, 0.0, 1.0), (0.18, 0.24, 2.0), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.90, 0.0, 1.0), (0.18, 0.24, 2.0), bevel=0.02, mat_index=1),
        add_bm_box(bm, (0.0, 0.0, 1.92), (2.0, 0.24, 0.16), bevel=0.02, mat_index=1),
    ), [wood, core])
    _export("buildings/structures/wood_post.glb", "WoodPost", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 1.0), (0.28, 0.28, 2.0), bevel=0.03, mat_index=0),
    ), [core])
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
