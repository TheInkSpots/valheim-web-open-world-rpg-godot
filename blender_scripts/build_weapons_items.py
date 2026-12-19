"""Build remaining weapons, tools, staves, shields, armor, saddle, loot bag & 8 boss trophies."""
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


def _export_weapon(name, build_fn, mats_spec):
    reset_scene()
    mats = [make_material(f"{name}_{i}", *spec) for i, spec in enumerate(mats_spec)]
    obj = new_mesh_obj(name)
    bm = bmesh.new()
    build_fn(bm)
    finalize_bmesh(obj, bm, mats)
    export_glb(f"weapons/{name}.glb", [obj])


def _export_item(subdir, name, build_fn, mats_spec):
    reset_scene()
    mats = [make_material(f"{name}_{i}", *spec) for i, spec in enumerate(mats_spec)]
    obj = new_mesh_obj(name)
    bm = bmesh.new()
    build_fn(bm)
    finalize_bmesh(obj, bm, mats)
    export_glb(f"items/{subdir}/{name}.glb", [obj])


def _sword(bm, blade_len=0.78, w=0.09):
    add_bm_cyl(bm, (0.0, 0.0, 0.0), 0.025, 0.025, 0.22, segs=6, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 0.12), (0.24, 0.04, 0.04), bevel=0.008, mat_index=2)
    add_bm_box(bm, (0.0, 0.0, 0.12 + blade_len * 0.5), (w, 0.024, blade_len), bevel=0.008, taper_top=0.18, mat_index=1)
    add_bm_box(bm, (0.0, 0.0, -0.12), (0.06, 0.06, 0.06), bevel=0.015, mat_index=2)


def _bow(bm, span=1.18):
    add_bm_box(bm, (0.0, 0.0, 0.0), (0.05, 0.05, 0.20), bevel=0.01, mat_index=1)
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (0.0, -0.08, sgn * span * 0.26), 0.028, 0.018, span * 0.44, segs=6, rot_euler=(sgn * 0.34, 0.0, 0.0), mat_index=0)
    add_bm_cyl(bm, (0.0, -0.18, 0.0), 0.008, 0.008, span * 0.88, segs=4, mat_index=2)


def _staff(bm, orb_z=1.15, skull=False):
    add_bm_cyl(bm, (0.0, 0.0, 0.46), 0.032, 0.028, 1.24, segs=6, mat_index=0)
    if skull:
        add_bm_box(bm, (0.0, 0.0, orb_z), (0.18, 0.18, 0.20), bevel=0.04, mat_index=1)
        add_bm_box(bm, (0.0, 0.09, orb_z + 0.02), (0.11, 0.03, 0.045), mat_index=2)
    else:
        add_bm_box(bm, (0.0, 0.0, orb_z), (0.20, 0.20, 0.24), bevel=0.05, mat_index=2)
        add_bm_cyl(bm, (0.0, 0.0, orb_z - 0.10), 0.08, 0.11, 0.10, segs=6, mat_index=1)


def _shield(bm, radius=0.38):
    add_bm_cyl(bm, (0.0, 0.0, 0.0), radius, radius, 0.05, segs=10, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=0)
    add_bm_cyl(bm, (0.0, 0.02, 0.0), radius * 0.28, radius * 0.16, 0.08, segs=8, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=1)
    add_bm_cyl(bm, (0.0, 0.01, 0.0), radius * 1.03, radius * 1.03, 0.03, segs=10, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=2)


