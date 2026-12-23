"""Deterministically render 64x64 transparent isometric PNG icons for all 35 build pieces.

Uses existing GLB models in assets/models/ and writes crisp studio-lit icons directly
into assets/icons/build/<piece_id>.png. Safe for live Blender MCP (no read_factory_settings,
no selection-dependent UI ops, shader nodes looked up by type).
"""
import os
import sys
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from common_rig_utils import MODELS_ROOT, PROJECT_ROOT, reset_scene

ICONS_DIR = os.path.join(PROJECT_ROOT, "assets", "icons", "build")

PIECE_GLBS = {
    # Stations (6)
    "workbench": "buildings/stations/workbench.glb",
    "forge": "buildings/stations/forge.glb",
    "stonecutter": "buildings/stations/stonecutter.glb",
    "black_forge": "buildings/stations/black_forge.glb",
    "cauldron": "buildings/stations/cauldron.glb",
    "artisan_table": "buildings/stations/artisan_table.glb",
    "cooking_station": "buildings/stations/cooking_station.glb",
    # Upgrades (6)
    "chopping_block": "buildings/upgrades/chopping_block.glb",
    "tanning_rack": "buildings/upgrades/tanning_rack.glb",
    "forge_cooler": "buildings/upgrades/forge_cooler.glb",
    "smiths_anvil": "buildings/upgrades/smiths_anvil.glb",
    "black_forge_cooler": "buildings/upgrades/black_forge_cooler.glb",
    "spice_rack": "buildings/upgrades/spice_rack.glb",
    # Processors (6)
    "charcoal_kiln": "buildings/processors/charcoal_kiln.glb",
    "smelter": "buildings/processors/smelter.glb",
    "blast_furnace": "buildings/processors/blast_furnace.glb",
    "spinning_wheel": "buildings/processors/spinning_wheel.glb",
    "windmill": "buildings/processors/windmill.glb",
    "beehive": "buildings/processors/beehive.glb",
    # Structures & Roof (8)
    "wood_floor": "buildings/structures/wood_floor.glb",
    "wood_floor_1x1": "buildings/structures/wood_floor_1x1.glb",
    "wood_wall": "buildings/structures/wood_wall.glb",
    "wood_half_wall": "buildings/structures/wood_half_wall.glb",
    "wood_stair": "buildings/structures/wood_stair.glb",
    "wood_ladder": "buildings/structures/wood_ladder.glb",
    "stone_stair": "buildings/structures/stone_stair.glb",
    "wood_post": "buildings/structures/wood_post.glb",
    "wood_beam_h": "buildings/structures/wood_beam_h.glb",
    "wood_beam_26": "buildings/structures/wood_beam_26.glb",
    "wood_beam_45": "buildings/structures/wood_beam_45.glb",
    "wood_pole_1m": "buildings/structures/wood_pole_1m.glb",
    "wood_pole_4m": "buildings/structures/wood_pole_4m.glb",
    "core_wood_beam_h": "buildings/structures/core_wood_beam_h.glb",
    "core_wood_beam_26": "buildings/structures/core_wood_beam_26.glb",
    "wood_iron_beam_h": "buildings/structures/wood_iron_beam_h.glb",
    "wood_iron_beam_45": "buildings/structures/wood_iron_beam_45.glb",
    "wood_roof": "buildings/structures/wood_roof.glb",
    "wood_roof_26": "buildings/structures/wood_roof_26.glb",
    "wood_roof_45": "buildings/structures/wood_roof_45.glb",
    "core_wood_pole": "buildings/structures/core_wood_pole.glb",
    "stone_wall": "buildings/structures/stone_wall.glb",
    "wood_iron_beam": "buildings/structures/wood_iron_beam.glb",
    "black_marble_block": "buildings/structures/black_marble_block.glb",
    "wood_door": "buildings/structures/wood_door.glb",
    "iron_gate": "buildings/structures/iron_gate.glb",
    "darkwood_gate": "buildings/structures/darkwood_gate.glb",
    "wood_window": "buildings/structures/wood_window.glb",
    "glass_window": "buildings/structures/glass_window.glb",
    "stone_arch_window": "buildings/structures/stone_arch_window.glb",
    # Furniture (5)
    "campfire": "buildings/furniture/campfire.glb",
    "bed": "buildings/furniture/bed.glb",
    "deer_rug": "buildings/furniture/deer_rug.glb",
    "wood_table": "buildings/furniture/wood_table.glb",
    "wood_bench": "buildings/furniture/wood_bench.glb",
    "wood_chest": "buildings/furniture/wood_chest.glb",
    "reinforced_chest": "buildings/furniture/reinforced_chest.glb",
    "blackmetal_chest": "buildings/furniture/blackmetal_chest.glb",
    "portal": "buildings/furniture/portal.glb",
    # Vessels (4)
    "ship_raft": "world/ships/ship_raft.glb",
    "ship_karve": "world/ships/ship_karve.glb",
    "ship_longship": "world/ships/ship_longship.glb",
    "ship_drakkar": "world/ships/ship_drakkar.glb",
}


def _configure_render_engine(scene):
    current = scene.render.engine
    for candidate in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = candidate
            break
        except TypeError:
            scene.render.engine = current
            continue
    print(f"[icons] render engine: {scene.render.engine}")


def _add_sun(scene, name, from_dir, color, energy):
    light_data = bpy.data.lights.new(name=name, type="SUN")
    light_data.color = color
    light_data.energy = energy
    if hasattr(light_data, "angle"):
        light_data.angle = 0.25
    light_obj = bpy.data.objects.new(name=name, object_data=light_data)
    scene.collection.objects.link(light_obj)
    aim = (-Vector(from_dir)).normalized()
    light_obj.location = Vector(from_dir).normalized() * 10.0
    light_obj.rotation_euler = aim.to_track_quat("-Z", "Y").to_euler()
    return light_obj


