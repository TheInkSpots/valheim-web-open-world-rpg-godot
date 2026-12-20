"""Build sculpted low-poly Valheim player Viking + weapon/shield/helm socket assets.

Exports:
- assets/models/characters/viking.glb
- assets/models/weapons/weapon_axe.glb
- assets/models/weapons/shield_round.glb
- assets/models/weapons/helm_viking.glb
"""
import math
import os
import sys
import bpy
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
    key_bone_loc,
    export_glb,
)


def humanoid_bones_def():
    # Blender Z-up, +Y forward (maps to Godot -Z forward)
    return [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.15)),
        ("Hips", "Root", (0.0, 0.0, 0.88), (0.0, 0.0, 1.04)),
        ("Spine", "Hips", (0.0, 0.0, 1.04), (0.0, 0.0, 1.24)),
        ("Chest", "Spine", (0.0, 0.0, 1.24), (0.0, 0.0, 1.48)),
        ("Cape", "Chest", (0.0, -0.18, 1.40), (0.0, -0.22, 0.72)),
        ("Neck", "Chest", (0.0, 0.0, 1.48), (0.0, 0.0, 1.58)),
        ("Head", "Neck", (0.0, 0.0, 1.58), (0.0, 0.0, 1.84)),
        ("Shoulder.L", "Chest", (-0.18, 0.0, 1.42), (-0.30, 0.0, 1.40)),
        ("UpperArm.L", "Shoulder.L", (-0.30, 0.0, 1.40), (-0.38, 0.0, 1.12)),
        ("LowerArm.L", "UpperArm.L", (-0.38, 0.0, 1.12), (-0.42, 0.04, 0.86)),
        ("Hand.L", "LowerArm.L", (-0.42, 0.04, 0.86), (-0.44, 0.08, 0.74)),
        ("Shoulder.R", "Chest", (0.18, 0.0, 1.42), (0.30, 0.0, 1.40)),
        ("UpperArm.R", "Shoulder.R", (0.30, 0.0, 1.40), (0.38, 0.0, 1.12)),
        ("LowerArm.R", "UpperArm.R", (0.38, 0.0, 1.12), (0.42, 0.04, 0.86)),
        ("Hand.R", "LowerArm.R", (0.42, 0.04, 0.86), (0.44, 0.08, 0.74)),
        ("UpperLeg.L", "Hips", (-0.14, 0.0, 0.88), (-0.15, 0.0, 0.48)),
        ("LowerLeg.L", "UpperLeg.L", (-0.15, 0.0, 0.48), (-0.15, -0.02, 0.12)),
        ("Foot.L", "LowerLeg.L", (-0.15, -0.02, 0.12), (-0.15, 0.14, 0.04)),
        ("UpperLeg.R", "Hips", (0.14, 0.0, 0.88), (0.15, 0.0, 0.48)),
        ("LowerLeg.R", "UpperLeg.R", (0.15, 0.0, 0.48), (0.15, -0.02, 0.12)),
        ("Foot.R", "LowerLeg.R", (0.15, -0.02, 0.12), (0.15, 0.14, 0.04)),
    ]


