"""Normalize an external CC0/CC-BY 3D model for Valheim: Web Edition (Godot 4 GL Compatibility).

Usage:
  /Applications/Blender.app/Contents/MacOS/Blender --background \
    --python blender_scripts/normalize_open_model.py -- \
    assets/raw_imports/viking_raw.glb assets/models/characters/viking.glb \
    --height 1.8 --max-tris 5500 --rig humanoid
"""
import argparse
import os
import sys
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from common_rig_utils import reset_scene


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1:]
    else:
        argv = []
    ap = argparse.ArgumentParser()
    ap.add_argument("input_path")
    ap.add_argument("output_path")
    ap.add_argument("--height", type=float, default=1.8)
    ap.add_argument("--max-tris", type=int, default=5500)
    ap.add_argument("--max-tex", type=int, default=512)
    ap.add_argument("--rig", choices=["humanoid", "quadruped", "prop"], default="humanoid")
    ap.add_argument("--yaw-deg", type=float, default=0.0)
    return ap.parse_args(argv)


def import_model(path):
    ext = os.path.splitext(path)[1].lower()
    if ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=path)
    else:
        raise ValueError(f"Unsupported input format: {ext}")


def compute_bounds(objs):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    found = False
    for obj in objs:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
            found = True
    return (mins, maxs) if found else (Vector((0, 0, 0)), Vector((1, 1, 1)))


def clamp_vertex_weights(mesh_obj, max_groups=4):
    if mesh_obj.type != "MESH" or not mesh_obj.vertex_groups:
        return
    for v in mesh_obj.data.vertices:
        if len(v.groups) > max_groups:
            sorted_g = sorted(v.groups, key=lambda g: g.weight, reverse=True)
            keep = sorted_g[:max_groups]
            drop = sorted_g[max_groups:]
            total = sum(g.weight for g in keep) or 1.0
            for g in drop:
                mesh_obj.vertex_groups[g.group].remove([v.index])
            for g in keep:
                mesh_obj.vertex_groups[g.group].add([v.index], g.weight / total, "REPLACE")


def cap_textures(max_size):
    for img in bpy.data.images:
        if img.size[0] > max_size or img.size[1] > max_size:
            w, h = img.size[0], img.size[1]
            scale = min(max_size / float(w), max_size / float(h))
            img.scale(max(1, int(w * scale)), max(1, int(h * scale)))
            if not img.packed_file:
                img.pack()


def ensure_sockets(rig_type, height):
    existing = {o.name for o in bpy.data.objects}
    if rig_type == "prop":
        return
    sockets = {
        "Socket_FX_Chest": (0.0, 0.0, height * 0.62),
        "Socket_Head": (0.0, 0.0, height * 0.94),
        "Socket_Back": (0.0, -0.20, height * 0.68),
    }
    if rig_type == "humanoid":
        sockets["Socket_Hand_R"] = (0.42, 0.08, height * 0.44)
        sockets["Socket_Hand_L"] = (-0.42, 0.08, height * 0.44)
    else:
        sockets["Socket_Saddle"] = (0.0, 0.0, height * 0.78)
    for sname, pos in sockets.items():
        if sname not in existing:
            emp = bpy.data.objects.new(sname, None)
            emp.empty_display_type = "PLAIN_AXES"
            emp.empty_display_size = 0.1
            emp.location = Vector(pos)
            bpy.context.scene.collection.objects.link(emp)


def main():
    args = parse_args()
    if not os.path.exists(args.input_path):
        print(f"[ERROR] Input model not found: {args.input_path}")
        sys.exit(1)

    reset_scene()
    import_model(args.input_path)
    objs = list(bpy.context.scene.objects)
    meshes = [o for o in objs if o.type == "MESH"]
    if not meshes:
        print("[ERROR] No mesh objects found in input.")
        sys.exit(1)

    roots = [o for o in objs if o.parent is None]
    if abs(args.yaw_deg) > 0.001:
        import math
        yaw_rad = math.radians(args.yaw_deg)
        for r in roots:
            r.rotation_euler.z += yaw_rad

    bpy.context.view_layer.update()
    mins, maxs = compute_bounds(meshes)
    cur_h = max(0.001, maxs.z - mins.z)
    scale_f = args.height / cur_h
    center_x = (mins.x + maxs.x) * 0.5
    center_y = (mins.y + maxs.y) * 0.5
    for r in roots:
        r.scale *= scale_f
        r.location -= Vector((center_x, center_y, mins.z)) * scale_f

    bpy.context.view_layer.update()
    total_tris = sum(sum(max(0, len(p.vertices) - 2) for p in m.data.polygons) for m in meshes)
    if total_tris > args.max_tris:
        ratio = max(0.08, float(args.max_tris) / float(total_tris))
        for m in meshes:
            mod = m.modifiers.new("NormalizeDecimate", "DECIMATE")
            mod.decimate_type = "COLLAPSE"
            mod.ratio = ratio

    for m in meshes:
        clamp_vertex_weights(m, 4)

    cap_textures(args.max_tex)
    ensure_sockets(args.rig, args.height)

    os.makedirs(os.path.dirname(os.path.abspath(args.output_path)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.context.scene.objects:
        if o.type in ("MESH", "ARMATURE", "EMPTY"):
            o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(args.output_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_all_influences=False,
        export_animations=True,
    )
    size_kb = os.path.getsize(args.output_path) / 1024.0
    print(f"[NORMALIZED] {args.input_path} -> {args.output_path} ({size_kb:.1f} KB, tris={total_tris})")


if __name__ == "__main__":
    main()