def _setup_studio():
    scene = reset_scene()
    _configure_render_engine(scene)

    scene.render.film_transparent = True
    scene.render.resolution_x = 64
    scene.render.resolution_y = 64
    scene.render.resolution_percentage = 100
    scene.render.filter_size = 0.8
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    if hasattr(scene.render, "use_compositing"):
        scene.render.use_compositing = False
    if hasattr(scene.render, "use_sequencer"):
        scene.render.use_sequencer = False

    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    scene.view_settings.exposure = 0.25

    world = scene.world
    if world is None:
        world = bpy.data.worlds.new("IconWorld")
        scene.world = world
    if hasattr(world, "use_nodes") and not world.use_nodes:
        world.use_nodes = True
    if world.node_tree is not None:
        bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
        if bg is not None:
            bg.inputs[0].default_value = (0.24, 0.26, 0.30, 1.0)
            bg.inputs[1].default_value = 0.85

    # Studio 3-point lighting for warm/cool contrast and crisp dark-piece rims
    _add_sun(scene, "IconKeyLight", (1.2, -1.0, 1.5), (1.0, 0.94, 0.84), 3.4)
    _add_sun(scene, "IconFillLight", (-1.4, -0.8, 0.7), (0.72, 0.84, 1.0), 1.5)
    _add_sun(scene, "IconRimLight", (-0.9, 1.4, 1.2), (1.0, 0.86, 0.68), 2.8)

    cam_data = bpy.data.cameras.new(name="IconCam")
    cam_data.type = "ORTHO"
    cam_data.clip_start = 0.05
    cam_data.clip_end = 200.0
    cam_obj = bpy.data.objects.new(name="IconCam", object_data=cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    return scene, cam_obj, cam_data


def _set_crisp_filtering(objs):
    seen_mats = set()
    for obj in objs:
        if obj.type != "MESH" or obj.data is None:
            continue
        for mat in obj.data.materials:
            if mat is None or mat in seen_mats or mat.node_tree is None:
                continue
            seen_mats.add(mat)
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE":
                    node.interpolation = "Closest"


def _compute_world_bounds(meshes):
    mins = Vector((float("inf"), float("inf"), float("inf")))
    maxs = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in meshes:
        mw = obj.matrix_world
        for corner in obj.bound_box:
            wc = mw @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    return mins, maxs


def _cleanup_imported(imported):
    for obj in imported:
        if obj.name in bpy.data.objects:
            bpy.data.objects.remove(obj, do_unlink=True)
    for col in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images, bpy.data.actions):
        for db in list(col):
            if db.users == 0:
                col.remove(db)


def render_all_build_icons():
    os.makedirs(ICONS_DIR, exist_ok=True)
    scene, cam_obj, cam_data = _setup_studio()
    rendered = 0
    missing = []

    for piece_id, rel_path in PIECE_GLBS.items():
        glb_path = os.path.join(MODELS_ROOT, rel_path)
        if not os.path.isfile(glb_path):
            missing.append((piece_id, glb_path))
            continue

        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=glb_path)
        bpy.context.view_layer.update()

        imported = [o for o in bpy.data.objects if o not in before]
        meshes = [o for o in imported if o.type == "MESH"]
        if not meshes:
            missing.append((piece_id, "no mesh in glb"))
            _cleanup_imported(imported)
            continue

        _set_crisp_filtering(meshes)
        mins, maxs = _compute_world_bounds(meshes)
        size = maxs - mins
        center = (mins + maxs) * 0.5
        max_dim = max(size.x, size.y, size.z, 0.25)

        if size.z < 0.25 * max(size.x, size.y):
            view_dir = Vector((0.82, -0.82, 1.15)).normalized()
        else:
            view_dir = Vector((1.0, -1.0, 0.72)).normalized()

        dist = max_dim * 3.0 + 4.0
        cam_obj.location = center + view_dir * dist
        cam_obj.rotation_euler = (-view_dir).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()

        # Project all 8 AABB corners into camera local space for tight centered framing
        inv = cam_obj.matrix_world.inverted()
        corners = [
            Vector((x, y, z))
            for x in (mins.x, maxs.x)
            for y in (mins.y, maxs.y)
            for z in (mins.z, maxs.z)
        ]
        proj = [inv @ c for c in corners]
        min_px = min(p.x for p in proj)
        max_px = max(p.x for p in proj)
        min_py = min(p.y for p in proj)
        max_py = max(p.y for p in proj)
        mid_x = (min_px + max_px) * 0.5
        mid_y = (min_py + max_py) * 0.5
        span_x = max(0.05, max_px - min_px)
        span_y = max(0.05, max_py - min_py)

        cam_obj.location += cam_obj.matrix_world.to_3x3() @ Vector((mid_x, mid_y, 0.0))
        cam_data.ortho_scale = max(span_x, span_y) * 1.16
        bpy.context.view_layer.update()

        out_path = os.path.join(ICONS_DIR, f"{piece_id}.png")
        scene.render.filepath = out_path
        bpy.ops.render.render(write_still=True)
        rendered += 1

        _cleanup_imported(imported)

    print(f"[icons] rendered={rendered}/{len(PIECE_GLBS)} missing={missing}")
    if missing:
        raise RuntimeError(f"Missing build piece GLBs: {missing}")


if __name__ == "__main__":
    render_all_build_icons()
