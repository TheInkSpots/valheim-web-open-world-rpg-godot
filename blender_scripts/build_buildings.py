"""Build sculpted low-poly Valheim crafting stations, processing machines, Beehive, & furniture.

Every piece has origin at bottom center (0, 0, 0) and fits BuildPieceData.size (W x H x D).
Exports into assets/models/buildings/{stations,processors,furniture}/*.glb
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
    export_glb,
)


def build_stations():
    # 1. Workbench (2.0 x 1.1 x 1.1)
    reset_scene()
    m_wood = make_material("wb_wood", (152, 102, 58), roughness=0.86, pattern="wood", seed=101)
    m_dark = make_material("wb_dark", (98, 66, 38), roughness=0.90, pattern="wood", seed=102)
    m_iron = make_material("wb_iron", (128, 134, 144), roughness=0.45, metallic=0.72, seed=103)
    obj = new_mesh_obj("Workbench")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.86), (1.96, 1.04, 0.14), bevel=0.02, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 0.30), (1.76, 0.86, 0.09), bevel=0.015, mat_index=1)
    for sx in (-0.82, 0.82):
        for sy in (-0.40, 0.40):
            add_bm_box(bm, (sx, sy, 0.42), (0.14, 0.14, 0.84), bevel=0.015, mat_index=1)
    # Vise, mallet & saw on top
    add_bm_box(bm, (-0.72, 0.56, 0.82), (0.34, 0.12, 0.22), bevel=0.015, mat_index=2)
    add_bm_cyl(bm, (-0.72, 0.68, 0.82), 0.025, 0.025, 0.22, segs=6, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=2)
    add_bm_box(bm, (0.55, 0.05, 0.98), (0.34, 0.14, 0.10), bevel=0.01, mat_index=2)
    add_bm_cyl(bm, (0.30, 0.05, 0.97), 0.03, 0.03, 0.38, segs=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=1)
    finalize_bmesh(obj, bm, [m_wood, m_dark, m_iron])
    export_glb("buildings/stations/workbench.glb", [obj])

    # 2. Forge (1.6 x 1.2 x 1.2)
    reset_scene()
    m_stone = make_material("fg_stone", (104, 102, 100), roughness=0.92, pattern="stone", seed=104)
    m_coal = make_material("fg_coal", (44, 34, 30), roughness=0.95, emission_rgb=(255, 98, 28), emission_strength=1.5, seed=105)
    m_anvil = make_material("fg_anvil", (96, 100, 110), roughness=0.42, metallic=0.80, seed=106)
    obj = new_mesh_obj("Forge")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.42), (1.56, 1.16, 0.84), bevel=0.03, mat_index=0)
    add_bm_box(bm, (-0.30, 0.0, 0.90), (0.86, 0.86, 0.14), bevel=0.02, mat_index=1)
    # Back chimney hood
    add_bm_box(bm, (-0.30, -0.44, 1.04), (0.96, 0.28, 0.44), bevel=0.02, mat_index=0)
    # Anvil horn on +X side
    add_bm_box(bm, (0.50, 0.0, 0.96), (0.42, 0.28, 0.24), bevel=0.02, mat_index=2)
    add_bm_cyl(bm, (0.76, 0.0, 1.00), 0.10, 0.03, 0.28, segs=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=2)
    finalize_bmesh(obj, bm, [m_stone, m_coal, m_anvil])
    export_glb("buildings/stations/forge.glb", [obj])

    # 3. Cauldron (1.1 x 0.9 x 1.1)
    reset_scene()
    m_iron = make_material("cl_iron", (52, 54, 60), roughness=0.48, metallic=0.78, seed=107)
    m_soup = make_material("cl_soup", (142, 92, 38), roughness=0.32, emission_rgb=(180, 100, 30), emission_strength=0.45, seed=108)
    obj = new_mesh_obj("Cauldron")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.34), 0.38, 0.48, 0.56, segs=12, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.62), 0.52, 0.52, 0.08, segs=12, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.59), 0.43, 0.43, 0.06, segs=10, mat_index=1)
    for i in range(3):
        ang = i * (math.tau / 3.0)
        add_bm_cyl(bm, (math.cos(ang) * 0.44, math.sin(ang) * 0.44, 0.46), 0.04, 0.03, 0.92, segs=6, rot_euler=(math.sin(ang) * 0.28, -math.cos(ang) * 0.28, 0.0), mat_index=0)
    finalize_bmesh(obj, bm, [m_iron, m_soup])
    export_glb("buildings/stations/cauldron.glb", [obj])

    # 4. Stonecutter (1.5 x 1.1 x 1.0)
    reset_scene()
    m_wood = make_material("sc_wood", (134, 92, 52), roughness=0.88, pattern="wood", seed=109)
    m_stone = make_material("sc_wheel", (164, 166, 174), roughness=0.85, pattern="stone", seed=110)
    obj = new_mesh_obj("Stonecutter")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.40), (1.42, 0.92, 0.80), bevel=0.025, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.90), 0.36, 0.36, 0.16, segs=12, rot_euler=(math.pi * 0.5, 0.0, 0.0), mat_index=1)
    add_bm_box(bm, (-0.55, 0.0, 0.90), (0.14, 0.72, 0.28), bevel=0.015, mat_index=0)
    add_bm_box(bm, (0.55, 0.0, 0.90), (0.14, 0.72, 0.28), bevel=0.015, mat_index=0)
    finalize_bmesh(obj, bm, [m_wood, m_stone])
    export_glb("buildings/stations/stonecutter.glb", [obj])

    # 5. Black Forge (1.8 x 1.3 x 1.3)
    reset_scene()
    m_marble = make_material("bf_marble", (46, 48, 58), roughness=0.65, pattern="stone", seed=111)
    m_brass = make_material("bf_brass", (184, 148, 72), roughness=0.38, metallic=0.82, seed=112)
    m_rune = make_material("bf_rune", (168, 76, 255), roughness=0.25, emission_rgb=(168, 76, 255), emission_strength=1.9, seed=113)
    obj = new_mesh_obj("BlackForge")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.36), (1.76, 1.24, 0.72), bevel=0.04, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 0.76), (1.52, 1.00, 0.12), bevel=0.02, mat_index=1)
    add_bm_box(bm, (0.0, 0.0, 1.02), (0.88, 0.62, 0.44), bevel=0.03, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 0.78), (1.58, 0.18, 0.06), mat_index=2)
    add_bm_cyl(bm, (-0.64, 0.0, 1.04), 0.12, 0.04, 0.36, segs=6, rot_euler=(0.0, -math.pi * 0.5, 0.0), mat_index=1)
    finalize_bmesh(obj, bm, [m_marble, m_brass, m_rune])
    export_glb("buildings/stations/black_forge.glb", [obj])

    # 6. Artisan Table (1.8 x 1.1 x 1.2)
    reset_scene()
    m_wood = make_material("at_wood", (116, 134, 152), roughness=0.82, pattern="wood", seed=114)
    m_map = make_material("at_map", (212, 206, 182), roughness=0.78, seed=115)
    m_tear = make_material("at_tear", (102, 218, 255), roughness=0.2, emission_rgb=(102, 218, 255), emission_strength=2.0, seed=116)
    obj = new_mesh_obj("ArtisanTable")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.84), (1.76, 1.14, 0.12), bevel=0.02, mat_index=0)
    for sx in (-0.74, 0.74):
        for sy in (-0.44, 0.44):
            add_bm_box(bm, (sx, sy, 0.40), (0.14, 0.14, 0.80), bevel=0.015, mat_index=0)
    add_bm_box(bm, (-0.18, 0.0, 0.92), (0.96, 0.72, 0.04), mat_index=1)
    add_bm_cyl(bm, (0.56, 0.0, 1.06), 0.12, 0.02, 0.28, segs=6, mat_index=2)
    finalize_bmesh(obj, bm, [m_wood, m_map, m_tear])
    export_glb("buildings/stations/artisan_table.glb", [obj])

    # 7. Cooking Station (1.1 x 0.9 x 0.7)
    reset_scene()
    m_wood = make_material("cs_wood", (134, 88, 48), roughness=0.88, pattern="wood", seed=117)
    m_iron = make_material("cs_iron", (76, 80, 88), roughness=0.45, metallic=0.80, seed=118)
    obj = new_mesh_obj("CookingStation")
    bm = bmesh.new()
    for sx in (-0.46, 0.46):
        add_bm_cyl(bm, (sx, -0.14, 0.40), 0.045, 0.035, 0.86, segs=6, rot_euler=(0.34, 0.0, 0.0), mat_index=0)
        add_bm_cyl(bm, (sx, 0.14, 0.40), 0.045, 0.035, 0.86, segs=6, rot_euler=(-0.34, 0.0, 0.0), mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.72), 0.035, 0.035, 1.06, segs=6, rot_euler=(0.0, math.pi * 0.5, 0.0), mat_index=0)
    for hx in (-0.22, 0.22):
        add_bm_cyl(bm, (hx, 0.0, 0.65), 0.018, 0.018, 0.16, segs=6, mat_index=1)
        add_bm_box(bm, (hx, 0.0, 0.56), (0.08, 0.03, 0.03), mat_index=1)
    finalize_bmesh(obj, bm, [m_wood, m_iron])
    export_glb("buildings/stations/cooking_station.glb", [obj])


def build_processors():
    # 1. Charcoal Kiln (1.8 x 2.2 x 1.8)
    reset_scene()
    m_stone = make_material("kl_stone", (102, 98, 94), roughness=0.92, pattern="stone", seed=121)
    m_iron = make_material("kl_iron", (58, 56, 54), roughness=0.52, metallic=0.75, seed=122)
    m_glow = make_material("kl_glow", (255, 112, 32), roughness=0.25, emission_rgb=(255, 112, 32), emission_strength=1.8, seed=123)
    obj = new_mesh_obj("CharcoalKiln")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.65), 0.88, 0.78, 1.30, segs=10, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 1.56), 0.78, 0.36, 0.56, segs=10, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 2.02), 0.28, 0.24, 0.42, segs=8, mat_index=0)
    add_bm_box(bm, (0.0, 0.84, 0.46), (0.62, 0.16, 0.76), bevel=0.02, mat_index=1)
    add_bm_box(bm, (0.0, 0.90, 0.36), (0.34, 0.06, 0.26), mat_index=2)
    finalize_bmesh(obj, bm, [m_stone, m_iron, m_glow])
    export_glb("buildings/processors/charcoal_kiln.glb", [obj])

    # 2. Smelter (2.0 x 2.1 x 2.0)
    reset_scene()
    m_brick = make_material("sm_brick", (122, 86, 72), roughness=0.90, pattern="stone", seed=124)
    m_iron = make_material("sm_iron", (64, 66, 72), roughness=0.45, metallic=0.78, seed=125)
    m_glow = make_material("sm_glow", (255, 96, 20), roughness=0.2, emission_rgb=(255, 96, 20), emission_strength=2.2, seed=126)
    obj = new_mesh_obj("Smelter")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.75), (1.88, 1.72, 1.50), bevel=0.06, mat_index=0, taper_top=0.86)
    add_bm_cyl(bm, (0.0, -0.20, 1.82), 0.44, 0.34, 0.72, segs=8, mat_index=0)
    add_bm_box(bm, (0.0, 0.86, 0.48), (0.72, 0.36, 0.56), bevel=0.02, mat_index=1)
    add_bm_box(bm, (0.0, 0.98, 0.42), (0.48, 0.14, 0.32), mat_index=2)
    # Front ore chute
    add_bm_box(bm, (-0.52, 0.92, 1.10), (0.46, 0.36, 0.32), bevel=0.02, mat_index=1)
    finalize_bmesh(obj, bm, [m_brick, m_iron, m_glow])
    export_glb("buildings/processors/smelter.glb", [obj])

    # 3. Blast Furnace (2.2 x 2.6 x 2.2)
    reset_scene()
    m_iron = make_material("bl_iron", (68, 72, 82), roughness=0.52, metallic=0.82, pattern="stone", seed=127)
    m_band = make_material("bl_band", (44, 46, 52), roughness=0.38, metallic=0.88, seed=128)
    m_glow = make_material("bl_glow", (255, 134, 34), roughness=0.2, emission_rgb=(255, 134, 34), emission_strength=2.4, seed=129)
    obj = new_mesh_obj("BlastFurnace")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 0.92), 1.06, 0.84, 1.84, segs=10, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 2.20), 0.52, 0.40, 0.82, segs=8, mat_index=1)
    for zz in (0.42, 1.12, 1.72):
        add_bm_cyl(bm, (0.0, 0.0, zz), 1.02 - zz * 0.08, 1.02 - zz * 0.08, 0.12, segs=10, mat_index=1)
    add_bm_box(bm, (0.0, 0.96, 0.54), (0.64, 0.24, 0.58), bevel=0.02, mat_index=2)
    finalize_bmesh(obj, bm, [m_iron, m_band, m_glow])
    export_glb("buildings/processors/blast_furnace.glb", [obj])

    # 4. Spinning Wheel (1.4 x 1.4 x 1.0)
    reset_scene()
    m_wood = make_material("sp_wood", (164, 118, 66), roughness=0.86, pattern="wood", seed=130)
    m_dark = make_material("sp_dark", (102, 70, 38), roughness=0.88, pattern="wood", seed=131)
    obj = new_mesh_obj("SpinningWheel")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.52), (1.28, 0.72, 0.14), bevel=0.02, mat_index=0)
    for sx in (-0.50, 0.50):
        for sy in (-0.28, 0.28):
            add_bm_box(bm, (sx, sy, 0.26), (0.10, 0.10, 0.52), bevel=0.01, mat_index=1)
    add_bm_box(bm, (-0.36, 0.0, 0.90), (0.12, 0.42, 0.70), bevel=0.015, mat_index=1)
    add_bm_cyl(bm, (0.36, 0.0, 0.88), 0.10, 0.08, 0.46, segs=8, mat_index=0)
    finalize_bmesh(obj, bm, [m_wood, m_dark])
    export_glb("buildings/processors/spinning_wheel.glb", [obj])

    # 5. Windmill Tower (2.4 x 4.2 x 2.4 — rotating blades driven by ProcessingStation._rotor_node)
    reset_scene()
    m_stone = make_material("wm_stone", (152, 146, 136), roughness=0.90, pattern="stone", seed=132)
    m_wood = make_material("wm_wood", (128, 92, 56), roughness=0.86, pattern="wood", seed=133)
    m_roof = make_material("wm_roof", (92, 68, 44), roughness=0.92, pattern="thatch", seed=134)
    obj = new_mesh_obj("Windmill")
    bm = bmesh.new()
    add_bm_cyl(bm, (0.0, 0.0, 1.35), 1.18, 0.88, 2.70, segs=8, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 3.05), 0.92, 0.86, 0.90, segs=8, mat_index=1)
    add_bm_cyl(bm, (0.0, 0.0, 3.85), 1.06, 0.18, 0.72, segs=8, mat_index=2)
    add_bm_box(bm, (0.0, 1.06, 0.65), (0.72, 0.24, 1.30), bevel=0.02, mat_index=1)
    finalize_bmesh(obj, bm, [m_stone, m_wood, m_roof])
    export_glb("buildings/processors/windmill.glb", [obj])

    # 6. Beehive (0.95 x 1.15 x 0.95)
    reset_scene()
    m_straw = make_material("bh_straw", (222, 178, 56), roughness=0.92, pattern="thatch", seed=135)
    m_wood = make_material("bh_wood", (128, 86, 48), roughness=0.88, pattern="wood", seed=136)
    m_hole = make_material("bh_hole", (42, 30, 18), roughness=0.98, seed=137)
    obj = new_mesh_obj("Beehive")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.22), (0.76, 0.76, 0.10), bevel=0.015, mat_index=1)
    for sx in (-0.30, 0.30):
        for sy in (-0.30, 0.30):
            add_bm_box(bm, (sx, sy, 0.11), (0.10, 0.10, 0.22), mat_index=1)
    add_bm_cyl(bm, (0.0, 0.0, 0.42), 0.42, 0.40, 0.30, segs=10, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.68), 0.40, 0.30, 0.24, segs=10, mat_index=0)
    add_bm_cyl(bm, (0.0, 0.0, 0.92), 0.28, 0.12, 0.24, segs=10, mat_index=0)
    add_bm_box(bm, (0.0, 0.40, 0.38), (0.18, 0.06, 0.14), mat_index=2)
    finalize_bmesh(obj, bm, [m_straw, m_wood, m_hole])
    export_glb("buildings/processors/beehive.glb", [obj])


def build_furniture():
    # 1. Wooden Chest (1.2 x 0.75 x 0.75)
    reset_scene()
    m_wood = make_material("ch_wood", (134, 88, 46), roughness=0.86, pattern="planks", seed=141)
    m_iron = make_material("ch_iron", (76, 80, 88), roughness=0.42, metallic=0.80, seed=142)
    obj = new_mesh_obj("WoodChest")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.26), (1.14, 0.70, 0.52), bevel=0.02, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 0.60), (1.18, 0.74, 0.20), bevel=0.05, mat_index=0, taper_top=0.82)
    for sx in (-0.42, 0.42):
        add_bm_box(bm, (sx, 0.0, 0.39), (0.08, 0.76, 0.72), bevel=0.01, mat_index=1)
    add_bm_box(bm, (0.0, 0.38, 0.50), (0.12, 0.06, 0.16), mat_index=1)
    finalize_bmesh(obj, bm, [m_wood, m_iron])
    export_glb("buildings/furniture/wood_chest.glb", [obj])

    # 2. Viking Bed (1.2 x 0.65 x 2.2)
    reset_scene()
    m_wood = make_material("bd_wood", (132, 86, 48), roughness=0.88, pattern="wood", seed=143)
    m_blanket = make_material("bd_wool", (158, 56, 44), roughness=0.95, pattern="fur", seed=144)
    m_pillow = make_material("bd_fur", (206, 198, 182), roughness=0.95, pattern="fur", seed=145)
    obj = new_mesh_obj("VikingBed")
    bm = bmesh.new()
    add_bm_box(bm, (0.0, 0.0, 0.24), (1.14, 2.12, 0.32), bevel=0.02, mat_index=0)
    add_bm_box(bm, (0.0, -1.04, 0.46), (1.18, 0.10, 0.72), bevel=0.02, mat_index=0)
    add_bm_box(bm, (0.0, 0.18, 0.44), (1.02, 1.56, 0.16), bevel=0.04, mat_index=1)
    add_bm_box(bm, (0.0, -0.74, 0.46), (0.86, 0.38, 0.18), bevel=0.05, mat_index=2)
    finalize_bmesh(obj, bm, [m_wood, m_blanket, m_pillow])
    export_glb("buildings/furniture/bed.glb", [obj])

    # 3. Campfire (1.1 x 0.45 x 1.1)
    reset_scene()
    m_stone = make_material("cf_stone", (128, 126, 124), roughness=0.94, pattern="stone", seed=146)
    m_log = make_material("cf_log", (72, 46, 30), roughness=0.95, pattern="wood", seed=147)
    obj = new_mesh_obj("Campfire")
    bm = bmesh.new()
    for i in range(8):
        ang = i * (math.tau / 8.0)
        add_bm_box(bm, (math.cos(ang) * 0.46, math.sin(ang) * 0.46, 0.12), (0.26, 0.24, 0.24), rot_euler=(0.1, 0.0, ang), bevel=0.05, mat_index=0)
    for ang in (0.4, 1.9, -0.7):
        add_bm_cyl(bm, (0.0, 0.0, 0.18), 0.07, 0.06, 0.68, segs=6, rot_euler=(1.15, 0.0, ang), mat_index=1)
    finalize_bmesh(obj, bm, [m_stone, m_log])
    export_glb("buildings/furniture/campfire.glb", [obj])

    # 4. Runic Portal (2.2 x 2.8 x 0.5)
    reset_scene()
    m_wood = make_material("pt_wood", (112, 74, 42), roughness=0.88, pattern="wood", seed=148)
    m_rune = make_material("pt_rune", (255, 118, 38), roughness=0.2, emission_rgb=(255, 118, 38), emission_strength=2.2, seed=149)
    obj = new_mesh_obj("RunicPortal")
    bm = bmesh.new()
    add_bm_box(bm, (-0.86, 0.0, 1.25), (0.42, 0.44, 2.50), bevel=0.05, mat_index=0)
    add_bm_box(bm, (0.86, 0.0, 1.25), (0.42, 0.44, 2.50), bevel=0.05, mat_index=0)
    add_bm_box(bm, (0.0, 0.0, 2.54), (2.18, 0.48, 0.44), bevel=0.06, mat_index=0)
    add_bm_box(bm, (-0.86, 0.23, 1.35), (0.14, 0.04, 1.65), mat_index=1)
    add_bm_box(bm, (0.86, 0.23, 1.35), (0.14, 0.04, 1.65), mat_index=1)
    finalize_bmesh(obj, bm, [m_wood, m_rune])
    export_glb("buildings/furniture/portal.glb", [obj])


def build_all():
    build_stations()
    build_processors()
    build_furniture()


if __name__ == "__main__":
    build_all()
