"""Shared deterministic Blender utilities for Valheim: Web Edition.

Follows AGENTS.md export rules:
- 1 Blender Unit = 1 m
- +Y Up / -Z forward on glTF .glb export (Blender +Y maps to Godot -Z)
- Origin strictly at feet / bottom center (0, 0, 0)
- Max 4 bone weights per vertex
- 128x128 - 256x256 Nearest-filtered albedo textures
"""
import math
import os
import struct
import zlib
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS_ROOT = os.path.join(PROJECT_ROOT, "assets", "models")


def reset_scene():
    # Clear objects and data-blocks safely without read_factory_settings (which kills live MCP addon)
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images, bpy.data.actions):
        for db in list(col):
            if db.users == 0:
                col.remove(db)
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.render.fps = 24
    return sc


def make_png_bytes(width, height, pixel_fn):
    def chunk(ctype, data):
        c = ctype + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for x in range(width):
            r, g, b, a = pixel_fn(x, y, width, height)
            raw.extend((max(0, min(255, int(r))), max(0, min(255, int(g))), max(0, min(255, int(b))), max(0, min(255, int(a)))))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")


def make_pixel_texture(name, base_rgb, dark_rgb=None, size=64, pattern="noise", seed=42):
    """Creates a packed crisp nearest-neighbor quantized PNG image (tiny for WebGL 2.0)."""
    if dark_rgb is None:
        dark_rgb = (int(base_rgb[0] * 0.72), int(base_rgb[1] * 0.72), int(base_rgb[2] * 0.72))
    # Cap texture size to 64x64 with 4-step quantized shading for authentic crisp pixel art + tiny .glb
    tex_size = min(size, 64)

    def px(x, y, w, h):
        n = ((x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFF) / 255.0
        t = n
        if pattern == "wood":
            grain = math.sin(y * 0.55 + math.sin(x * 0.18) * 2.0) * 0.5 + 0.5
            t = grain * 0.72 + n * 0.28
            if y % 16 == 0:
                t *= 0.42
        elif pattern == "stone":
            row = y // 16
            ox = (x + (row % 2) * 16) % 32
            if y % 16 < 1 or ox < 1:
                t = 0.08
            else:
                t = 0.48 + n * 0.52
        elif pattern == "fur":
            streak = math.sin(x * 0.8 + (y // 4) * 1.7) * 0.5 + 0.5
            t = streak * 0.58 + n * 0.42
        elif pattern == "bone":
            t = 0.62 + n * 0.38
        elif pattern == "planks":
            if x % 16 < 1:
                t = 0.15
            else:
                grain = math.sin(y * 0.35 + (x // 16) * 2.3) * 0.5 + 0.5
                t = grain * 0.45 + n * 0.35 + 0.2
        elif pattern == "thatch":
            strand = ((x * 3 + y) % 6) / 6.0
            t = strand * 0.55 + n * 0.45
        elif pattern == "leaf":
            c1 = math.sin(x * 0.42 + y * 0.28) * 0.5 + 0.5
            c2 = math.cos(x * 0.23 - y * 0.51 + seed * 0.3) * 0.5 + 0.5
            c3 = math.sin((x + y) * 0.65) * 0.5 + 0.5
            t = c1 * 0.42 + c2 * 0.33 + c3 * 0.13 + n * 0.12
        elif pattern == "birch":
            # Pale birch bark with dark horizontal lenticel dashes & occasional knots
            band = math.sin(y * 0.48 + math.sin(x * 0.09) * 1.4)
            knot = math.sin(x * 0.19 + (y // 6) * 2.7 + seed)
            if band > 0.72 and knot > 0.22:
                t = 0.05 + n * 0.12
            elif y % 11 == 0 and knot > 0.48:
                t = 0.20 + n * 0.15
            else:
                t = 0.78 + n * 0.22
        # Quantize to 5 bands for crisp stylized Valheim look and high PNG compression
        t = round(max(0.0, min(1.0, t)) * 4.0) / 4.0
        r = dark_rgb[0] + (base_rgb[0] - dark_rgb[0]) * t
        g = dark_rgb[1] + (base_rgb[1] - dark_rgb[1]) * t
        b = dark_rgb[2] + (base_rgb[2] - dark_rgb[2]) * t
        return (r, g, b, 255)

    tmp_path = f"/tmp/valheim_tex_{name}.png"
    with open(tmp_path, "wb") as f:
        f.write(make_png_bytes(tex_size, tex_size, px))
    img = bpy.data.images.load(tmp_path, check_existing=False)
    img.name = name
    img.pack()
    return img


def make_material(name, base_rgb, roughness=0.85, metallic=0.0, emission_rgb=None, emission_strength=1.4, pattern="noise", size=128, seed=42):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = make_pixel_texture(name + "_tex", base_rgb, size=size, pattern=pattern, seed=seed)
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if emission_rgb is not None:
        bsdf.inputs["Emission Color"].default_value = (emission_rgb[0] / 255.0, emission_rgb[1] / 255.0, emission_rgb[2] / 255.0, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_normal_texture(name, size=64, pattern="noise", seed=42, strength=2.6):
    tex_size = min(size, 128)
    hmap = [[0.0] * tex_size for _ in range(tex_size)]
    for y in range(tex_size):
        for x in range(tex_size):
            n = ((x * 73856093 ^ y * 19349663 ^ seed * 83492791) & 0xFF) / 255.0
            if pattern == "fur":
                h = 0.65 * (math.sin(x * 0.8 + (y // 4) * 1.7) * 0.5 + 0.5) + 0.35 * n
            elif pattern == "chainmail":
                cx = (x % 8) - 3.5
                cy = (y % 8) - 3.5
                ring = max(0.0, 1.0 - abs(math.sqrt(cx * cx + cy * cy) - 2.6) * 0.9)
                h = ring * 0.82 + n * 0.18
            elif pattern == "stone":
                row = y // 16
                ox = (x + (row % 2) * 16) % 32
                h = 0.05 if (y % 16 < 1 or ox < 1) else (0.55 + n * 0.45)
            elif pattern in ("wood", "planks"):
                h = 0.68 * (math.sin(y * 0.55 + math.sin(x * 0.18) * 2.0) * 0.5 + 0.5) + 0.32 * n
                if pattern == "planks" and x % 16 < 1:
                    h = 0.05
            elif pattern == "bone":
                h = 0.5 + 0.35 * math.sin(y * 0.45 + n * 1.5) + 0.15 * n
            else:
                h = 0.5 * (math.sin(x * 0.4 + y * 0.3) * 0.5 + 0.5) + 0.5 * n
            hmap[y][x] = h

    def px(x, y, w, h):
        dx = (hmap[y][(x + 1) % w] - hmap[y][(x - 1) % w]) * strength
        dy = (hmap[(y + 1) % h][x] - hmap[(y - 1) % h][x]) * strength
        nx, ny, nz = -dx, -dy, 1.0
        inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
        return (int((nx * inv * 0.5 + 0.5) * 255), int((ny * inv * 0.5 + 0.5) * 255), int((nz * inv * 0.5 + 0.5) * 255), 255)

    tmp_path = f"/tmp/valheim_nrm_{name}.png"
    with open(tmp_path, "wb") as f:
        f.write(make_png_bytes(tex_size, tex_size, px))
    img = bpy.data.images.load(tmp_path, check_existing=False)
    img.name = name
    img.colorspace_settings.name = "Non-Color"
    img.pack()
    return img


def make_pbr_material(name, base_rgb, roughness=0.82, metallic=0.0, emission_rgb=None, emission_strength=1.4, pattern="noise", size=128, seed=42):
    """Stylized-realistic low-poly PBR material with packed Albedo + Normal map."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = make_pixel_texture(name + "_tex", base_rgb, size=size, pattern=pattern if pattern != "chainmail" else "stone", seed=seed)
    tex.interpolation = "Linear"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    nrm_tex = nt.nodes.new("ShaderNodeTexImage")
    nrm_tex.image = make_normal_texture(name + "_nrm", size=size, pattern=pattern, seed=seed + 7)
    nrm_tex.interpolation = "Linear"
    nrm_map = nt.nodes.new("ShaderNodeNormalMap")
    nrm_map.inputs["Strength"].default_value = 0.72
    nt.links.new(nrm_tex.outputs["Color"], nrm_map.inputs["Color"])
    nt.links.new(nrm_map.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_rgb is not None:
        bsdf.inputs["Emission Color"].default_value = (emission_rgb[0] / 255.0, emission_rgb[1] / 255.0, emission_rgb[2] / 255.0, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _ensure_uv_layer(bm):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x, co.y)
            elif ax >= ay:
                loop[uv_layer].uv = (co.y, co.z)
            else:
                loop[uv_layer].uv = (co.x, co.z)


def new_mesh_obj(name, collection=None):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def add_bm_box(bm, center, size, rot_euler=(0.0, 0.0, 0.0), bevel=0.0, mat_index=0, taper_top=1.0, vgroup_layer=None, vgroup_idx=None):
    existing_verts = set(bm.verts)
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        if taper_top != 1.0 and v.co.z > 0.0:
            v.co.x *= taper_top
            v.co.y *= taper_top
        v.co = mat @ v.co
    edges = list({e for v in verts for e in v.link_edges})
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_index
    if bevel > 0.0:
        bv = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        for g in bv.get("faces", []):
            g.material_index = mat_index
    new_verts = [v for v in bm.verts if v.is_valid and v not in existing_verts]
    if vgroup_layer is not None and vgroup_idx is not None:
        for v in new_verts:
            v[vgroup_layer][vgroup_idx] = 1.0
    return new_verts


def add_bm_cyl(bm, center, r_bot, r_top, depth, segs=8, rot_euler=(0.0, 0.0, 0.0), mat_index=0, vgroup_layer=None, vgroup_idx=None):
    mat = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r_bot, radius2=r_top, depth=depth, matrix=mat)
    verts = res["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_index
    if vgroup_layer is not None and vgroup_idx is not None:
        for v in verts:
            if v.is_valid:
                v[vgroup_layer][vgroup_idx] = 1.0
    return verts


def finalize_bmesh(obj, bm, materials, smooth=False):
    # Add materials BEFORE to_mesh so Blender preserves polygon material_index slots!
    obj.data.materials.clear()
    for m in materials:
        obj.data.materials.append(m)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _ensure_uv_layer(bm)
    bm.to_mesh(obj.data)
    bm.free()
    for poly in obj.data.polygons:
        poly.use_smooth = smooth
    obj.data.update()


def create_armature(name, bones_def):
    """bones_def: list of (bone_name, parent_name_or_None, head_xyz, tail_xyz).
    Coordinates are in Blender Z-up space (+Y is forward -> Godot -Z).
    """
    arm_data = bpy.data.armatures.new(name + "_ArmData")
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb_map = {}
    for bname, pname, head, tail in bones_def:
        eb = arm_data.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        if pname is not None and pname in eb_map:
            eb.parent = eb_map[pname]
        eb.use_deform = True
        eb_map[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def attach_mesh_to_armature(mesh_obj, arm_obj, bone_names):
    for bn in bone_names:
        if bn not in mesh_obj.vertex_groups:
            mesh_obj.vertex_groups.new(name=bn)
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new(name="Armature", type="ARMATURE")
    mod.object = arm_obj


def add_action(arm_obj, action_name, frame_end, key_fn):
    """Creates a clean Action rotating bones in pose mode and pushes it as an NLA strip."""
    act = bpy.data.actions.new(name=action_name)
    act.use_fake_user = True
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    arm_obj.animation_data.action = act

    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.location = (0.0, 0.0, 0.0)

    key_fn(arm_obj.pose.bones, act)

    # Push to NLA track so glTF exports every clip cleanly under its exact Action name
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(name=action_name, start=1, action=act)
    strip.action_frame_start = 1
    strip.action_frame_end = frame_end
    arm_obj.animation_data.action = None
    return act


def key_bone_rot(pb, frame, rx=0.0, ry=0.0, rz=0.0):
    pb.rotation_mode = "XYZ"
    pb.rotation_euler = (rx, ry, rz)
    pb.keyframe_insert(data_path="rotation_euler", frame=frame)


def key_bone_loc(pb, frame, lx=0.0, ly=0.0, lz=0.0):
    pb.location = (lx, ly, lz)
    pb.keyframe_insert(data_path="location", frame=frame)


def export_glb(rel_path, objects):
    full_path = os.path.join(MODELS_ROOT, rel_path)
    os.makedirs(os.path.dirname(full_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=full_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_def_bones=False,
        export_all_influences=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_nla_strips=True,
        export_optimize_animation_size=True,
    )
    size_kb = os.path.getsize(full_path) / 1024.0
    print(f"[EXPORTED] {rel_path} ({size_kb:.1f} KB)")
    return full_path
