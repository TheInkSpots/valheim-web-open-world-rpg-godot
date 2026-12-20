"""Build sculpted low-poly Valheim creatures & summoned skeleton minion rigs.

Exports:
- assets/models/creatures/skeleton_minion.glb
- assets/models/creatures/boar.glb
- assets/models/creatures/wolf.glb
- assets/models/creatures/lox.glb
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
    make_pbr_material,
    new_mesh_obj,
    add_bm_box,
    add_bm_cyl,
    finalize_bmesh,
    create_armature,
    attach_mesh_to_armature,
    add_action,
    key_bone_rot,
    export_glb,
)
from build_characters import humanoid_bones_def, add_humanoid_animations


def quadruped_bones_def(scale=1.0, height=0.58, length=1.05):
    s = scale
    hl = length * 0.5 * s
    z = height * s
    return [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.15 * s)),
        ("Pelvis", "Root", (0.0, -hl, z), (0.0, -hl * 0.3, z)),
        ("Spine", "Pelvis", (0.0, -hl * 0.3, z + 0.04 * s), (0.0, hl * 0.4, z + 0.05 * s)),
        ("Chest", "Spine", (0.0, hl * 0.4, z + 0.05 * s), (0.0, hl, z + 0.04 * s)),
        ("Neck", "Chest", (0.0, hl, z + 0.10 * s), (0.0, hl + 0.22 * s, z + 0.16 * s)),
        ("Head", "Neck", (0.0, hl + 0.22 * s, z + 0.16 * s), (0.0, hl + 0.46 * s, z + 0.14 * s)),
        ("Jaw", "Head", (0.0, hl + 0.30 * s, z + 0.05 * s), (0.0, hl + 0.50 * s, z + 0.02 * s)),
        ("Tail", "Pelvis", (0.0, -hl, z + 0.06 * s), (0.0, -hl - 0.32 * s, z + 0.02 * s)),
        ("Hip.FL", "Chest", (-0.22 * s, hl * 0.78, z * 0.85), (-0.22 * s, hl * 0.78, z * 0.55)),
        ("Upper.FL", "Hip.FL", (-0.22 * s, hl * 0.78, z * 0.55), (-0.22 * s, hl * 0.78, 0.18 * s)),
        ("Foot.FL", "Upper.FL", (-0.22 * s, hl * 0.78, 0.18 * s), (-0.22 * s, hl * 0.86, 0.02 * s)),
        ("Hip.FR", "Chest", (0.22 * s, hl * 0.78, z * 0.85), (0.22 * s, hl * 0.78, z * 0.55)),
        ("Upper.FR", "Hip.FR", (0.22 * s, hl * 0.78, z * 0.55), (0.22 * s, hl * 0.78, 0.18 * s)),
        ("Foot.FR", "Upper.FR", (0.22 * s, hl * 0.78, 0.18 * s), (0.22 * s, hl * 0.86, 0.02 * s)),
        ("Hip.BL", "Pelvis", (-0.22 * s, -hl * 0.78, z * 0.85), (-0.22 * s, -hl * 0.78, z * 0.55)),
        ("Upper.BL", "Hip.BL", (-0.22 * s, -hl * 0.78, z * 0.55), (-0.22 * s, -hl * 0.78, 0.18 * s)),
        ("Foot.BL", "Upper.BL", (-0.22 * s, -hl * 0.78, 0.18 * s), (-0.22 * s, -hl * 0.70, 0.02 * s)),
        ("Hip.BR", "Pelvis", (0.22 * s, -hl * 0.78, z * 0.85), (0.22 * s, -hl * 0.78, z * 0.55)),
        ("Upper.BR", "Hip.BR", (0.22 * s, -hl * 0.78, z * 0.55), (0.22 * s, -hl * 0.78, 0.18 * s)),
        ("Foot.BR", "Upper.BR", (0.22 * s, -hl * 0.78, 0.18 * s), (0.22 * s, -hl * 0.70, 0.02 * s)),
    ]


def add_quadruped_animations(arm_obj):
    def idle(pb, _act):
        key_bone_rot(pb["Head"], 1, 0.0)
        key_bone_rot(pb["Head"], 18, -0.10)
        key_bone_rot(pb["Head"], 36, 0.0)
        key_bone_rot(pb["Tail"], 1, 0.0, 0.0, -0.18)
        key_bone_rot(pb["Tail"], 18, 0.0, 0.0, 0.18)
        key_bone_rot(pb["Tail"], 36, 0.0, 0.0, -0.18)

    def make_trot(f_end, amp):
        def fn(pb, _act):
            q1, q2, q3 = f_end // 4, f_end // 2, (f_end * 3) // 4
            for f in (1, q2, f_end):
                for bn in ("Hip.FL", "Hip.FR", "Hip.BL", "Hip.BR"):
                    key_bone_rot(pb[bn], f, 0.0)
            key_bone_rot(pb["Hip.FL"], q1, amp)
            key_bone_rot(pb["Hip.BR"], q1, amp)
            key_bone_rot(pb["Hip.FR"], q1, -amp)
            key_bone_rot(pb["Hip.BL"], q1, -amp)
            key_bone_rot(pb["Hip.FL"], q3, -amp)
            key_bone_rot(pb["Hip.BR"], q3, -amp)
            key_bone_rot(pb["Hip.FR"], q3, amp)
            key_bone_rot(pb["Hip.BL"], q3, amp)
            key_bone_rot(pb["Tail"], 1, 0.0, 0.0, -0.25)
            key_bone_rot(pb["Tail"], q2, 0.0, 0.0, 0.25)
            key_bone_rot(pb["Tail"], f_end, 0.0, 0.0, -0.25)
        return fn

    add_action(arm_obj, "Idle", 36, idle)
    add_action(arm_obj, "Walk", 24, make_trot(24, 0.35))
    add_action(arm_obj, "Run", 14, make_trot(14, 0.68))
    add_action(arm_obj, "Sprint", 10, make_trot(10, 0.88))

    def attack(pb, _act):
        key_bone_rot(pb["Head"], 1, 0.0)
        key_bone_rot(pb["Head"], 4, 0.25)
        key_bone_rot(pb["Head"], 7, -0.62)
        key_bone_rot(pb["Head"], 12, 0.0)
        key_bone_rot(pb["Spine"], 7, -0.18)
        key_bone_rot(pb["Spine"], 12, 0.0)
    add_action(arm_obj, "Attack_1", 12, attack)

    def hit(pb, _act):
        key_bone_rot(pb["Spine"], 1, 0.0)
        key_bone_rot(pb["Spine"], 4, 0.35)
        key_bone_rot(pb["Spine"], 10, 0.0)
    add_action(arm_obj, "Hit_Stagger", 10, hit)

    def death(pb, _act):
        key_bone_rot(pb["Pelvis"], 1, 0.0, 0.0, 0.0)
        key_bone_rot(pb["Pelvis"], 10, 0.0, 0.85, 0.0)
        key_bone_rot(pb["Pelvis"], 20, 0.0, 1.52, 0.0)
    add_action(arm_obj, "Death", 20, death)


def build_skeleton_minion(do_reset=True):
    if do_reset:
        reset_scene()
    bones = humanoid_bones_def()
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_bone = make_pbr_material("sk_bone", (214, 206, 186), roughness=0.72, pattern="bone", size=128, seed=31)
    m_eye = make_pbr_material("sk_eye", (82, 232, 255), roughness=0.2, emission_rgb=(82, 232, 255), emission_strength=2.2, size=64, seed=32)
    m_dark = make_pbr_material("sk_dark", (56, 52, 48), roughness=0.9, size=64, seed=33)

    arm = create_armature("Skeleton_Rig", bones)
    obj = new_mesh_obj("Skeleton_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()

    # Pelvis, spine column & ribcage
    add_bm_box(bm, (0.0, 0.0, 0.90), (0.34, 0.20, 0.16), bevel=0.025, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    add_bm_cyl(bm, (0.0, -0.04, 1.15), 0.045, 0.045, 0.42, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    for rz in (1.22, 1.32, 1.42):
        add_bm_box(bm, (0.0, 0.02, rz), (0.38, 0.24, 0.055), bevel=0.012, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    # Skull + jaw + glowing eye sockets
    add_bm_box(bm, (0.0, 0.01, 1.70), (0.28, 0.30, 0.28), bevel=0.055, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 0.09, 1.56), (0.18, 0.16, 0.09), bevel=0.02, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 0.155, 1.70), (0.22, 0.03, 0.09), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.065, 0.168, 1.70), (0.055, 0.02, 0.045), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])

    # Thin limb bones
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        add_bm_cyl(bm, (sgn * 0.33, 0.0, 1.26), 0.042, 0.048, 0.30, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperArm.{side}"])
        add_bm_cyl(bm, (sgn * 0.40, 0.02, 0.99), 0.036, 0.042, 0.28, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"LowerArm.{side}"])
        add_bm_box(bm, (sgn * 0.43, 0.06, 0.80), (0.08, 0.09, 0.10), bevel=0.015, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Hand.{side}"])
        add_bm_cyl(bm, (sgn * 0.14, 0.0, 0.66), 0.048, 0.055, 0.42, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperLeg.{side}"])
        add_bm_cyl(bm, (sgn * 0.15, -0.01, 0.30), 0.042, 0.048, 0.38, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"LowerLeg.{side}"])
        add_bm_box(bm, (sgn * 0.15, 0.04, 0.05), (0.10, 0.22, 0.08), bevel=0.015, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Foot.{side}"])

    finalize_bmesh(obj, bm, [m_bone, m_eye, m_dark], smooth=False)
    add_humanoid_animations(arm)
    export_glb("creatures/skeleton_minion.glb", [arm, obj])


def build_boar(do_reset=True):
    if do_reset:
        reset_scene()
    bones = quadruped_bones_def(1.0, 0.56, 1.05)
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_coat = make_pbr_material("boar_coat", (118, 74, 48), roughness=0.92, pattern="fur", size=128, seed=41)
    m_mane = make_pbr_material("boar_mane", (64, 42, 28), roughness=0.95, pattern="fur", size=128, seed=42)
    m_tusk = make_pbr_material("boar_tusk", (232, 222, 196), roughness=0.60, pattern="bone", size=64, seed=43)

    arm = create_armature("Boar_Rig", bones)
    obj = new_mesh_obj("Boar_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()

    add_bm_box(bm, (0.0, 0.0, 0.60), (0.56, 0.98, 0.48), bevel=0.08, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.04, 0.87), (0.14, 0.84, 0.14), bevel=0.03, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.66, 0.66), (0.40, 0.42, 0.34), bevel=0.06, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_cyl(bm, (0.0, 0.92, 0.60), 0.14, 0.12, 0.18, segs=8, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        # Tusks
        add_bm_cyl(bm, (sgn * 0.15, 0.88, 0.56), 0.035, 0.01, 0.22, segs=6, rot_euler=(-0.75, 0.0, sgn * 0.35), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        # Ears
        add_bm_box(bm, (sgn * 0.18, 0.56, 0.84), (0.08, 0.12, 0.12), rot_euler=(0.2, 0.0, -sgn * 0.4), bevel=0.015, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
        # Legs
        for tag, yy in (("FL", 0.36), ("FR", 0.36), ("BL", -0.36), ("BR", -0.36)):
            if (tag.endswith("L") and sgn < 0) or (tag.endswith("R") and sgn > 0):
                add_bm_cyl(bm, (sgn * 0.21, yy, 0.25), 0.065, 0.085, 0.48, segs=7, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Hip.{tag}"])
    add_bm_cyl(bm, (0.0, -0.58, 0.64), 0.04, 0.025, 0.22, segs=6, rot_euler=(1.1, 0.0, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Tail"])

    finalize_bmesh(obj, bm, [m_coat, m_mane, m_tusk], smooth=False)
    add_quadruped_animations(arm)
    export_glb("creatures/boar.glb", [arm, obj])


def build_wolf(do_reset=True):
    if do_reset:
        reset_scene()
    bones = quadruped_bones_def(1.05, 0.70, 1.18)
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_fur = make_pbr_material("wolf_fur", (166, 174, 188), roughness=0.90, pattern="fur", size=128, seed=51)
    m_dark = make_pbr_material("wolf_dark", (88, 94, 108), roughness=0.92, pattern="fur", size=128, seed=52)
    m_eye = make_pbr_material("wolf_eye", (255, 210, 82), roughness=0.2, emission_rgb=(255, 210, 82), emission_strength=1.4, size=64, seed=53)

    arm = create_armature("Wolf_Rig", bones)
    obj = new_mesh_obj("Wolf_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()

    add_bm_box(bm, (0.0, 0.0, 0.74), (0.42, 1.08, 0.42), bevel=0.07, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.42, 0.80), (0.48, 0.36, 0.46), bevel=0.07, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.74, 0.90), (0.30, 0.32, 0.28), bevel=0.05, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 1.00, 0.85), (0.16, 0.26, 0.14), bevel=0.03, mat_index=1, taper_top=0.85, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.11, 0.68, 1.12), (0.08, 0.07, 0.18), bevel=0.015, mat_index=1, taper_top=0.45, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_box(bm, (sgn * 0.09, 0.90, 0.93), (0.05, 0.03, 0.04), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        for tag, yy in (("FL", 0.42), ("FR", 0.42), ("BL", -0.42), ("BR", -0.42)):
            if (tag.endswith("L") and sgn < 0) or (tag.endswith("R") and sgn > 0):
                add_bm_cyl(bm, (sgn * 0.18, yy, 0.34), 0.055, 0.075, 0.66, segs=7, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Hip.{tag}"])
    # Bushy tail
    add_bm_cyl(bm, (0.0, -0.78, 0.68), 0.08, 0.04, 0.56, segs=7, rot_euler=(1.35, 0.0, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Tail"])

    finalize_bmesh(obj, bm, [m_fur, m_dark, m_eye], smooth=False)
    add_quadruped_animations(arm)
    export_glb("creatures/wolf.glb", [arm, obj])


def build_lox(do_reset=True):
    if do_reset:
        reset_scene()
    bones = quadruped_bones_def(2.0, 0.85, 1.45)
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_shag = make_pbr_material("lox_shag", (134, 92, 52), roughness=0.95, pattern="fur", size=128, seed=61)
    m_belly = make_pbr_material("lox_belly", (94, 68, 44), roughness=0.94, pattern="fur", size=128, seed=62)
    m_horn = make_pbr_material("lox_horn", (214, 188, 134), roughness=0.60, pattern="bone", size=64, seed=63)

    arm = create_armature("Lox_Rig", bones)
    obj = new_mesh_obj("Lox_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()

    # Broad shaggy back (flat saddle zone at Spine)
    add_bm_box(bm, (0.0, 0.0, 1.78), (1.52, 2.55, 1.32), bevel=0.22, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.65, 2.15), (1.40, 1.15, 0.72), bevel=0.18, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 1.65, 1.82), (1.08, 1.05, 0.96), bevel=0.16, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 2.18, 1.62), (0.78, 0.42, 0.56), bevel=0.10, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        # Sweeping Lox horns
        add_bm_cyl(bm, (sgn * 0.62, 1.85, 2.02), 0.14, 0.09, 0.65, segs=7, rot_euler=(0.2, sgn * 1.1, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (sgn * 0.88, 2.05, 2.38), 0.09, 0.03, 0.55, segs=7, rot_euler=(-0.3, sgn * 0.35, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        # Thick pillar legs
        for tag, yy in (("FL", 0.88), ("FR", 0.88), ("BL", -0.88), ("BR", -0.88)):
            if (tag.endswith("L") and sgn < 0) or (tag.endswith("R") and sgn > 0):
                add_bm_cyl(bm, (sgn * 0.48, yy, 0.68), 0.24, 0.30, 1.32, segs=8, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"Hip.{tag}"])
    add_bm_box(bm, (0.0, -1.52, 1.56), (0.28, 0.58, 0.32), bevel=0.06, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Tail"])

    finalize_bmesh(obj, bm, [m_shag, m_belly, m_horn], smooth=False)
    add_quadruped_animations(arm)
    export_glb("creatures/lox.glb", [arm, obj])


def build_all():
    build_skeleton_minion(True)
    build_boar(True)
    build_wolf(True)
    build_lox(True)


if __name__ == "__main__":
    build_all()