def add_humanoid_animations(arm_obj):
    # Verified local pose-bone axes on humanoid_bones_def():
    #   Hips/Spine/Chest/Head: +X right (rx<0 leans FWD), +Y up (location.y bob), +Z back (ry twists yaw)
    #   UpperLeg/LowerLeg: +X right (rx>0 leg forward, rx<0 knee bends back)
    #   Foot: rx>0 toes up (dorsiflexion), rx<0 push-off
    #   UpperArm/LowerArm: rx>0 swings/bends forward, rx<0 swings back
    def idle(pb, _act):
        for f, breath, sway in ((1, 0.0, 0.0), (18, -0.035, 0.012), (36, 0.0, 0.0)):
            key_bone_loc(pb["Hips"], f, sway, breath * 0.12, 0.0)
            key_bone_rot(pb["Chest"], f, breath, 0.0, 0.0)
            key_bone_rot(pb["Head"], f, -breath * 0.5, 0.0, 0.0)
            key_bone_rot(pb["UpperArm.L"], f, 0.06, 0.0, 0.08)
            key_bone_rot(pb["UpperArm.R"], f, 0.06, 0.0, -0.08)
            key_bone_rot(pb["LowerArm.L"], f, 0.14)
            key_bone_rot(pb["LowerArm.R"], f, 0.14)

    def make_stride(f_end, leg_a, knee_swing, arm_a, elbow_base, lean_fwd, hip_bob, twist):
        def fn(pb, _act):
            # 8-pose biomechanical gait: Contact, Down, Passing, High, Opp Contact, Opp Down, Opp Passing, Return
            s = f_end - 1
            frames = [1 + round(i * s / 8.0) for i in range(8)] + [f_end]
            # Per-phase normalized curves (L leg contact at phase 0, R leg contact at phase 4)
            ul_l = [leg_a, leg_a * 0.65, 0.05, -leg_a * 0.55, -leg_a, -leg_a * 0.45, 0.18, leg_a * 0.85, leg_a]
            ul_r = [-leg_a, -leg_a * 0.45, 0.18, leg_a * 0.85, leg_a, leg_a * 0.65, 0.05, -leg_a * 0.55, -leg_a]
            ll_l = [-0.08, -0.32, -0.14, -0.28, -0.45, -knee_swing, -knee_swing * 0.72, -0.22, -0.08]
            ll_r = [-0.45, -knee_swing, -knee_swing * 0.72, -0.22, -0.08, -0.32, -0.14, -0.28, -0.45]
            ft_l = [0.22, -0.05, -0.10, -0.34, -0.28, 0.08, 0.24, 0.26, 0.22]
            ft_r = [-0.28, 0.08, 0.24, 0.26, 0.22, -0.05, -0.10, -0.34, -0.28]
            bob = [-hip_bob * 0.45, -hip_bob, hip_bob * 0.45, hip_bob * 0.85, -hip_bob * 0.45, -hip_bob, hip_bob * 0.45, hip_bob * 0.85, -hip_bob * 0.45]
            sway = [0.015, 0.022, 0.008, -0.008, -0.015, -0.022, -0.008, 0.008, 0.015]
            tw = [twist, twist * 0.6, 0.0, -twist * 0.6, -twist, -twist * 0.6, 0.0, twist * 0.6, twist]
            arm_l = [-arm_a, -arm_a * 0.65, 0.0, arm_a * 0.7, arm_a, arm_a * 0.65, 0.0, -arm_a * 0.7, -arm_a]
            arm_r = [arm_a, arm_a * 0.65, 0.0, -arm_a * 0.7, -arm_a, -arm_a * 0.65, 0.0, arm_a * 0.7, arm_a]
            for idx, f in enumerate(frames):
                key_bone_loc(pb["Hips"], f, sway[idx], bob[idx], 0.0)
                key_bone_rot(pb["Hips"], f, lean_fwd * 0.25, tw[idx], sway[idx] * 1.4)
                key_bone_rot(pb["Spine"], f, lean_fwd * 0.75, -tw[idx] * 0.55, 0.0)
                key_bone_rot(pb["Chest"], f, lean_fwd * 0.35 + abs(bob[idx]) * 0.4, -tw[idx] * 0.60, 0.0)
                key_bone_rot(pb["Head"], f, -lean_fwd * 0.70, tw[idx] * 0.45, 0.0)
                key_bone_rot(pb["UpperLeg.L"], f, ul_l[idx])
                key_bone_rot(pb["UpperLeg.R"], f, ul_r[idx])
                key_bone_rot(pb["LowerLeg.L"], f, ll_l[idx])
                key_bone_rot(pb["LowerLeg.R"], f, ll_r[idx])
                key_bone_rot(pb["Foot.L"], f, ft_l[idx])
                key_bone_rot(pb["Foot.R"], f, ft_r[idx])
                key_bone_rot(pb["UpperArm.L"], f, arm_l[idx], 0.0, 0.06)
                key_bone_rot(pb["UpperArm.R"], f, arm_r[idx], 0.0, -0.06)
                key_bone_rot(pb["LowerArm.L"], f, elbow_base + max(0.0, arm_l[idx]) * 0.38)
                key_bone_rot(pb["LowerArm.R"], f, elbow_base + max(0.0, arm_r[idx]) * 0.38)
        return fn

    add_action(arm_obj, "Idle", 36, idle)
    add_action(arm_obj, "Walk", 24, make_stride(24, 0.48, 0.68, 0.38, 0.32, -0.06, 0.032, 0.10))
    add_action(arm_obj, "Walk_B", 24, make_stride(24, -0.40, 0.56, -0.30, 0.32, 0.04, 0.026, -0.08))
    add_action(arm_obj, "Walk_L", 24, make_stride(24, 0.34, 0.52, 0.25, 0.34, -0.04, 0.024, 0.14))
    add_action(arm_obj, "Walk_R", 24, make_stride(24, 0.34, 0.52, 0.25, 0.34, -0.04, 0.024, -0.14))
    add_action(arm_obj, "Sneak_Walk", 28, make_stride(28, 0.30, 0.72, 0.22, 0.58, -0.26, 0.022, 0.08))
    add_action(arm_obj, "Run", 16, make_stride(16, 0.76, 1.05, 0.68, 0.78, -0.14, 0.055, 0.16))
    add_action(arm_obj, "Sprint", 12, make_stride(12, 0.98, 1.32, 0.92, 1.18, -0.22, 0.072, 0.22))

    def sneak_idle(pb, _act):
        for f, breath in ((1, -0.24), (18, -0.28), (36, -0.24)):
            key_bone_loc(pb["Hips"], f, 0.0, -0.10, 0.0)
            key_bone_rot(pb["Spine"], f, breath, 0.0, 0.0)
            key_bone_rot(pb["Head"], f, -breath * 0.7, 0.0, 0.0)
    add_action(arm_obj, "Sneak_Idle", 36, sneak_idle)

    def dodge(pb, _act):
        key_bone_rot(pb["Hips"], 1, 0.0)
        key_bone_rot(pb["Hips"], 6, -1.8)
        key_bone_rot(pb["Hips"], 12, -3.14)
        key_bone_rot(pb["Spine"], 6, -0.45)
        key_bone_rot(pb["Spine"], 12, 0.0)
    add_action(arm_obj, "Dodge_Roll", 12, dodge)

    def swim(pb, _act):
        for f, a in ((1, 0.55), (12, -0.55), (24, 0.55)):
            key_bone_rot(pb["UpperArm.L"], f, 1.35, 0.0, a * 0.5)
            key_bone_rot(pb["UpperArm.R"], f, 1.35, 0.0, -a * 0.5)
            key_bone_rot(pb["UpperLeg.L"], f, a * 0.45)
            key_bone_rot(pb["UpperLeg.R"], f, -a * 0.45)
            key_bone_rot(pb["Spine"], f, -0.55)
    add_action(arm_obj, "Swim_Move", 24, swim)
    add_action(arm_obj, "Swim_Idle", 36, swim)

    def jump(pb, _act):
        key_bone_rot(pb["UpperLeg.L"], 1, 0.0)
        key_bone_rot(pb["UpperLeg.L"], 6, 0.55)
        key_bone_rot(pb["UpperLeg.L"], 12, 0.22)
        key_bone_rot(pb["UpperLeg.R"], 1, 0.0)
        key_bone_rot(pb["UpperLeg.R"], 6, -0.35)
        key_bone_rot(pb["UpperLeg.R"], 12, -0.12)
        key_bone_rot(pb["UpperArm.L"], 6, 0.55)
        key_bone_rot(pb["UpperArm.R"], 6, 0.55)
    add_action(arm_obj, "Jump_Start", 12, jump)

    def make_attack(swing_top, swing_bot, twist, f_end=14):
        def fn(pb, _act):
            # 3-phase curve: Anticipation (30%) -> Active Snap (55%) -> Follow-Through/Recovery (100%)
            f_wind = max(2, int(round(f_end * 0.32)))
            f_snap = max(f_wind + 2, int(round(f_end * 0.56)))
            key_bone_rot(pb["UpperArm.R"], 1, 0.0, 0.0, 0.0)
            key_bone_rot(pb["UpperArm.R"], f_wind, swing_top, -0.35, -0.12)
            key_bone_rot(pb["UpperArm.R"], f_snap, swing_bot, 0.26, 0.10)
            key_bone_rot(pb["UpperArm.R"], f_end, 0.0, 0.0, 0.0)
            key_bone_rot(pb["LowerArm.R"], f_wind, 0.65)
            key_bone_rot(pb["LowerArm.R"], f_snap, 0.12)
            key_bone_rot(pb["LowerArm.R"], f_end, 0.14)
            key_bone_rot(pb["Chest"], 1, 0.0, 0.0, 0.0)
            key_bone_rot(pb["Chest"], f_wind, 0.08, -twist, 0.0)
            key_bone_rot(pb["Chest"], f_snap, -0.14, twist, 0.0)
            key_bone_rot(pb["Chest"], f_end, 0.0, 0.0, 0.0)
        return fn

    add_action(arm_obj, "Attack_1", 14, make_attack(1.85, -0.85, 0.35, 14))
    add_action(arm_obj, "Attack_2", 14, make_attack(1.35, -1.05, -0.38, 14))
    add_action(arm_obj, "Attack_3", 18, make_attack(2.15, -1.25, 0.45, 18))
    add_action(arm_obj, "Attack_Heavy", 20, make_attack(2.35, -1.35, 0.52, 20))

    def bow_draw(pb, _act):
        for f in (1, 16):
            key_bone_rot(pb["UpperArm.L"], f, 1.48, 0.0, 0.0)
            key_bone_rot(pb["UpperArm.R"], f, 1.25 if f == 1 else 1.38, 0.0, 0.0)
    add_action(arm_obj, "Bow_Draw", 16, bow_draw)

    def cast(pb, _act):
        key_bone_rot(pb["UpperArm.R"], 1, 0.0)
        key_bone_rot(pb["UpperArm.R"], 6, 1.85)
        key_bone_rot(pb["UpperArm.R"], 15, 0.35)
        key_bone_rot(pb["UpperArm.L"], 1, 0.0)
        key_bone_rot(pb["UpperArm.L"], 6, 1.45)
        key_bone_rot(pb["UpperArm.L"], 15, 0.2)
    add_action(arm_obj, "Cast_Magic", 15, cast)

    def block(pb, _act):
        for f in (1, 10):
            key_bone_rot(pb["UpperArm.L"], f, 1.15, 0.25, 0.0)
            key_bone_rot(pb["LowerArm.L"], f, 0.15, 0.0, -0.65)
    add_action(arm_obj, "Block_Hold", 10, block)

    def hit(pb, _act):
        key_bone_rot(pb["Spine"], 1, 0.0)
        key_bone_rot(pb["Spine"], 4, -0.42)
        key_bone_rot(pb["Spine"], 10, 0.0)
        key_bone_rot(pb["Head"], 4, -0.32)
        key_bone_rot(pb["Head"], 10, 0.0)
    add_action(arm_obj, "Hit_Stagger", 10, hit)
    add_action(arm_obj, "Hit_Front", 8, hit)

    def hit_back(pb, _act):
        key_bone_rot(pb["Spine"], 1, 0.0)
        key_bone_rot(pb["Spine"], 3, 0.36)
        key_bone_rot(pb["Spine"], 8, 0.0)
    add_action(arm_obj, "Hit_Back", 8, hit_back)

    def death(pb, _act):
        key_bone_rot(pb["Hips"], 1, 0.0)
        key_bone_rot(pb["Hips"], 10, -0.82)
        key_bone_rot(pb["Hips"], 20, -1.52)
    add_action(arm_obj, "Death", 20, death)