def build_all():
    wood = ((118, 82, 48), 0.88, 0.0, None, 1.0, "wood", 128, 301)
    flint = ((196, 198, 204), 0.65, 0.1, None, 1.0, "stone", 128, 302)
    bronze = ((188, 134, 62), 0.42, 0.85, None, 1.0, "noise", 128, 303)
    iron = ((108, 114, 124), 0.48, 0.82, None, 1.0, "noise", 128, 304)
    silver = ((216, 226, 238), 0.28, 0.90, None, 1.0, "noise", 128, 305)
    blackm = ((58, 92, 68), 0.36, 0.88, (54, 152, 86), 0.6, "noise", 128, 306)
    leather = ((114, 72, 44), 0.86, 0.0, None, 1.0, "fur", 128, 307)
    bone = ((214, 204, 182), 0.68, 0.0, None, 1.0, "bone", 128, 308)
    ember = ((255, 118, 36), 0.2, 0.0, (255, 118, 36), 2.4, "noise", 128, 309)
    frost = ((126, 224, 255), 0.2, 0.0, (126, 224, 255), 2.4, "noise", 128, 310)
    blood = ((238, 62, 118), 0.2, 0.0, (238, 62, 118), 2.4, "noise", 128, 311)
    necro = ((168, 86, 248), 0.2, 0.0, (168, 86, 248), 2.4, "noise", 128, 312)

    # Tools & Melee
    _export_weapon("hammer", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.14), 0.028, 0.028, 0.44, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.36), (0.14, 0.26, 0.14), bevel=0.02, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.36), (0.15, 0.06, 0.15), mat_index=1),
    ), [wood, leather])
    _export_weapon("club", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.28), 0.032, 0.072, 0.68, segs=7, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.56), (0.14, 0.14, 0.14), bevel=0.03, mat_index=1),
    ), [wood, leather])
    _export_weapon("flint_spear", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.55), 0.022, 0.022, 1.55, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 1.42), (0.08, 0.03, 0.26), bevel=0.008, taper_top=0.12, mat_index=1),
    ), [wood, flint])
    _export_weapon("flint_knife", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.0), 0.022, 0.022, 0.14, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.18), (0.06, 0.022, 0.24), bevel=0.006, taper_top=0.15, mat_index=1),
    ), [wood, flint])
    _export_weapon("butcher_knife", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.0), 0.024, 0.024, 0.14, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.02, 0.22), (0.11, 0.022, 0.30), bevel=0.006, mat_index=1),
    ), [wood, iron])
    _export_weapon("antler_pickaxe", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.26), 0.028, 0.028, 0.82, segs=6, mat_index=0),
        add_bm_cyl(bm, (0.0, 0.12, 0.62), 0.032, 0.010, 0.42, segs=6, rot_euler=(1.35, 0.0, 0.0), mat_index=1),
        add_bm_cyl(bm, (0.0, -0.10, 0.62), 0.028, 0.014, 0.28, segs=6, rot_euler=(-1.35, 0.0, 0.0), mat_index=1),
    ), [wood, bone])
    _export_weapon("bronze_sword", lambda bm: _sword(bm, 0.78, 0.09), [leather, bronze, bronze])
    _export_weapon("bronze_axe", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.24), 0.028, 0.028, 0.78, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.12, 0.56), (0.04, 0.24, 0.20), bevel=0.008, mat_index=1),
    ), [wood, bronze])
    _export_weapon("bronze_atgeir", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.62), 0.028, 0.028, 1.78, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.08, 1.56), (0.04, 0.18, 0.42), bevel=0.008, taper_top=0.25, mat_index=1),
    ), [wood, bronze])
    _export_weapon("iron_mace", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.20), 0.026, 0.026, 0.62, segs=6, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.50), (0.18, 0.18, 0.20), bevel=0.03, mat_index=1),
    ), [wood, iron])
    _export_weapon("silver_sword", lambda bm: _sword(bm, 0.84, 0.09), [leather, silver, frost])
    _export_weapon("blackmetal_sword", lambda bm: _sword(bm, 0.86, 0.10), [leather, blackm, iron])

    # Bows & Staves
    _export_weapon("crude_bow", lambda bm: _bow(bm, 1.12), [wood, leather, bone])
    _export_weapon("finewood_bow", lambda bm: _bow(bm, 1.24), [bronze, leather, bone])
    _export_weapon("arbalest", lambda bm: (
        add_bm_box(bm, (0.0, 0.18, 0.0), (0.08, 0.82, 0.08), bevel=0.015, mat_index=0),
        add_bm_box(bm, (0.0, 0.50, 0.02), (0.88, 0.06, 0.06), bevel=0.01, mat_index=1),
        add_bm_box(bm, (0.0, 0.18, 0.06), (0.03, 0.52, 0.03), mat_index=2),
    ), [wood, iron, bone])
    _export_weapon("staff_of_embers", lambda bm: _staff(bm, 1.14, False), [wood, iron, ember])
    _export_weapon("staff_of_frost", lambda bm: _staff(bm, 1.14, False), [wood, silver, frost])
    _export_weapon("staff_of_protection", lambda bm: _staff(bm, 1.14, False), [bone, iron, blood])
    _export_weapon("dead_raiser", lambda bm: _staff(bm, 1.14, True), [wood, bone, necro])

    # Shields
    _export_weapon("bronze_buckler", lambda bm: _shield(bm, 0.28), [bronze, wood, iron])
    _export_weapon("iron_buckler", lambda bm: _shield(bm, 0.34), [iron, silver, leather])
    _export_weapon("silver_shield", lambda bm: _shield(bm, 0.44), [silver, frost, iron])

    # Armor & Key/Loot Props
    _export_item("armor", "rag_tunic", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.32), (0.48, 0.28, 0.54), bevel=0.05, mat_index=0),
    ), [((158, 134, 102), 0.94, 0.0, None, 1.0, "fur", 128, 320)])
    _export_item("armor", "leather_tunic", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.32), (0.50, 0.30, 0.56), bevel=0.05, mat_index=0),
        add_bm_box(bm, (0.0, 0.0, 0.14), (0.52, 0.32, 0.08), mat_index=1),
    ), [leather, bronze])
    _export_item("armor", "bronze_cuirass", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.34), (0.54, 0.32, 0.56), bevel=0.05, mat_index=0),
        add_bm_box(bm, (-0.34, 0.0, 0.52), (0.20, 0.24, 0.18), bevel=0.04, mat_index=0),
        add_bm_box(bm, (0.34, 0.0, 0.52), (0.20, 0.24, 0.18), bevel=0.04, mat_index=0),
    ), [bronze])
    _export_item("armor", "wolf_fur_cape", lambda bm: (
        add_bm_box(bm, (0.0, -0.04, 0.45), (0.62, 0.36, 0.18), bevel=0.05, mat_index=0),
        add_bm_box(bm, (0.0, -0.14, 0.16), (0.52, 0.08, 0.62), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, 0.14, 0.46), (0.14, 0.08, 0.12), bevel=0.02, mat_index=1),
    ), [((176, 182, 194), 0.92, 0.0, None, 1.0, "fur", 128, 321), silver])
    _export_item("keys", "lox_saddle", lambda bm: (
        add_bm_box(bm, (0.0, 0.0, 0.14), (0.96, 0.88, 0.16), bevel=0.05, mat_index=0),
        add_bm_box(bm, (0.0, 0.34, 0.28), (0.68, 0.14, 0.20), bevel=0.03, mat_index=0),
        add_bm_box(bm, (0.0, -0.34, 0.28), (0.72, 0.14, 0.18), bevel=0.03, mat_index=1),
    ), [leather, bronze])
    _export_item("materials", "loot_bag", lambda bm: (
        add_bm_cyl(bm, (0.0, 0.0, 0.16), 0.18, 0.12, 0.28, segs=8, mat_index=0),
        add_bm_cyl(bm, (0.0, 0.0, 0.31), 0.06, 0.10, 0.10, segs=7, mat_index=0),
        add_bm_cyl(bm, (0.0, 0.0, 0.27), 0.08, 0.08, 0.04, segs=8, mat_index=1),
    ), [((148, 114, 72), 0.92, 0.0, None, 1.0, "fur", 128, 322), bronze])

    # 8 Boss Trophies (rear mount pivot at origin)
    trophy_defs = [
        ("trophy_eikthyr", (52, 42, 46), (228, 62, 52)),
        ("trophy_elder", (82, 58, 38), (82, 232, 72)),
        ("trophy_bonemass", (96, 152, 56), (134, 242, 72)),
        ("trophy_moder", (204, 224, 244), (112, 220, 255)),
        ("trophy_yagluth", (208, 198, 176), (168, 72, 242)),
        ("trophy_queen", (198, 152, 54), (255, 198, 72)),
        ("trophy_fader", (46, 38, 36), (255, 98, 36)),
        ("trophy_frost_sovereign", (134, 198, 236), (108, 228, 255)),
    ]
    for tid, brgb, grgb in trophy_defs:
        _export_item("trophies", tid, lambda bm: (
            add_bm_cyl(bm, (0.0, 0.04, 0.0), 0.32, 0.30, 0.08, segs=8, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=0),
            add_bm_box(bm, (0.0, 0.24, 0.0), (0.34, 0.36, 0.34), bevel=0.06, mat_index=1),
            add_bm_cyl(bm, (-0.18, 0.22, 0.22), 0.04, 0.01, 0.30, segs=5, rot_euler=(-0.2, -0.5, 0.0), mat_index=2),
            add_bm_cyl(bm, (0.18, 0.22, 0.22), 0.04, 0.01, 0.30, segs=5, rot_euler=(-0.2, 0.5, 0.0), mat_index=2),
        ), [wood, (brgb, 0.72, 0.2, None, 1.0, "stone", 128, 330), (grgb, 0.2, 0.0, grgb, 2.2, "noise", 128, 331)])


if __name__ == "__main__":
    build_all()
