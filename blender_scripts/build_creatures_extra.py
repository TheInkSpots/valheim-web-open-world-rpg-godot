"""Build remaining 15 biome creature rigs & DPS Dummy via Blender MCP / CLI.

Humanoid/quadruped rigs reuse Godot's shared AnimationLibrary .res files via
canonical bone names (zero duplicate animation bloat in Web .pck).
Non-standard rigs (blob, abomination, drake, deathsquito, seeker, sea_serpent)
export compact Idle + Attack_1 NLA clips.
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
from build_characters import humanoid_bones_def
from build_creatures import quadruped_bones_def


def _build_humanoid_creature(rel_name, body_rgb, accent_rgb, eye_rgb, bulk=1.0, shoulder_horns=False, helm=False, club=False, crown_ice=False):
    reset_scene()
    bones = humanoid_bones_def()
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_body = make_pbr_material(rel_name + "_body", body_rgb, roughness=0.88, pattern="chainmail" if rel_name == "draugr" else "fur", size=128, seed=71)
    m_acc = make_pbr_material(rel_name + "_acc", accent_rgb, roughness=0.72, pattern="stone", size=128, seed=72)
    m_eye = make_pbr_material(rel_name + "_eye", eye_rgb, roughness=0.2, emission_rgb=eye_rgb, emission_strength=2.2, size=64, seed=73)

    arm = create_armature(f"{rel_name}_Rig", bones)
    obj = new_mesh_obj(f"{rel_name}_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    w = bulk

    add_bm_box(bm, (0.0, 0.0, 0.90), (0.38 * w, 0.24 * w, 0.20), bevel=0.03, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    add_bm_box(bm, (0.0, 0.0, 1.15), (0.40 * w, 0.26 * w, 0.28), bevel=0.035, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.02, 1.38), (0.52 * w, 0.30 * w, 0.28), bevel=0.04, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.02, 1.70), (0.28 * w, 0.28 * w, 0.28), bevel=0.05, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.07 * w, 0.16 * w, 1.72), (0.055, 0.025, 0.042), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (sgn * 0.35 * w, 0.0, 1.26), 0.065 * w, 0.08 * w, 0.30, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperArm.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_cyl(bm, (sgn * 0.41 * w, 0.03, 0.98), 0.058 * w, 0.065 * w, 0.28, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"LowerArm.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_box(bm, (sgn * 0.44 * w, 0.07, 0.79), (0.10 * w, 0.11, 0.11), bevel=0.02, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"Hand.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_cyl(bm, (sgn * 0.15 * w, 0.0, 0.65), 0.085 * w, 0.095 * w, 0.42, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperLeg.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_cyl(bm, (sgn * 0.16 * w, -0.01, 0.30), 0.075 * w, 0.082 * w, 0.38, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"LowerLeg.{ 'L' if sgn < 0 else 'R' }"])
        add_bm_box(bm, (sgn * 0.16 * w, 0.05, 0.06), (0.12 * w, 0.26, 0.10), bevel=0.02, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"Foot.{ 'L' if sgn < 0 else 'R' }"])
        if shoulder_horns:
            add_bm_box(bm, (sgn * 0.34 * w, 0.0, 1.54), (0.18 * w, 0.22 * w, 0.16), bevel=0.03, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    if helm:
        add_bm_cyl(bm, (0.0, 0.01, 1.82), 0.18 * w, 0.13 * w, 0.18, segs=8, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
        for sgn in (-1.0, 1.0):
            add_bm_cyl(bm, (sgn * 0.17 * w, 0.02, 1.88), 0.04, 0.01, 0.18, segs=5, rot_euler=(0.0, sgn * 0.85, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    if crown_ice:
        for i in range(5):
            ang = -0.8 + i * 0.4
            add_bm_cyl(bm, (math.sin(ang) * 0.16 * w, math.cos(ang) * 0.14 * w, 1.92), 0.045, 0.008, 0.24, segs=5, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_box(bm, (0.0, 0.16 * w, 1.54), (0.24 * w, 0.10, 0.28), bevel=0.02, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    if club:
        add_bm_cyl(bm, (0.48 * w, 0.22, 0.62), 0.085, 0.045, 0.92, segs=7, rot_euler=(0.95, 0.0, 0.0), mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Hand.R"])

    finalize_bmesh(obj, bm, [m_body, m_acc, m_eye], smooth=False)
    export_glb(f"creatures/{rel_name}.glb", [arm, obj])


def _build_neck():
    reset_scene()
    bones = quadruped_bones_def(0.95, 0.36, 0.85)
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_skin = make_material("nk_skin", (54, 152, 74), roughness=0.55, pattern="noise", seed=81)
    m_belly = make_material("nk_belly", (166, 198, 92), roughness=0.65, seed=82)
    m_eye = make_material("nk_eye", (255, 224, 72), roughness=0.2, emission_rgb=(255, 224, 72), emission_strength=1.4, seed=83)
    arm = create_armature("Neck_Rig", bones)
    obj = new_mesh_obj("Neck_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 0.0, 0.38), (0.38, 0.72, 0.28), bevel=0.07, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.0, 0.28), (0.30, 0.62, 0.12), bevel=0.04, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.50, 0.44), (0.34, 0.36, 0.24), bevel=0.06, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.12, 0.62, 0.54), (0.09, 0.09, 0.09), bevel=0.02, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        for tag, yy in (("FL", 0.24), ("FR", 0.24), ("BL", -0.24), ("BR", -0.24)):
            if (tag.endswith("L") and sgn < 0) or (tag.endswith("R") and sgn > 0):
                add_bm_cyl(bm, (sgn * 0.22, yy, 0.16), 0.055, 0.065, 0.30, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Hip.{tag}"])
    add_bm_cyl(bm, (0.0, -0.58, 0.34), 0.10, 0.02, 0.62, segs=6, rot_euler=(1.42, 0.0, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Tail"])
    finalize_bmesh(obj, bm, [m_skin, m_belly, m_eye], smooth=False)
    export_glb("creatures/neck.glb", [arm, obj])


def _build_deer():
    reset_scene()
    bones = quadruped_bones_def(1.0, 0.92, 1.15)
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_coat = make_material("dr_coat", (168, 122, 76), roughness=0.88, pattern="fur", seed=84)
    m_tail = make_material("dr_tail", (236, 230, 218), roughness=0.90, seed=85)
    m_ant = make_material("dr_ant", (118, 92, 68), roughness=0.72, pattern="bone", seed=86)
    arm = create_armature("Deer_Rig", bones)
    obj = new_mesh_obj("Deer_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 0.0, 0.96), (0.38, 1.06, 0.38), bevel=0.07, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_cyl(bm, (0.0, 0.56, 1.24), 0.13, 0.09, 0.54, segs=7, rot_euler=(-0.38, 0.0, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Neck"])
    add_bm_box(bm, (0.0, 0.78, 1.48), (0.24, 0.42, 0.22), bevel=0.05, mat_index=0, taper_top=0.85, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (sgn * 0.16, 0.68, 1.76), 0.025, 0.012, 0.46, segs=5, rot_euler=(-0.15, sgn * 0.42, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (sgn * 0.28, 0.72, 1.88), 0.018, 0.008, 0.26, segs=5, rot_euler=(0.35, sgn * 0.65, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        for tag, yy in (("FL", 0.38), ("FR", 0.38), ("BL", -0.38), ("BR", -0.38)):
            if (tag.endswith("L") and sgn < 0) or (tag.endswith("R") and sgn > 0):
                add_bm_cyl(bm, (sgn * 0.16, yy, 0.44), 0.045, 0.065, 0.88, segs=6, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Hip.{tag}"])
    add_bm_box(bm, (0.0, -0.58, 0.96), (0.14, 0.16, 0.20), bevel=0.03, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Tail"])
    finalize_bmesh(obj, bm, [m_coat, m_tail, m_ant], smooth=False)
    export_glb("creatures/deer.glb", [arm, obj])


def _build_blob():
    reset_scene()
    bones = [("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.2)), ("Body", "Root", (0.0, 0.0, 0.2), (0.0, 0.0, 0.9))]
    m_ooze = make_material("bl_ooze", (102, 206, 56), roughness=0.22, emission_rgb=(78, 178, 42), emission_strength=0.65, seed=87)
    m_bone = make_material("bl_bone", (214, 206, 182), roughness=0.75, pattern="bone", seed=88)
    arm = create_armature("Blob_Rig", bones)
    obj = new_mesh_obj("Blob_Body")
    attach_mesh_to_armature(obj, arm, ["Root", "Body"])
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_cyl(bm, (0.0, 0.0, 0.48), 0.68, 0.42, 0.86, segs=10, mat_index=0, vgroup_layer=dl, vgroup_idx=1)
    add_bm_box(bm, (0.0, 0.0, 0.92), (0.64, 0.64, 0.34), bevel=0.14, mat_index=0, vgroup_layer=dl, vgroup_idx=1)
    add_bm_box(bm, (0.14, 0.16, 0.56), (0.22, 0.22, 0.22), bevel=0.05, mat_index=1, vgroup_layer=dl, vgroup_idx=1)
    add_bm_cyl(bm, (-0.34, 0.22, 0.92), 0.14, 0.12, 0.18, segs=7, mat_index=0, vgroup_layer=dl, vgroup_idx=1)
    finalize_bmesh(obj, bm, [m_ooze, m_bone], smooth=False)
    def idle(pb, _a):
        key_bone_rot(pb["Body"], 1, 0.06, 0.0, 0.0)
        key_bone_rot(pb["Body"], 12, -0.06, 0.0, 0.05)
        key_bone_rot(pb["Body"], 24, 0.06, 0.0, 0.0)
    def atk(pb, _a):
        key_bone_rot(pb["Body"], 1, 0.0)
        key_bone_rot(pb["Body"], 5, 0.32)
        key_bone_rot(pb["Body"], 10, -0.28)
        key_bone_rot(pb["Body"], 14, 0.0)
    add_action(arm, "Idle", 24, idle)
    add_action(arm, "Attack_1", 14, atk)
    export_glb("creatures/blob.glb", [arm, obj])


def _build_abomination():
    reset_scene()
    bones = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.25)),
        ("Body", "Root", (0.0, 0.0, 0.6), (0.0, 0.0, 1.3)),
        ("Leg.FL", "Body", (-0.5, 0.4, 0.7), (-0.9, 0.6, 0.05)),
        ("Leg.FR", "Body", (0.5, 0.4, 0.7), (0.9, 0.6, 0.05)),
        ("Leg.BL", "Body", (-0.5, -0.4, 0.7), (-0.9, -0.6, 0.05)),
        ("Leg.BR", "Body", (0.5, -0.4, 0.7), (0.9, -0.6, 0.05)),
    ]
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_bark = make_material("ab_bark", (72, 58, 42), roughness=0.95, pattern="wood", seed=89)
    m_moss = make_material("ab_moss", (64, 92, 50), roughness=0.92, seed=90)
    m_core = make_material("ab_core", (245, 168, 42), roughness=0.25, emission_rgb=(245, 168, 42), emission_strength=2.0, seed=91)
    arm = create_armature("Abomination_Rig", bones)
    obj = new_mesh_obj("Abomination_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 0.0, 0.88), (1.05, 1.05, 0.76), bevel=0.14, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Body"])
    add_bm_box(bm, (0.0, 0.0, 1.34), (0.76, 0.76, 0.34), bevel=0.10, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Body"])
    add_bm_box(bm, (0.0, 0.52, 0.86), (0.34, 0.16, 0.34), bevel=0.06, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Body"])
    for tag, sx, sy in (("FL", -1.0, 1.0), ("FR", 1.0, 1.0), ("BL", -1.0, -1.0), ("BR", 1.0, -1.0)):
        add_bm_cyl(bm, (sx * 0.68, sy * 0.52, 0.45), 0.10, 0.16, 0.96, segs=6, rot_euler=(sy * -0.55, sx * 0.55, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"Leg.{tag}"])
    finalize_bmesh(obj, bm, [m_bark, m_moss, m_core], smooth=False)
    def idle(pb, _a):
        key_bone_rot(pb["Body"], 1, 0.0)
        key_bone_rot(pb["Body"], 16, 0.08, 0.0, 0.04)
        key_bone_rot(pb["Body"], 32, 0.0)
    def atk(pb, _a):
        key_bone_rot(pb["Leg.FL"], 1, 0.0)
        key_bone_rot(pb["Leg.FL"], 6, 0.65)
        key_bone_rot(pb["Leg.FL"], 12, -0.45)
        key_bone_rot(pb["Leg.FL"], 16, 0.0)
    add_action(arm, "Idle", 32, idle)
    add_action(arm, "Attack_1", 16, atk)
    export_glb("creatures/abomination.glb", [arm, obj])


def _build_flyer(rel_name, body_rgb, wing_rgb, accent_rgb, wingspan=2.2, insect=False, z_off=1.05):
    reset_scene()
    bones = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.2)),
        ("Chest", "Root", (0.0, 0.0, z_off), (0.0, 0.45, z_off)),
        ("Head", "Chest", (0.0, 0.45, z_off), (0.0, 0.85, z_off)),
        ("WingBase.L", "Chest", (-0.18, 0.1, z_off + 0.06), (-wingspan * 0.45, 0.0, z_off + 0.16)),
        ("WingBase.R", "Chest", (0.18, 0.1, z_off + 0.06), (wingspan * 0.45, 0.0, z_off + 0.16)),
    ]
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_body = make_material(rel_name + "_body", body_rgb, roughness=0.58, seed=92)
    m_wing = make_material(rel_name + "_wing", wing_rgb, roughness=0.45, seed=93)
    m_acc = make_material(rel_name + "_acc", accent_rgb, roughness=0.25, emission_rgb=accent_rgb, emission_strength=1.5, seed=94)
    arm = create_armature(f"{rel_name}_Rig", bones)
    obj = new_mesh_obj(f"{rel_name}_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 0.0, z_off), (0.34 if not insect else 0.24, 0.88 if not insect else 0.72, 0.28), bevel=0.06, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.56, z_off + 0.06), (0.28, 0.34, 0.24), bevel=0.05, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Head"])
    if insect:
        add_bm_cyl(bm, (0.0, 0.96, z_off), 0.032, 0.004, 0.58, segs=5, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    else:
        for sgn in (-1.0, 1.0):
            add_bm_cyl(bm, (sgn * 0.14, 0.52, z_off + 0.24), 0.038, 0.01, 0.26, segs=5, rot_euler=(-0.55, sgn * 0.35, 0.0), mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
        add_bm_cyl(bm, (0.0, -0.68, z_off - 0.04), 0.09, 0.02, 0.68, segs=6, rot_euler=(1.55, 0.0, 0.0), mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        add_bm_box(bm, (sgn * wingspan * 0.26, 0.02, z_off + 0.12), (wingspan * 0.50, 0.52 if not insect else 0.24, 0.035), bevel=0.01, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[f"WingBase.{side}"])
    finalize_bmesh(obj, bm, [m_body, m_wing, m_acc], smooth=False)
    def flap(pb, _a):
        key_bone_rot(pb["WingBase.L"], 1, 0.0, 0.42, 0.0)
        key_bone_rot(pb["WingBase.R"], 1, 0.0, -0.42, 0.0)
        key_bone_rot(pb["WingBase.L"], 6, 0.0, -0.42, 0.0)
        key_bone_rot(pb["WingBase.R"], 6, 0.0, 0.42, 0.0)
        key_bone_rot(pb["WingBase.L"], 12, 0.0, 0.42, 0.0)
        key_bone_rot(pb["WingBase.R"], 12, 0.0, -0.42, 0.0)
    def atk(pb, _a):
        key_bone_rot(pb["Chest"], 1, 0.0)
        key_bone_rot(pb["Chest"], 5, -0.35)
        key_bone_rot(pb["Chest"], 10, 0.0)
    add_action(arm, "Idle", 12, flap)
    add_action(arm, "Attack_1", 10, atk)
    export_glb(f"creatures/{rel_name}.glb", [arm, obj])


def _build_sea_serpent():
    reset_scene()
    bones = [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.2)),
        ("Head", "Root", (0.0, 1.4, 0.65), (0.0, 2.2, 0.7)),
        ("Seg_01", "Head", (0.0, 1.4, 0.65), (0.0, 0.3, 0.45)),
        ("Seg_02", "Seg_01", (0.0, 0.3, 0.45), (0.0, -0.9, 0.35)),
        ("Seg_03", "Seg_02", (0.0, -0.9, 0.35), (0.0, -2.0, 0.25)),
    ]
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}
    m_scale = make_material("ss_scale", (32, 138, 132), roughness=0.45, seed=95)
    m_fin = make_material("ss_fin", (92, 232, 206), roughness=0.25, emission_rgb=(92, 232, 206), emission_strength=1.2, seed=96)
    arm = create_armature("SeaSerpent_Rig", bones)
    obj = new_mesh_obj("SeaSerpent_Body")
    attach_mesh_to_armature(obj, arm, bnames)
    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()
    add_bm_box(bm, (0.0, 1.85, 0.72), (0.64, 0.96, 0.56), bevel=0.12, mat_index=0, taper_top=0.82, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 1.65, 1.15), (0.10, 0.55, 0.44), bevel=0.02, mat_index=1, vgroup_layer=dl, vgroup_idx=bi["Head"])
    for bn, yy, ww, hh in (("Seg_01", 0.85, 0.62, 0.54), ("Seg_02", -0.30, 0.52, 0.46), ("Seg_03", -1.45, 0.36, 0.32)):
        add_bm_box(bm, (0.0, yy, 0.42), (ww, 1.15, hh), bevel=0.10, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[bn])
        add_bm_box(bm, (0.0, yy, 0.82), (0.08, 0.62, 0.34), bevel=0.02, mat_index=1, vgroup_layer=dl, vgroup_idx=bi[bn])
    finalize_bmesh(obj, bm, [m_scale, m_fin], smooth=False)
    def swim(pb, _a):
        for f, sgn in ((1, 1.0), (12, -1.0), (24, 1.0)):
            key_bone_rot(pb["Seg_01"], f, 0.0, 0.0, 0.22 * sgn)
            key_bone_rot(pb["Seg_02"], f, 0.0, 0.0, -0.25 * sgn)
            key_bone_rot(pb["Seg_03"], f, 0.0, 0.0, 0.28 * sgn)
    def atk(pb, _a):
        key_bone_rot(pb["Head"], 1, 0.0)
        key_bone_rot(pb["Head"], 5, -0.32)
        key_bone_rot(pb["Head"], 10, 0.25)
        key_bone_rot(pb["Head"], 14, 0.0)
    add_action(arm, "Idle", 24, swim)
    add_action(arm, "Attack_1", 14, atk)
    export_glb("creatures/sea_serpent.glb", [arm, obj])


def _build_dps_dummy():
    reset_scene()
    m_wood = make_material("dm_wood", (118, 82, 48), roughness=0.90, pattern="wood", seed=97)
    m_straw = make_material("dm_straw", (196, 162, 92), roughness=0.94, pattern="thatch", seed=98)
    m_red = make_material("dm_red", (176, 48, 38), roughness=0.80, seed=99)
    obj = new_mesh_obj("DPSDummy")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.06), (0.95, 0.95, 0.12), bevel=0.02, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.95), 0.10, 0.10, 1.80, segs=7, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 1.18), 0.30, 0.26, 0.72, segs=8, mat_index=1)
    add_bm_cyl(bm, (0.0, 0.0, 1.32), 0.06, 0.06, 1.15, segs=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 1.68), 0.18, 0.16, 0.34, segs=8, mat_index=1)
    add_bm_cyl(bm, (0.0, 0.28, 1.18), 0.16, 0.16, 0.04, segs=10, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=2)
    finalize_bmesh(obj, bm, [m_wood, m_straw, m_red])
    export_glb("creatures/dps_dummy.glb", [obj])


def build_all():
    _build_humanoid_creature("greyling", (84, 102, 64), (62, 48, 34), (168, 255, 72), bulk=0.92)
    _build_humanoid_creature("greydwarf", (56, 86, 60), (48, 38, 28), (72, 244, 212), bulk=1.08, shoulder_horns=True)
    _build_humanoid_creature("troll", (62, 118, 158), (52, 92, 62), (255, 224, 96), bulk=1.42, club=True)
    _build_humanoid_creature("draugr", (66, 104, 82), (76, 80, 86), (112, 255, 132), bulk=1.06, helm=True)
    _build_humanoid_creature("fuling", (122, 182, 72), (164, 136, 98), (255, 188, 62), bulk=0.88, shoulder_horns=False)
    _build_humanoid_creature("charred", (58, 44, 42), (38, 38, 44), (255, 102, 36), bulk=1.12, helm=True, shoulder_horns=True)
    _build_humanoid_creature("frost_giant", (134, 198, 232), (82, 136, 186), (112, 240, 255), bulk=1.46, crown_ice=True, shoulder_horns=True)
    _build_neck()
    _build_deer()
    _build_blob()
    _build_abomination()
    _build_flyer("drake", (138, 198, 244), (192, 228, 252), (96, 222, 255), wingspan=2.8, insect=False, z_off=1.2)
    _build_flyer("deathsquito", (158, 48, 38), (218, 206, 192), (255, 92, 62), wingspan=1.8, insect=True, z_off=1.1)
    _build_flyer("seeker", (92, 58, 136), (144, 108, 198), (212, 108, 255), wingspan=2.3, insect=True, z_off=1.1)
    _build_sea_serpent()
    _build_dps_dummy()


if __name__ == "__main__":
    build_all()