def build_viking(do_reset=True):
    if do_reset:
        reset_scene()
    bones = humanoid_bones_def()
    bnames = [b[0] for b in bones]
    bi = {n: i for i, n in enumerate(bnames)}

    m_tunic = make_pbr_material("vk_tunic", (108, 72, 46), roughness=0.86, pattern="chainmail", size=128, seed=11)
    m_cape = make_pbr_material("vk_cape", (138, 40, 34), roughness=0.92, pattern="fur", size=128, seed=12)
    m_skin = make_pbr_material("vk_skin", (216, 172, 134), roughness=0.70, pattern="noise", size=128, seed=13)
    m_beard = make_pbr_material("vk_beard", (158, 92, 40), roughness=0.90, pattern="fur", size=128, seed=14)
    m_leather = make_pbr_material("vk_leather", (68, 46, 28), roughness=0.76, pattern="noise", size=128, seed=15)
    m_metal = make_pbr_material("vk_iron", (152, 160, 172), roughness=0.38, metallic=0.78, pattern="chainmail", size=128, seed=16)

    arm = create_armature("Viking_Rig", bones)
    obj = new_mesh_obj("Viking_Body")
    attach_mesh_to_armature(obj, arm, bnames)

    bm = bmesh.new()
    dl = bm.verts.layers.deform.verify()

    # Torso, pauldrons, belt & tunic skirt
    add_bm_box(bm, (0.0, 0.0, 1.32), (0.50, 0.30, 0.38), bevel=0.04, mat_index=0, taper_top=1.1, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, 0.0, 1.07), (0.44, 0.27, 0.22), bevel=0.03, mat_index=0, vgroup_layer=dl, vgroup_idx=bi["Spine"])
    add_bm_box(bm, (0.0, 0.0, 0.94), (0.48, 0.31, 0.09), bevel=0.015, mat_index=4, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    add_bm_box(bm, (0.0, 0.16, 0.94), (0.12, 0.05, 0.10), bevel=0.01, mat_index=5, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    add_bm_box(bm, (0.0, 0.0, 0.80), (0.46, 0.29, 0.20), bevel=0.025, mat_index=0, taper_top=0.92, vgroup_layer=dl, vgroup_idx=bi["Hips"])
    # Pauldrons
    add_bm_box(bm, (-0.31, 0.0, 1.43), (0.20, 0.24, 0.16), rot_euler=(0.0, 0.25, 0.0), bevel=0.03, mat_index=4, vgroup_layer=dl, vgroup_idx=bi["Shoulder.L"])
    add_bm_box(bm, (0.31, 0.0, 1.43), (0.20, 0.24, 0.16), rot_euler=(0.0, -0.25, 0.0), bevel=0.03, mat_index=4, vgroup_layer=dl, vgroup_idx=bi["Shoulder.R"])
    # Fur collar + flowing Norse cape weighted to Cape bone for secondary spring sway
    add_bm_box(bm, (0.0, -0.02, 1.47), (0.60, 0.36, 0.12), bevel=0.035, mat_index=4, vgroup_layer=dl, vgroup_idx=bi["Chest"])
    add_bm_box(bm, (0.0, -0.20, 0.98), (0.56, 0.07, 0.88), rot_euler=(0.10, 0.0, 0.0), bevel=0.018, mat_index=1, taper_top=0.82, vgroup_layer=dl, vgroup_idx=bi["Cape"])

    # Head, nose, brow & braided Norse beard
    add_bm_cyl(bm, (0.0, 0.0, 1.54), 0.10, 0.09, 0.12, segs=8, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Neck"])
    add_bm_box(bm, (0.0, 0.01, 1.70), (0.31, 0.31, 0.33), bevel=0.055, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 0.17, 1.70), (0.06, 0.07, 0.09), bevel=0.01, mat_index=2, vgroup_layer=dl, vgroup_idx=bi["Head"])
    # Beard & braids
    add_bm_box(bm, (0.0, 0.13, 1.57), (0.28, 0.15, 0.16), bevel=0.03, mat_index=3, taper_top=1.1, vgroup_layer=dl, vgroup_idx=bi["Head"])
    add_bm_box(bm, (0.0, 0.15, 1.44), (0.14, 0.10, 0.18), bevel=0.02, mat_index=3, taper_top=0.65, vgroup_layer=dl, vgroup_idx=bi["Head"])
    # Hair cap
    add_bm_box(bm, (0.0, -0.02, 1.81), (0.33, 0.33, 0.12), bevel=0.035, mat_index=3, vgroup_layer=dl, vgroup_idx=bi["Head"])

    # Arms, bracers & hands
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        add_bm_cyl(bm, (sgn * 0.34, 0.0, 1.26), 0.08, 0.095, 0.30, segs=8, mat_index=0, vgroup_layer=dl, vgroup_idx=bi[f"UpperArm.{side}"])
        add_bm_cyl(bm, (sgn * 0.40, 0.02, 0.99), 0.07, 0.082, 0.28, segs=8, mat_index=4, vgroup_layer=dl, vgroup_idx=bi[f"LowerArm.{side}"])
        add_bm_box(bm, (sgn * 0.43, 0.06, 0.80), (0.11, 0.11, 0.13), bevel=0.025, mat_index=2, vgroup_layer=dl, vgroup_idx=bi[f"Hand.{side}"])

    # Legs & fur-rimmed boots
    for side, sgn in (("L", -1.0), ("R", 1.0)):
        add_bm_cyl(bm, (sgn * 0.14, 0.0, 0.66), 0.095, 0.115, 0.42, segs=8, mat_index=4, vgroup_layer=dl, vgroup_idx=bi[f"UpperLeg.{side}"])
        add_bm_cyl(bm, (sgn * 0.15, -0.01, 0.30), 0.085, 0.095, 0.38, segs=8, mat_index=4, vgroup_layer=dl, vgroup_idx=bi[f"LowerLeg.{side}"])
        add_bm_box(bm, (sgn * 0.15, 0.05, 0.07), (0.15, 0.28, 0.14), bevel=0.025, mat_index=4, vgroup_layer=dl, vgroup_idx=bi[f"Foot.{side}"])

    finalize_bmesh(obj, bm, [m_tunic, m_cape, m_skin, m_beard, m_leather, m_metal], smooth=False)
    add_humanoid_animations(arm)
    export_glb("characters/viking.glb", [arm, obj])
    return arm, obj


def build_weapons(do_reset=True):
    if do_reset:
        reset_scene()

    # 1. Bearded Norse Axe (grip origin at 0,0,0; blade points forward +Y -> Godot -Z)
    m_wood = make_material("axe_wood", (118, 78, 44), roughness=0.86, pattern="wood", seed=21)
    m_iron = make_material("axe_iron", (166, 172, 184), roughness=0.38, metallic=0.78, pattern="noise", seed=22)
    m_wrap = make_material("axe_wrap", (92, 60, 34), roughness=0.9, pattern="noise", seed=23)
    axe = new_mesh_obj("WeaponAxe")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.32), 0.024, 0.028, 0.88, segs=7, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.02), 0.031, 0.031, 0.22, segs=7, mat_index=2)
    add_bm_box(bm, (0.0, 0.08, 0.66), (0.055, 0.18, 0.14), bevel=0.01, mat_index=1)
    add_bm_box(bm, (0.0, 0.21, 0.62), (0.032, 0.14, 0.28), bevel=0.008, mat_index=1, taper_top=0.75)
    add_bm_box(bm, (0.0, -0.07, 0.66), (0.055, 0.08, 0.09), bevel=0.01, mat_index=1)
    finalize_bmesh(bm=bm, obj=axe, materials=[m_wood, m_iron, m_wrap])
    export_glb("weapons/weapon_axe.glb", [axe])

    # 2. Planked Round Shield with iron rim & boss
    if do_reset:
        reset_scene()
    m_plank = make_material("sh_plank", (152, 98, 52), roughness=0.84, pattern="planks", seed=24)
    m_rim = make_material("sh_rim", (142, 148, 158), roughness=0.45, metallic=0.72, pattern="noise", seed=25)
    m_paint = make_material("sh_paint", (156, 42, 34), roughness=0.75, pattern="noise", seed=26)
    sh = new_mesh_obj("ShieldRound")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.06, 0.0), 0.38, 0.38, 0.05, segs=16, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=0)
    add_bm_cyl(bm, (0.0, 0.085, 0.0), 0.32, 0.32, 0.02, segs=16, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=2)
    add_bm_cyl(bm, (0.0, 0.11, 0.0), 0.10, 0.06, 0.07, segs=10, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=1)
    # Iron rim brackets
    for i in range(4):
        ang = i * math.pi * 0.5
        add_bm_box(bm, (math.cos(ang) * 0.37, 0.06, math.sin(ang) * 0.37), (0.07, 0.075, 0.07), rot_euler=(0.0, -ang, 0.0), bevel=0.008, mat_index=1)
    finalize_bmesh(sh, bm, [m_plank, m_rim, m_paint])
    export_glb("weapons/shield_round.glb", [sh])

    # 3. Viking Horned Spangenhelm
    if do_reset:
        reset_scene()
    m_helm = make_material("hm_iron", (158, 168, 182), roughness=0.38, metallic=0.80, pattern="noise", seed=27)
    m_horn = make_material("hm_horn", (226, 212, 178), roughness=0.68, pattern="bone", seed=28)
    m_band = make_material("hm_bronze", (196, 152, 74), roughness=0.45, metallic=0.65, pattern="noise", seed=29)
    hm = new_mesh_obj("HelmViking")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.16), 0.21, 0.17, 0.20, segs=10, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.08), 0.225, 0.225, 0.06, segs=10, mat_index=2)
    add_bm_box(bm, (0.0, 0.20, 0.03), (0.045, 0.04, 0.14), bevel=0.006, mat_index=2)
    # Curved horns
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (sgn * 0.24, 0.0, 0.19), 0.052, 0.035, 0.16, segs=7, rot_euler=(0.0, sgn * 1.15, 0.0), mat_index=1)
        add_bm_cyl(bm, (sgn * 0.34, 0.03, 0.29), 0.035, 0.012, 0.18, segs=7, rot_euler=(-0.15, sgn * 0.45, 0.0), mat_index=1)
    finalize_bmesh(hm, bm, [m_helm, m_horn, m_band])
    export_glb("weapons/helm_viking.glb", [hm])


def build_all():
    build_viking(True)
    build_weapons(True)


if __name__ == "__main__":
    build_all()
