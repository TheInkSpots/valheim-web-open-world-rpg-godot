"""Build all 8 Forsaken Bosses in Blender for Valheim: Web Edition.

Exports into assets/models/bosses/<boss_id>.glb at unit-normalized rig scale
(BossController scales by boss_data.scale_multiplier at runtime).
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
    create_armature,
    attach_mesh_to_armature,
    add_action,
    key_bone_rot,
    export_glb,
)
from build_characters import humanoid_bones_def
from build_creatures import quadruped_bones_def


def _build_eikthyr():
    reset_scene()
    bones = quadruped_bones_def(1.05, 0.92, 1.25)
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_hide = make_material("ek_hide", (46, 38, 42), roughness=0.88, pattern="fur", seed=101)
    m_ant = make_material("ek_ant", (72, 62, 66), roughness=0.58, seed=102)
    m_red = make_material("ek_red", (228, 62, 52), roughness=0.2, emission_rgb=(228, 62, 52), emission_strength=2.6, seed=103)
    arm = create_armature("Eikthyr_Rig", bones)
    obj = new_mesh_obj("Eikthyr_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 0.0, 0.96), (0.48, 1.18, 0.44), bevel=0.08, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_cyl(bm, (0.0, 0.62, 1.32), 0.16, 0.11, 0.62, segs=7, rot_euler=(-0.38, 0.0, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Neck"])
    add_bm_box(bm, (0.0, 0.88, 1.56), (0.30, 0.48, 0.26), bevel=0.06, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.11, 1.04, 1.60), (0.06, 0.03, 0.045), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (sgn * 0.24, 0.72, 2.02), 0.042, 0.015, 0.82, segs=5, rot_euler=(-0.22, sgn * 0.52, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (sgn * 0.48, 0.82, 2.24), 0.025, 0.01, 0.42, segs=5, rot_euler=(0.45, sgn * 0.85, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        for tag, yy in (("FL", 0.42), ("FR", 0.42), ("BL", -0.42), ("BR", -0.42)):
            if (tag.endswith("L") and sgn < 0) or (tag.endswith("R") and sgn > 0):
                add_bm_cyl(bm, (sgn * 0.20, yy, 0.44), 0.055, 0.075, 0.90, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Hip.{tag}"])
    finalize_bmesh(obj, bm, [m_hide, m_ant, m_red], smooth=False)
    export_glb("bosses/eikthyr.glb", [arm, obj])


def _build_humanoid_boss(rel_name, body_rgb, trim_rgb, glow_rgb, crown_style="spikes", bulk=1.25):
    reset_scene()
    bones = humanoid_bones_def()
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_body = make_material(rel_name + "_b", body_rgb, roughness=0.84, pattern="stone", seed=105)
    m_trim = make_material(rel_name + "_t", trim_rgb, roughness=0.58, metallic=0.35, seed=106)
    m_glow = make_material(rel_name + "_g", glow_rgb, roughness=0.18, emission_rgb=glow_rgb, emission_strength=2.6, seed=107)
    arm = create_armature(f"{rel_name}_Rig", bones)
    obj = new_mesh_obj(f"{rel_name}_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    w = bulk
    add_bm_box(bm, (0.0, 0.0, 0.90), (0.42 * w, 0.28 * w, 0.22), bevel=0.04, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    add_bm_box(bm, (0.0, 0.0, 1.18), (0.44 * w, 0.30 * w, 0.32), bevel=0.05, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.02, 1.44), (0.58 * w, 0.34 * w, 0.34), bevel=0.05, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.19 * w, 1.42), (0.18 * w, 0.06, 0.18), bevel=0.03, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.02, 1.78), (0.32 * w, 0.32 * w, 0.32), bevel=0.05, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.08 * w, 0.18 * w, 1.80), (0.065, 0.03, 0.048), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_box(bm, (sgn * 0.38 * w, 0.0, 1.58), (0.20 * w, 0.24 * w, 0.18), bevel=0.04, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Chest"])
        side = "L" if sgn < 0 else "R"
        add_bm_cyl(bm, (sgn * 0.40 * w, 0.0, 1.28), 0.08 * w, 0.095 * w, 0.34, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperArm.{side}"])
        add_bm_cyl(bm, (sgn * 0.46 * w, 0.04, 0.98), 0.07 * w, 0.08 * w, 0.30, segs=6, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"LowerArm.{side}"])
        add_bm_cyl(bm, (sgn * 0.18 * w, 0.0, 0.65), 0.095 * w, 0.11 * w, 0.44, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperLeg.{side}"])
        add_bm_cyl(bm, (sgn * 0.18 * w, 0.0, 0.30), 0.085 * w, 0.095 * w, 0.38, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"LowerLeg.{side}"])
        add_bm_box(bm, (sgn * 0.18 * w, 0.05, 0.06), (0.14 * w, 0.28, 0.10), bevel=0.02, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"Foot.{side}"])
    if crown_style == "branches":
        for i in range(6):
            a = -1.0 + i * 0.4
            add_bm_cyl(bm, (math.sin(a) * 0.18 * w, 0.0, 2.08), 0.036, 0.012, 0.42, segs=5, rot_euler=(0.1, a * 0.45, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
    elif crown_style == "skull_crown":
        for i in range(7):
            a = i * (math.tau / 7.0)
            add_bm_cyl(bm, (math.cos(a) * 0.16 * w, math.sin(a) * 0.16 * w, 2.02), 0.032, 0.008, 0.26, segs=5, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    elif crown_style == "halberd":
        for i in range(5):
            a = -0.8 + i * 0.4
            add_bm_cyl(bm, (math.sin(a) * 0.16 * w, math.cos(a) * 0.12 * w, 2.05), 0.04, 0.008, 0.34, segs=5, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (0.50 * w, 0.18, 1.02), 0.03, 0.03, 1.65, segs=6, rot_euler=(0.45, 0.0, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Hand.R"])
        add_bm_box(bm, (0.50 * w, 0.56, 1.62), (0.04, 0.28, 0.36), bevel=0.01, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Hand.R"])
    finalize_bmesh(obj, bm, [m_body, m_trim, m_glow], smooth=False)
    export_glb(f"bosses/{rel_name}.glb", [arm, obj])


def _build_bonemass():
    reset_scene()
    bones = humanoid_bones_def()
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_slime = make_material("bm_slime", (86, 148, 56), roughness=0.28, seed=108)
    m_bone = make_material("bm_bone", (212, 202, 178), roughness=0.72, pattern="bone", seed=109)
    m_glow = make_material("bm_glow", (134, 242, 72), roughness=0.2, emission_rgb=(134, 242, 72), emission_strength=2.2, seed=110)
    arm = create_armature("Bonemass_Rig", bones)
    obj = new_mesh_obj("Bonemass_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_cyl(bm, (0.0, 0.0, 0.72), 0.68, 0.56, 0.92, segs=9, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    add_bm_box(bm, (0.0, 0.0, 1.32), (0.98, 0.82, 0.68), bevel=0.18, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    for ox, oy, oz in ((-0.26, 0.36, 1.38), (0.28, 0.34, 1.24), (0.0, 0.0, 1.78)):
        add_bm_box(bm, (ox, oy, oz), (0.28, 0.28, 0.26), bevel=0.06, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"] if oz > 1.6 else bi["Chest"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.12, 0.44, 1.48), (0.07, 0.04, 0.05), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Chest"])
        side = "L" if sgn < 0 else "R"
        add_bm_cyl(bm, (sgn * 0.66, 0.04, 1.10), 0.18, 0.24, 0.78, segs=7, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperArm.{side}"])
    finalize_bmesh(obj, bm, [m_slime, m_bone, m_glow], smooth=False)
    export_glb("bosses/bonemass.glb", [arm, obj])


def _build_dragon_boss(rel_name, body_rgb, wing_rgb, glow_rgb):
    reset_scene()
    bones = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.25)),
        ("Chest", "Root", (0.0, 0.0, 0.88), (0.0, 0.65, 0.95)),
        ("Head", "Chest", (0.0, 0.65, 1.12), (0.0, 1.25, 1.18)),
        ("WingBase.L", "Chest", (-0.34, 0.12, 1.08), (-1.55, 0.0, 1.38)),
        ("WingBase.R", "Chest", (0.34, 0.12, 1.08), (1.55, 0.0, 1.38)),
        ("Tail", "Chest", (0.0, -0.58, 0.76), (0.0, -1.65, 0.42)),
    ]
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_body = make_material(rel_name + "_b", body_rgb, roughness=0.58, pattern="stone", seed=111)
    m_wing = make_material(rel_name + "_w", wing_rgb, roughness=0.52, seed=112)
    m_glow = make_material(rel_name + "_g", glow_rgb, roughness=0.18, emission_rgb=glow_rgb, emission_strength=2.5, seed=113)
    arm = create_armature(f"{rel_name}_Rig", bones)
    obj = new_mesh_obj(f"{rel_name}_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 0.0, 0.88), (0.68, 1.28, 0.56), bevel=0.10, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_cyl(bm, (0.0, 0.76, 1.12), 0.22, 0.16, 0.68, segs=7, rot_euler=(-0.75, 0.0, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 1.18, 1.28), (0.42, 0.56, 0.34), bevel=0.07, mat_index=0, taper_top=0.82, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (sgn * 0.20, 1.04, 1.56), 0.05, 0.012, 0.42, segs=5, rot_euler=(-0.55, sgn * 0.4, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_box(bm, (sgn * 1.10, 0.05, 1.26), (1.72, 0.96, 0.06), bevel=0.02, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"WingBase.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_box(bm, (sgn * 1.10, 0.52, 1.30), (1.76, 0.10, 0.10), bevel=0.02, mat_index=2, vgroup_layer=dl, vgroup_idx=bi[f"WingBase.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_cyl(bm, (sgn * 0.28, 0.22, 0.36), 0.10, 0.14, 0.68, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_cyl(bm, (0.0, -1.16, 0.54), 0.18, 0.03, 1.38, segs=6, rot_euler=(1.42, 0.0, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Tail"])
    finalize_bmesh(obj, bm, [m_body, m_wing, m_glow], smooth=False)
    def idle(pb, _a):
        for f, sgn in ((1, 1.0), (14, -1.0), (28, 1.0)):
            key_bone_rot(pb["WingBase.L"], f, 0.0, 0.28 * sgn, 0.0)
            key_bone_rot(pb["WingBase.R"], f, 0.0, -0.28 * sgn, 0.0)
    def atk(pb, _a):
        key_bone_rot(pb["Head"], 1, 0.0)
        key_bone_rot(pb["Head"], 6, 0.32)
        key_bone_rot(pb["Head"], 12, -0.35)
        key_bone_rot(pb["Head"], 18, 0.0)
    add_action(arm, "Idle", 28, idle)
    add_action(arm, "Attack_1", 18, atk)
    export_glb(f"bosses/{rel_name}.glb", [arm, obj])


def _build_the_queen():
    reset_scene()
    bones = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.25)),
        ("Chest", "Root", (0.0, 0.0, 0.72), (0.0, 0.55, 0.85)),
        ("Head", "Chest", (0.0, 0.55, 0.88), (0.0, 1.05, 0.88)),
        ("Leg.L", "Chest", (-0.42, 0.15, 0.65), (-0.98, 0.22, 0.05)),
        ("Leg.R", "Chest", (0.42, 0.15, 0.65), (0.98, 0.22, 0.05)),
    ]
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_chitin = make_material("qn_ch", (198, 152, 54), roughness=0.38, metallic=0.55, seed=114)
    m_dark = make_material("qn_dk", (68, 48, 38), roughness=0.62, seed=115)
    m_glow = make_material("qn_gl", (255, 198, 72), roughness=0.2, emission_rgb=(255, 198, 72), emission_strength=2.2, seed=116)
    arm = create_armature("Queen_Rig", bones)
    obj = new_mesh_obj("Queen_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, -0.46, 0.78), (0.76, 1.12, 0.64), bevel=0.14, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.30, 0.84), (0.62, 0.68, 0.56), bevel=0.10, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.88, 0.90), (0.42, 0.42, 0.36), bevel=0.08, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (sgn * 0.24, 1.24, 0.84), 0.04, 0.01, 0.52, segs=5, rot_euler=(math.pi * 0.5, 0.0, -sgn * 0.32), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (sgn * 0.70, 0.20, 0.38), 0.06, 0.09, 0.88, segs=6, rot_euler=(0.0, sgn * 0.72, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"Leg.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_cyl(bm, (sgn * 0.72, -0.45, 0.38), 0.06, 0.09, 0.88, segs=6, rot_euler=(0.0, sgn * 0.72, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"Leg.{ 'L' if sgn < 0 else 'R' }"])
    finalize_bmesh(obj, bm, [m_chitin, m_dark, m_glow], smooth=False)
    def idle(pb, _a):
        key_bone_rot(pb["Chest"], 1, 0.0)
        key_bone_rot(pb["Chest"], 14, 0.08)
        key_bone_rot(pb["Chest"], 28, 0.0)
    def atk(pb, _a):
        key_bone_rot(pb["Head"], 1, 0.0)
        key_bone_rot(pb["Head"], 6, -0.35)
        key_bone_rot(pb["Head"], 12, 0.0)
    add_action(arm, "Idle", 28, idle)
    add_action(arm, "Attack_1", 12, atk)
    export_glb("bosses/the_queen.glb", [arm, obj])


def build_all():
    _build_eikthyr()
    _build_humanoid_boss("the_elder", (82, 58, 38), (58, 108, 46), (82, 232, 72), crown_style="branches", bulk=1.22)
    _build_bonemass()
    _build_dragon_boss("moder", (212, 232, 248), (154, 212, 246), (124, 224, 255))
    _build_humanoid_boss("yagluth", (52, 44, 62), (96, 86, 112), (168, 72, 242), crown_style="skull_crown", bulk=1.28)
    _build_the_queen()
    _build_dragon_boss("fader", (46, 38, 36), (112, 44, 28), (255, 98, 36))
    _build_humanoid_boss("frost_sovereign", (134, 198, 236), (72, 118, 172), (108, 228, 255), crown_style="halberd", bulk=1.34)


if __name__ == "__main__":
    build_all()
