"""Build remaining biome trees, bushes, rocks, ores & monuments."""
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
    sw_bark = ((68, 56, 44), 0.94, 0.0, None, 1.0, "wood", 128, 501)
    sw_moss = ((62, 86, 48), 0.92, 0.0, None, 1.0, "noise", 128, 502)
    birch_b = ((226, 222, 214), 0.82, 0.0, None, 1.0, "wood", 128, 503)
    birch_l = ((216, 174, 54), 0.88, 0.0, None, 1.0, "noise", 128, 504)
    ygg_b = ((132, 108, 152), 0.80, 0.0, None, 1.0, "wood", 128, 505)
    ygg_g = ((246, 206, 92), 0.28, 0.0, (246, 206, 92), 1.6, "noise", 128, 506)
    ash_b = ((44, 38, 36), 0.94, 0.0, None, 1.0, "wood", 128, 507)
    ember = ((248, 92, 34), 0.22, 0.0, (248, 92, 34), 2.0, "noise", 128, 508)
    bush_g = ((52, 112, 46), 0.90, 0.0, None, 1.0, "noise", 128, 509)
    berry_r = ((218, 42, 54), 0.42, 0.0, None, 1.0, "noise", 128, 510)
    flax_c = ((134, 178, 232), 0.65, 0.0, None, 1.0, "noise", 128, 511)
    barley_c = ((228, 188, 72), 0.82, 0.0, None, 1.0, "noise", 128, 512)
    sap_g = ((74, 224, 98), 0.25, 0.0, (74, 224, 98), 1.8, "noise", 128, 513)
    bone = ((218, 208, 184), 0.72, 0.0, None, 1.0, "bone", 128, 514)
    violet = ((168, 86, 242), 0.25, 0.0, (168, 86, 242), 1.8, "noise", 128, 515)
    ice = ((136, 214, 250), 0.22, 0.0, (108, 204, 248), 1.2, "stone", 128, 516)
    stone = ((108, 112, 118), 0.90, 0.0, None, 1.0, "stone", 128, 517)
    rune_r = ((242, 68, 42), 0.20, 0.0, (242, 68, 42), 2.0, "noise", 128, 518)
    wood = ((118, 82, 48), 0.88, 0.0, None, 1.0, "wood", 128, 519)

    # Extra Trees
    _export("world/trees/ancient_tree.glb", "AncientTree", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 2.5), 0.56, 0.30, 5.2, segs=7, rot_euler=(0.12, 0.08, 0.0), mat_index=0),
        add_bm_cyl(bm, (0.5, 0.2, 4.9), 1.75, 0.45, 1.8, segs=7, mat_index=1),
        add_bm_cyl(bm, (-0.5, -0.2, 4.2), 1.15, 0.20, 1.6, segs=6, mat_index=1),
    ), [sw_bark, sw_moss])
    _export("world/trees/birch_tree.glb", "BirchTree", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 2.6), 0.32, 0.18, 5.2, segs=7, mat_index=0),
        add_bm_cyl(bm, (0.0, 0.0, 5.6), 1.65, 0.35, 2.6, segs=7, mat_index=1),
        add_bm_cyl(bm, (0.65, 0.2, 5.0), 0.95, 0.20, 1.6, segs=6, mat_index=1),
    ), [birch_b, birch_l])
    _export("world/trees/yggdrasil_shoot.glb", "YggdrasilShoot", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 2.8), 0.38, 0.18, 5.6, segs=7, rot_euler=(0.06, -0.05, 0.0), mat_index=0),
        add_bm_cyl(bm, (0.0, 0.0, 5.8), 1.55, 0.25, 2.0, segs=7, mat_index=1),
    ), [ygg_b, ygg_g])
    _export("world/trees/ashwood_tree.glb", "AshwoodTree", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 2.4), 0.42, 0.16, 5.0, segs=7, rot_euler=(-0.10, 0.12, 0.0), mat_index=0),
        add_bm_cyl(bm, (0.55, 0.2, 4.4), 0.14, 0.04, 1.9, segs=6, rot_euler=(0.5, 0.65, 0.0), mat_index=0),
        add_bm_cyl(bm, (-0.52, -0.2, 4.0), 0.12, 0.04, 1.6, segs=6, rot_euler=(-0.45, -0.6, 0.0), mat_index=1),
    ), [ash_b, ember])

    # Bushes & Crops
    _export("world/bushes/berry_bush.glb", "BerryBush", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.46), 0.68, 0.46, 0.86, segs=8, mat_index=0),
        add_bm_box(bm, (0.48, 0.28, 0.60), (0.18, 0.18, 0.18), bevel=0.05, mat_index=1),
        add_bm_box(bm, (-0.42, 0.36, 0.56), (0.18, 0.18, 0.18), bevel=0.05, mat_index=1),
        add_bm_box(bm, (0.12, -0.52, 0.62), (0.18, 0.18, 0.18), bevel=0.05, mat_index=1),
    ), [bush_g, berry_r])
    _export("world/bushes/ancient_sapling.glb", "AncientSapling", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.34), 0.42, 0.18, 0.68, segs=7, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.72), (0.34, 0.34, 0.36), bevel=0.08, mat_index=1),
    ), [sw_bark, sap_g])
    _export("world/bushes/flax_patch.glb", "FlaxPatch", lambda bm: (
        [add_bm_cyl(bm, (dx, dy, 0.55), 0.04, 0.03, 1.1, segs=5, mat_index=0) for dx, dy in ((-0.26, 0.1), (0.24, -0.14), (0.0, 0.22))],
        [add_bm_box(bm, (dx, dy, 1.08), (0.16, 0.16, 0.14), bevel=0.03, mat_index=1) for dx, dy in ((-0.26, 0.1), (0.24, -0.14), (0.0, 0.22))],
    ), [bush_g, flax_c])
    _export("world/bushes/barley_patch.glb", "BarleyPatch", lambda bm: (
        [add_bm_cyl(bm, (dx, dy, 0.52), 0.04, 0.03, 1.05, segs=5, mat_index=0) for dx, dy in ((-0.24, 0.14), (0.24, -0.14), (0.0, 0.22), (-0.08, -0.22))],
        [add_bm_cyl(bm, (dx, dy, 0.98), 0.07, 0.02, 0.32, segs=5, mat_index=0) for dx, dy in ((-0.24, 0.14), (0.24, -0.14), (0.0, 0.22), (-0.08, -0.22))],
    ), [barley_c])

    # Special Rocks & Ores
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

    # Monuments & Utilities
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
