"""Build deterministic modular dungeon kit props for Burial Chambers & Sunken Crypts.

Exports into assets/models/dungeons/*.glb:
- burial_entrance.glb
- sunken_crypt_entrance.glb
- muddy_scrap_pile.glb
- surtling_pedestal.glb
- evil_bone_pile.glb
- dungeon_door.glb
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
    make_pbr_material,
    new_mesh_obj,
    add_bm_box,
    add_bm_cyl,
    finalize_bmesh,
    export_glb,
)


def build_burial_entrance():
    reset_scene()
    m_stone = make_pbr_material("bc_stone", (104, 108, 104), roughness=0.90, pattern="stone", size=64, seed=201)
    m_moss = make_pbr_material("bc_moss", (68, 92, 54), roughness=0.94, pattern="noise", size=64, seed=202)
    m_dark = make_pbr_material("bc_dark", (18, 20, 22), roughness=0.96, pattern="noise", size=64, seed=203)
    obj = new_mesh_obj("BurialEntrance")
    bm = bmesh.new()
    # Mound base & stone slabs (-0.8m skirt below y=0)
    add_bm_cyl(bm, (0.0, 0.35, 1.15), 3.4, 2.2, 3.0, segs=9, mat_index=1)
    add_bm_box(bm, (0.0, 0.25, -0.4), (5.2, 4.4, 0.8), bevel=0.08, mat_index=0)
    # Dolmen doorway pillars + lintel
    add_bm_box(bm, (-1.05, 1.85, 1.2), (0.68, 1.1, 2.5), bevel=0.05, mat_index=0)
    add_bm_box(bm, (1.05, 1.85, 1.2), (0.68, 1.1, 2.5), bevel=0.05, mat_index=0)
    add_bm_box(bm, (0.0, 1.82, 2.68), (3.1, 1.35, 0.62), bevel=0.06, mat_index=0)
    add_bm_box(bm, (0.0, 1.65, 1.18), (1.42, 0.42, 2.3), mat_index=2)
    finalize_bmesh(obj, bm, [m_stone, m_moss, m_dark], smooth=False)
    export_glb("dungeons/burial_entrance.glb", [obj])


def build_sunken_crypt_entrance():
    reset_scene()
    m_stone = make_pbr_material("sc_stone", (78, 86, 80), roughness=0.88, pattern="stone", size=64, seed=211)
    m_iron = make_pbr_material("sc_iron", (72, 76, 80), roughness=0.48, metallic=0.72, pattern="noise", size=64, seed=212)
    m_glow = make_pbr_material("sc_glow", (74, 212, 132), roughness=0.25, emission_rgb=(74, 212, 132), emission_strength=1.8, size=64, seed=213)
    obj = new_mesh_obj("SunkenCryptEntrance")
    bm = bmesh.new()
    # Heavy submerged plinth (-1.0m skirt)
    add_bm_box(bm, (0.0, 0.0, -0.5), (5.0, 5.2, 1.0), bevel=0.06, mat_index=0)
    add_bm_box(bm, (0.0, -0.35, 1.8), (4.2, 3.8, 3.6), bevel=0.10, mat_index=0)
    add_bm_box(bm, (-1.2, 1.75, 1.45), (0.75, 0.9, 2.9), bevel=0.05, mat_index=0)
    add_bm_box(bm, (1.2, 1.75, 1.45), (0.75, 0.9, 2.9), bevel=0.05, mat_index=0)
    add_bm_box(bm, (0.0, 1.75, 2.95), (3.4, 1.1, 0.55), bevel=0.05, mat_index=0)
    # Iron crypt grate bars
    for i in range(-3, 4):
        add_bm_cyl(bm, (i * 0.24, 1.88, 1.32), 0.032, 0.032, 2.55, segs=6, mat_index=1)
    add_bm_box(bm, (0.0, 1.88, 1.35), (1.7, 0.06, 0.08), mat_index=1)
    # Green swamp torches
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (sgn * 1.45, 2.25, 1.9), 0.06, 0.08, 0.65, segs=6, mat_index=1)
        add_bm_box(bm, (sgn * 1.45, 2.25, 2.32), (0.18, 0.18, 0.22), bevel=0.04, mat_index=2)
    finalize_bmesh(obj, bm, [m_stone, m_iron, m_glow], smooth=False)
    export_glb("dungeons/sunken_crypt_entrance.glb", [obj])


def build_muddy_scrap_pile():
    reset_scene()
    m_mud = make_pbr_material("mp_mud", (82, 68, 52), roughness=0.95, pattern="noise", size=64, seed=221)
    m_iron = make_pbr_material("mp_iron", (112, 92, 76), roughness=0.55, metallic=0.55, pattern="noise", size=64, seed=222)
    obj = new_mesh_obj("MuddyScrapPile")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 1.15), (2.7, 0.85, 2.3), bevel=0.14, mat_index=0)
    add_bm_box(bm, (-0.55, 0.36, 1.4), (0.85, 0.42, 0.72), rot_euler=(0.1, 0.2, 0.15), bevel=0.08, mat_index=1)
    add_bm_box(bm, (0.62, -0.32, 0.85), (0.95, 0.48, 0.82), rot_euler=(-0.1, -0.25, 0.1), bevel=0.08, mat_index=1)
    finalize_bmesh(obj, bm, [m_mud, m_iron], smooth=False)
    export_glb("dungeons/muddy_scrap_pile.glb", [obj])


def build_surtling_pedestal():
    reset_scene()
    m_stone = make_pbr_material("sp_stone", (112, 114, 118), roughness=0.86, pattern="stone", size=64, seed=231)
    m_core = make_pbr_material("sp_core", (255, 112, 34), roughness=0.22, emission_rgb=(255, 102, 24), emission_strength=2.2, size=64, seed=232)
    obj = new_mesh_obj("SurtlingPedestal")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.48), 0.38, 0.28, 0.96, segs=8, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 1.02), (0.58, 0.58, 0.16), bevel=0.03, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 1.32), (0.28, 0.28, 0.28), rot_euler=(0.45, 0.35, 0.6), bevel=0.06, mat_index=1)
    finalize_bmesh(obj, bm, [m_stone, m_core], smooth=False)
    export_glb("dungeons/surtling_pedestal.glb", [obj])


def build_evil_bone_pile():
    reset_scene()
    m_bone = make_pbr_material("eb_bone", (212, 202, 178), roughness=0.72, pattern="bone", size=64, seed=241)
    m_glow = make_pbr_material("eb_glow", (162, 68, 224), roughness=0.25, emission_rgb=(162, 68, 224), emission_strength=1.9, size=64, seed=242)
    obj = new_mesh_obj("EvilBonePile")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.30), 0.95, 0.45, 0.60, segs=8, mat_index=0)
    for i in range(6):
        ang = i * math.tau / 6.0
        add_bm_cyl(bm, (math.cos(ang) * 0.45, math.sin(ang) * 0.45, 0.58), 0.07, 0.04, 0.72, segs=5, rot_euler=(math.sin(ang) * 0.55, math.cos(ang) * 0.55, ang), mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 0.62), (0.34, 0.34, 0.34), bevel=0.07, mat_index=1)
    finalize_bmesh(obj, bm, [m_bone, m_glow], smooth=False)
    export_glb("dungeons/evil_bone_pile.glb", [obj])


def build_dungeon_door():
    reset_scene()
    m_wood = make_pbr_material("dd_wood", (96, 66, 40), roughness=0.88, pattern="planks", size=64, seed=251)
    m_iron = make_pbr_material("dd_iron", (96, 102, 110), roughness=0.45, metallic=0.75, pattern="noise", size=64, seed=252)
    obj = new_mesh_obj("DungeonDoor")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 1.15), (1.75, 0.14, 2.3), bevel=0.02, mat_index=0)
    for z in (0.45, 1.15, 1.85):
        add_bm_box(bm, (0.0, 0.0, z), (1.80, 0.18, 0.12), mat_index=1)
    finalize_bmesh(obj, bm, [m_wood, m_iron], smooth=False)
    export_glb("dungeons/dungeon_door.glb", [obj])


def build_frost_cave_entrance():
    reset_scene()
    m_stone = make_pbr_material("fc_stone", (96, 118, 138), roughness=0.86, pattern="stone", size=64, seed=261)
    m_ice = make_pbr_material("fc_ice", (168, 224, 248), roughness=0.22, emission_rgb=(90, 185, 240), emission_strength=0.65, size=64, seed=262)
    m_dark = make_pbr_material("fc_dark", (14, 22, 32), roughness=0.96, pattern="noise", size=64, seed=263)
    obj = new_mesh_obj("FrostCaveEntrance")
    bm = bmesh.new()
    # Frozen stone plinth (-0.9m skirt) and arched cave surround
    add_bm_box(bm, (0.0, 0.2, -0.45), (5.2, 4.6, 0.9), bevel=0.10, mat_index=0)
    add_bm_box(bm, (0.0, -0.5, 1.9), (4.6, 3.0, 3.8), bevel=0.20, mat_index=0)
    add_bm_box(bm, (-1.35, 1.45, 1.55), (0.95, 1.35, 3.1), bevel=0.12, mat_index=0)
    add_bm_box(bm, (1.35, 1.45, 1.55), (0.95, 1.35, 3.1), bevel=0.12, mat_index=0)
    add_bm_box(bm, (0.0, 1.45, 3.18), (3.8, 1.45, 0.72), bevel=0.14, mat_index=0)
    add_bm_box(bm, (0.0, 1.15, 1.35), (1.75, 0.45, 2.7), mat_index=2)
    # Hanging icicles along cave brow and glowing ice crystal braziers
    for ix, h in ((-0.7, 0.65), (-0.25, 0.85), (0.2, 0.58), (0.68, 0.78)):
        add_bm_cyl(bm, (ix, 1.85, 2.75 - h * 0.42), 0.10, 0.015, h, segs=5, mat_index=1)
    for sgn in (-1.0, 1.0):
        add_bm_cyl(bm, (sgn * 1.55, 2.15, 0.95), 0.26, 0.04, 1.45, segs=6, rot_euler=(0.08, sgn * -0.14, 0.0), mat_index=1)
    finalize_bmesh(obj, bm, [m_stone, m_ice, m_dark], smooth=False)
    export_glb("dungeons/frost_cave_entrance.glb", [obj])


def build_infested_mine_entrance():
    reset_scene()
    m_marble = make_pbr_material("im_marble", (46, 44, 58), roughness=0.58, metallic=0.12, pattern="stone", size=64, seed=271)
    m_brass = make_pbr_material("im_brass", (184, 142, 64), roughness=0.38, metallic=0.80, pattern="noise", size=64, seed=272)
    m_rune = make_pbr_material("im_rune", (176, 92, 255), roughness=0.22, emission_rgb=(176, 92, 255), emission_strength=2.0, size=64, seed=273)
    m_dark = make_pbr_material("im_dark", (16, 12, 24), roughness=0.96, pattern="noise", size=64, seed=274)
    obj = new_mesh_obj("InfestedMineEntrance")
    bm = bmesh.new()
    # Stepped Dvergr black marble plinth (-0.9m skirt) and portal frame
    add_bm_box(bm, (0.0, 0.1, -0.45), (5.4, 4.8, 0.9), bevel=0.06, mat_index=0)
    add_bm_box(bm, (0.0, -0.45, 2.0), (4.5, 3.2, 4.0), bevel=0.08, mat_index=0)
    add_bm_box(bm, (-1.28, 1.55, 1.65), (0.82, 1.25, 3.3), bevel=0.05, mat_index=0)
    add_bm_box(bm, (1.28, 1.55, 1.65), (0.82, 1.25, 3.3), bevel=0.05, mat_index=0)
    add_bm_box(bm, (0.0, 1.55, 3.32), (3.55, 1.35, 0.62), bevel=0.05, mat_index=0)
    add_bm_box(bm, (0.0, 1.25, 1.48), (1.72, 0.45, 2.9), mat_index=3)
    # Bronze trim bars & glowing violet rune sconces
    add_bm_box(bm, (0.0, 1.92, 3.05), (2.9, 0.14, 0.16), mat_index=1)
    for sgn in (-1.0, 1.0):
        add_bm_box(bm, (sgn * 0.95, 1.92, 1.55), (0.14, 0.14, 2.95), mat_index=1)
        add_bm_box(bm, (sgn * 1.45, 2.15, 2.05), (0.22, 0.22, 0.56), bevel=0.04, mat_index=2)
    finalize_bmesh(obj, bm, [m_marble, m_brass, m_rune, m_dark], smooth=False)
    export_glb("dungeons/infested_mine_entrance.glb", [obj])


def build_all():
    build_burial_entrance()
    build_sunken_crypt_entrance()
    build_muddy_scrap_pile()
    build_surtling_pedestal()
    build_evil_bone_pile()
    build_dungeon_door()
    build_frost_cave_entrance()
    build_infested_mine_entrance()


if __name__ == "__main__":
    build_all()
