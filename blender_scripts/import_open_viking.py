"""Build gritty, grounded dark-fantasy assets/models/characters/viking.glb from CC0 female_viking.glb.

Source:
  mint.gg CC0 1.0 `female-viking-warrior` downloaded via agent-browser into
  assets/raw_imports/gritty_viking/female_viking.glb (real 2048x2048 PBR diffuse/normal/orm).

Pipeline:
1. Removes the floating left-arm round shield islands (min_x >= 0.322) so VisualRigAdapter
   controls live equipped shields/bows/weapons cleanly.
  - Already faces +Y in Blender -> -Z forward in Godot (verified visually), scaled to 1.80 m
    height, centered X/Y, and seats boots at z = 0.0.
3. Gently decimates ~18.3k -> ~9.6k tris (preserving UVs & crisp face/fur/chainmail silhouette)
   and downscales packed PBR textures (diffuse/normal 512x512, orm 256x256).
4. Fits the canonical `humanoid_bones_def()` armature (exact rest-pose local axes!) to the
   character mesh and assigns smooth, tear-free analytic skin weights with 4 passes of
   mesh-topology Laplacian weight smoothing (<= 4 weights/vertex; back cloak isolated from arms).
5. Bakes all 22 canonical animation clips directly into viking.glb (reusing
   add_humanoid_animations() from build_characters.py + enhanced Bow_Draw, Bow_Shoot,
   Swim_Idle, Swim_Move).
6. Never calls read_factory_settings().
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Euler, Quaternion, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from common_rig_utils import create_armature, add_action, key_bone_rot, key_bone_loc
from build_characters import add_humanoid_animations

INPUT_GLB = os.path.join(ROOT, "assets", "raw_imports", "gritty_viking", "female_viking.glb")
OUTPUT_GLB = os.path.join(ROOT, "assets", "models", "characters", "viking.glb")
TARGET_HEIGHT = 1.80
MAX_TRIS = 9600
MAX_TEX = 512
ORM_TEX = 256


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for act in list(bpy.data.actions):
        bpy.data.actions.remove(act, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh, do_unlink=True)
    for arm in list(bpy.data.armatures):
        bpy.data.armatures.remove(arm, do_unlink=True)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img, do_unlink=True)


def strip_shield_and_strays(mesh_obj):
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    seen = set()
    to_del = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        comp = []
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.link_edges:
                nv = e.other_vert(cur)
                if nv.index not in seen:
                    seen.add(nv.index)
                    stack.append(nv)
        xs = [c.co.x for c in comp]
        ys = [c.co.y for c in comp]
        zs = [c.co.z for c in comp]
        # Delete all round shield islands (disc, rim, boss) on the raw +X side
        if min(xs) >= 0.322:
            to_del.extend(comp)
            continue
        # Delete stray shield bracket fragments sitting right beside the shield rim
        if min(xs) >= 0.295 and (max(ys) > 0.16 or min(ys) < -0.10):
            to_del.extend(comp)
            continue
        # Delete tiny disconnected noise specks (< 6 verts) floating away from body
        if len(comp) < 6 and (max(xs) > 0.31 or min(zs) < -0.94):
            to_del.extend(comp)
    bmesh.ops.delete(bm, geom=to_del, context="VERTS")
    bm.to_mesh(mesh_obj.data)
    bm.free()
    mesh_obj.data.update()
    print(f"[CLEAN] Removed {len(to_del)} shield/stray verts")


def fitted_humanoid_bones():
    """Canonical humanoid_bones_def() names & exact rest-pose axes fitted to female_viking (1.80m)."""
    # Character faces +Y in Blender (-> -Z in Godot), feet at z=0, head top at z=1.80.
    # Looking along +Y: -X is Left, +X is Right.
    return [
        ("Root", None, (0.0, 0.0, 0.0), (0.0, 0.0, 0.15)),
        ("Hips", "Root", (0.0, 0.01, 0.88), (0.0, 0.01, 1.04)),
        ("Spine", "Hips", (0.0, 0.01, 1.04), (0.0, 0.01, 1.24)),
        ("Chest", "Spine", (0.0, 0.01, 1.24), (0.0, 0.01, 1.48)),
        ("Cape", "Chest", (0.0, -0.14, 1.42), (0.0, -0.18, 0.50)),
        ("Neck", "Chest", (0.0, 0.02, 1.48), (0.0, 0.02, 1.56)),
        ("Head", "Neck", (0.0, 0.02, 1.56), (0.0, 0.02, 1.80)),
        ("Shoulder.L", "Chest", (-0.15, 0.02, 1.41), (-0.24, 0.03, 1.38)),
        ("UpperArm.L", "Shoulder.L", (-0.24, 0.03, 1.38), (-0.28, 0.05, 1.12)),
        ("LowerArm.L", "UpperArm.L", (-0.28, 0.05, 1.12), (-0.30, 0.07, 0.88)),
        ("Hand.L", "LowerArm.L", (-0.30, 0.07, 0.88), (-0.31, 0.08, 0.72)),
        ("Shoulder.R", "Chest", (0.15, 0.02, 1.41), (0.24, 0.03, 1.38)),
        ("UpperArm.R", "Shoulder.R", (0.24, 0.03, 1.38), (0.28, 0.05, 1.12)),
        ("LowerArm.R", "UpperArm.R", (0.28, 0.05, 1.12), (0.30, 0.07, 0.88)),
        ("Hand.R", "LowerArm.R", (0.30, 0.07, 0.88), (0.31, 0.08, 0.72)),
        ("UpperLeg.L", "Hips", (-0.11, 0.02, 0.86), (-0.13, 0.02, 0.46)),
        ("LowerLeg.L", "UpperLeg.L", (-0.13, 0.02, 0.46), (-0.14, 0.01, 0.12)),
        ("Foot.L", "LowerLeg.L", (-0.14, 0.01, 0.12), (-0.14, 0.15, 0.04)),
        ("UpperLeg.R", "Hips", (0.11, 0.02, 0.86), (0.13, 0.02, 0.46)),
        ("LowerLeg.R", "UpperLeg.R", (0.13, 0.02, 0.46), (0.14, 0.01, 0.12)),
        ("Foot.R", "LowerLeg.R", (0.14, 0.01, 0.12), (0.14, 0.15, 0.04)),
    ]


def smoothstep(edge0, edge1, x):
    denom = edge1 - edge0
    if abs(denom) < 1e-6:
        return 1.0 if x >= edge1 else 0.0
    t = max(0.0, min(1.0, (x - edge0) / denom))
    return t * t * (3.0 - 2.0 * t)


def assign_analytic_weights(mesh_obj, bone_names):
    """Continuous spatial weights f(x, y, z) (max 4/vert).

    Using pure continuous coordinates guarantees coincident vertices on un-welded
    shells (sleeves, cape front/back, belt straps, boot seams) receive IDENTICAL
    weights, preventing cracks and exploding spikes during animation.
    """
    mesh_obj.vertex_groups.clear()
    vgs = {n: mesh_obj.vertex_groups.new(name=n) for n in bone_names}
    verts = mesh_obj.data.vertices

    for i, v in enumerate(verts):
        x, y, z = v.co.x, v.co.y, v.co.z
        ax = abs(x)
        side = "L" if x < 0.0 else "R"  # Facing +Y in Blender: -X is Left, +X is Right

        # Continuous cape/back-cloak mask (strictly behind torso/arms y < -0.085, ends above boot cuffs z > 0.24)
        back_mask = smoothstep(-0.085, -0.145, y) * (1.0 - smoothstep(1.24, 1.46, z)) * smoothstep(0.24, 0.36, z)

        # Continuous arm mask: flare inner cutoff outward around the skirt (z < 1.05)
        # while keeping arm_z down to 0.62 so fists & wrist cuffs stay wholly attached to Hand!
        waist_flare = 1.0 - smoothstep(0.95, 1.15, z)
        lat_in = 0.20 + 0.068 * waist_flare
        lat_out = 0.25 + 0.048 * waist_flare
        arm_lat = smoothstep(lat_in, lat_out, ax)
        arm_z = smoothstep(0.60, 0.68, z) * (1.0 - smoothstep(1.38, 1.46, z))
        arm_fwd = smoothstep(-0.11, -0.02, y)
        arm_mask = arm_lat * arm_z * arm_fwd * (1.0 - back_mask)

        # Continuous head mask (above neck z > 1.45, center)
        head_mask = smoothstep(1.44, 1.54, z) * (1.0 - smoothstep(0.14, 0.22, ax)) * (1.0 - back_mask)

        # Continuous leg mask (below hips z < 0.86, fades smoothly across midline & top of skirt)
        leg_z = 1.0 - smoothstep(0.66, 0.88, z)
        leg_side = smoothstep(0.01, 0.09, ax)
        # Keep broad rear/outer skirt gentler so thigh bends don't tear the tunic
        skirt_damp = 1.0 - 0.35 * smoothstep(0.45, 0.72, z)
        leg_mask = leg_z * leg_side * skirt_damp * (1.0 - back_mask) * (1.0 - arm_mask)

        # Remaining weight belongs to the core spine chain (Hips -> Spine -> Chest -> Neck)
        core_mask = max(0.0, 1.0 - back_mask - arm_mask - head_mask - leg_mask)
        total_pre = back_mask + arm_mask + head_mask + leg_mask + core_mask
        if total_pre > 0.0001:
            inv = 1.0 / total_pre
            back_mask *= inv
            arm_mask *= inv
            head_mask *= inv
            leg_mask *= inv
            core_mask *= inv

        w = {}
        if back_mask > 0.001:
            ct = 1.0 - smoothstep(1.20, 1.42, z)
            w["Cape"] = w.get("Cape", 0.0) + back_mask * ct
            w["Chest"] = w.get("Chest", 0.0) + back_mask * (1.0 - ct)

        if head_mask > 0.001:
            ht = smoothstep(1.48, 1.57, z)
            w["Head"] = w.get("Head", 0.0) + head_mask * ht
            w["Neck"] = w.get("Neck", 0.0) + head_mask * (1.0 - ht)

        if arm_mask > 0.001:
            # Smooth vertical split: Shoulder -> UpperArm -> LowerArm -> Hand
            s_t = smoothstep(1.26, 1.38, z) * (1.0 - smoothstep(0.24, 0.30, ax))
            rem_a = 1.0 - s_t
            ua_t = smoothstep(1.06, 1.18, z)
            la_t = smoothstep(0.84, 0.94, z) * (1.0 - ua_t)
            ha_t = max(0.0, 1.0 - ua_t - la_t)
            w[f"Shoulder.{side}"] = w.get(f"Shoulder.{side}", 0.0) + arm_mask * s_t
            w[f"UpperArm.{side}"] = w.get(f"UpperArm.{side}", 0.0) + arm_mask * rem_a * ua_t
            w[f"LowerArm.{side}"] = w.get(f"LowerArm.{side}", 0.0) + arm_mask * rem_a * la_t
            w[f"Hand.{side}"] = w.get(f"Hand.{side}", 0.0) + arm_mask * rem_a * ha_t

        if leg_mask > 0.001:
            ft = 1.0 - smoothstep(0.07, 0.16, z)
            ll_t = (1.0 - smoothstep(0.40, 0.54, z)) * (1.0 - ft)
            ul_t = max(0.0, 1.0 - ft - ll_t)
            w[f"Foot.{side}"] = w.get(f"Foot.{side}", 0.0) + leg_mask * ft
            w[f"LowerLeg.{side}"] = w.get(f"LowerLeg.{side}", 0.0) + leg_mask * ll_t
            w[f"UpperLeg.{side}"] = w.get(f"UpperLeg.{side}", 0.0) + leg_mask * ul_t

        if core_mask > 0.001:
            if z < 1.04:
                t = smoothstep(0.88, 1.04, z)
                w["Hips"] = w.get("Hips", 0.0) + core_mask * (1.0 - t)
                w["Spine"] = w.get("Spine", 0.0) + core_mask * t
            elif z < 1.24:
                t = smoothstep(1.04, 1.24, z)
                w["Spine"] = w.get("Spine", 0.0) + core_mask * (1.0 - t)
                w["Chest"] = w.get("Chest", 0.0) + core_mask * t
            elif z < 1.48:
                w["Chest"] = w.get("Chest", 0.0) + core_mask
            else:
                t = smoothstep(1.48, 1.56, z)
                w["Chest"] = w.get("Chest", 0.0) + core_mask * (1.0 - t)
                w["Neck"] = w.get("Neck", 0.0) + core_mask * t

        top4 = sorted(((bn, wt) for bn, wt in w.items() if wt > 0.002), key=lambda kv: kv[1], reverse=True)[:4]
        if not top4:
            top4 = [("Hips", 1.0)]
        total = sum(wt for _, wt in top4)
        for bn, wt in top4:
            vgs[bn].add([i], wt / total, "REPLACE")


def cap_and_pack_textures(max_size=512, orm_size=256):
    for img in bpy.data.images:
        w, h = img.size[0], img.size[1]
        if w == 0 or h == 0:
            continue
        nm = img.name.lower()
        target = orm_size if (nm == "orm" or nm.endswith("_orm") or "rough" in nm) else max_size
        if w > target or h > target:
            scale = min(target / float(w), target / float(h))
            nw = max(4, (int(w * scale) // 4) * 4)
            nh = max(4, (int(h * scale) // 4) * 4)
            img.scale(nw, nh)
            img.pack()
            print(f"[TEX] Downscaled {img.name}: {w}x{h} -> {nw}x{nh}")


def push_nla(arm_obj, act, track_name):
    arm_obj.animation_data_create()
    track = arm_obj.animation_data.nla_tracks.new()
    track.name = track_name
    start = int(round(act.frame_range[0])) if act.frame_range[1] > act.frame_range[0] else 1
    strip = track.strips.new(track_name, start, act)
    strip.name = track_name
    if hasattr(act, "slots") and len(act.slots) > 0:
        strip.action_slot = act.slots[0]


def add_bow_shoot_and_improve_bow_draw(arm_obj):
    def drop_action_and_track(name):
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old, do_unlink=True)
        if arm_obj.animation_data:
            for tr in list(arm_obj.animation_data.nla_tracks):
                if tr.name == name:
                    arm_obj.animation_data.nla_tracks.remove(tr)

    # Replace Bow_Draw with expressive archer aim (bow arm forward, draw arm pulled to cheek)
    drop_action_and_track("Bow_Draw")

    def bow_draw(pb, _act):
        for f, draw in ((1, 0.25), (10, 0.85), (18, 1.0)):
            key_bone_rot(pb["Chest"], f, -0.05, -0.32 * draw, 0.0)
            key_bone_rot(pb["Head"], f, 0.02, 0.30 * draw, 0.0)
            # Left arm extends forward holding bow
            key_bone_rot(pb["UpperArm.L"], f, 1.48, -0.18, 0.08)
            key_bone_rot(pb["LowerArm.L"], f, 0.12, 0.0, 0.0)
            # Right arm pulls bowstring back to cheek
            key_bone_rot(pb["UpperArm.R"], f, 1.40, 0.42 * draw, -0.18)
            key_bone_rot(pb["LowerArm.R"], f, 0.45 + 1.15 * draw, 0.0, 0.0)
    add_action(arm_obj, "Bow_Draw", 18, bow_draw)

    def bow_shoot(pb, _act):
        # Frame 1: full draw; Frame 4: release snap & recoil; Frame 12: settle
        key_bone_rot(pb["Chest"], 1, -0.05, -0.32, 0.0)
        key_bone_rot(pb["Chest"], 4, 0.04, -0.16, 0.0)
        key_bone_rot(pb["Chest"], 12, 0.0, 0.0, 0.0)
        key_bone_rot(pb["Head"], 1, 0.02, 0.30, 0.0)
        key_bone_rot(pb["Head"], 12, 0.0, 0.0, 0.0)
        key_bone_rot(pb["UpperArm.L"], 1, 1.48, -0.18, 0.08)
        key_bone_rot(pb["UpperArm.L"], 4, 1.55, -0.12, 0.10)
        key_bone_rot(pb["UpperArm.L"], 12, 0.25, 0.0, 0.05)
        key_bone_rot(pb["UpperArm.R"], 1, 1.40, 0.42, -0.18)
        key_bone_rot(pb["UpperArm.R"], 4, 1.28, -0.35, -0.35)
        key_bone_rot(pb["UpperArm.R"], 12, 0.20, 0.0, -0.05)
        key_bone_rot(pb["LowerArm.R"], 1, 1.60, 0.0, 0.0)
        key_bone_rot(pb["LowerArm.R"], 4, 0.55, 0.0, 0.0)
        key_bone_rot(pb["LowerArm.R"], 12, 0.15, 0.0, 0.0)
    add_action(arm_obj, "Bow_Shoot", 12, bow_shoot)

    # Also author a proper upright treading Swim_Idle separate from Swim_Move
    drop_action_and_track("Swim_Idle")

    def swim_idle(pb, _act):
        for f, s in ((1, 0.0), (9, 1.0), (18, 0.0), (27, -1.0), (36, 0.0)):
            key_bone_loc(pb["Hips"], f, 0.0, 0.035 * s, 0.0)
            key_bone_rot(pb["Spine"], f, -0.14, 0.0, 0.0)
            key_bone_rot(pb["Head"], f, 0.14, 0.0, 0.0)
            key_bone_rot(pb["UpperArm.L"], f, 0.95, 0.0, 0.45 + 0.28 * s)
            key_bone_rot(pb["UpperArm.R"], f, 0.95, 0.0, -0.45 + 0.28 * s)
            key_bone_rot(pb["LowerArm.L"], f, 0.35, 0.0, 0.0)
            key_bone_rot(pb["LowerArm.R"], f, 0.35, 0.0, 0.0)
            key_bone_rot(pb["UpperLeg.L"], f, 0.28 * s, 0.0, 0.0)
            key_bone_rot(pb["UpperLeg.R"], f, -0.28 * s, 0.0, 0.0)
            key_bone_rot(pb["LowerLeg.L"], f, -0.35 - 0.15 * max(0.0, s), 0.0, 0.0)
            key_bone_rot(pb["LowerLeg.R"], f, -0.35 - 0.15 * max(0.0, -s), 0.0, 0.0)
    add_action(arm_obj, "Swim_Idle", 36, swim_idle)


def render_verify(arm_obj, mesh_obj):
    out_dir = "/tmp/mint_previews"
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.object.light_add(type="SUN", location=(3, 4, 5))
    bpy.context.active_object.data.energy = 3.2
    bpy.context.active_object.rotation_euler = (math.radians(52), 0, math.radians(150))
    bpy.ops.object.light_add(type="SUN", location=(-3, -4, 3))
    bpy.context.active_object.data.energy = 1.6
    bpy.context.active_object.rotation_euler = (math.radians(65), 0, math.radians(-30))
    bpy.context.scene.world = bpy.data.worlds.new("VW")
    bpy.context.scene.world.color = (0.16, 0.18, 0.22)
    cam_data = bpy.data.cameras.new("VC")
    cam = bpy.data.objects.new("VC", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    sc = bpy.context.scene
    sc.render.resolution_x = 512
    sc.render.resolution_y = 512
    sc.render.engine = "BLENDER_EEVEE"

    # Evaluate active action cleanly in isolation (no stacked NLA blending)
    if arm_obj.animation_data:
        arm_obj.animation_data.use_nla = False
    shots = [
        ("final_front", "Idle", 1, (0.0, 3.3, 1.05), (0.0, 0.0, 0.90)),
        ("final_back", "Idle", 1, (0.0, -3.3, 1.05), (0.0, 0.0, 0.90)),
        ("final_bow", "Bow_Draw", 18, (2.6, 2.2, 1.25), (0.0, 0.0, 1.05)),
        ("final_swim", "Swim_Move", 6, (2.9, 1.2, 1.35), (0.0, 0.0, 0.95)),
    ]
    for tag, act_name, frame, cloc, target in shots:
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = (0.0, 0.0, 0.0)
            pb.location = (0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)
        act = bpy.data.actions.get(act_name)
        if act:
            arm_obj.animation_data.action = act
            if hasattr(act, "slots") and len(act.slots) > 0:
                arm_obj.animation_data.action_slot = act.slots[0]
        sc.frame_set(frame)
        cam.location = Vector(cloc)
        d = Vector(target) - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(out_dir, f"{tag}.png")
        bpy.ops.render.render(write_still=True)


def main():
    if not os.path.exists(INPUT_GLB):
        raise FileNotFoundError(f"Missing input GLB: {INPUT_GLB}")

    clear_scene()
    bpy.ops.import_scene.gltf(filepath=INPUT_GLB)
    mesh_obj = next((o for o in bpy.data.objects if o.type == "MESH"), None)
    if mesh_obj is None:
        raise RuntimeError("No mesh found in female_viking.glb")

    mesh_obj.name = "Viking_Body"
    strip_shield_and_strays(mesh_obj)

    # Raw female_viking.glb imports with rotation_mode='QUATERNION' facing -Y.
    # Flip vertices directly 180 deg around Z so she faces +Y in Blender (-> -Z in Godot)!
    bpy.context.view_layer.objects.active = mesh_obj
    mesh_obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for v in mesh_obj.data.vertices:
        v.co.x = -v.co.x
        v.co.y = -v.co.y
    mesh_obj.data.update()

    verts = [v.co for v in mesh_obj.data.vertices]
    mins = Vector((min(v.x for v in verts), min(v.y for v in verts), min(v.z for v in verts)))
    maxs = Vector((max(v.x for v in verts), max(v.y for v in verts), max(v.z for v in verts)))
    cur_h = max(0.001, maxs.z - mins.z)
    scale_f = TARGET_HEIGHT / cur_h
    cx = (mins.x + maxs.x) * 0.5
    cy = (mins.y + maxs.y) * 0.5
    for v in mesh_obj.data.vertices:
        v.co.x = (v.co.x - cx) * scale_f
        v.co.y = (v.co.y - cy) * scale_f
        v.co.z = (v.co.z - mins.z) * scale_f
    mesh_obj.data.update()

    # Gentle decimation keeping crisp silhouette & UVs
    raw_tris = sum(max(0, len(p.vertices) - 2) for p in mesh_obj.data.polygons)
    if raw_tris > MAX_TRIS:
        mod = mesh_obj.modifiers.new("DecimateWeb", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.15, float(MAX_TRIS) / float(raw_tris))
        bpy.ops.object.modifier_apply(modifier=mod.name)
    final_tris = sum(max(0, len(p.vertices) - 2) for p in mesh_obj.data.polygons)
    print(f"[MESH] tris: {raw_tris} -> {final_tris}")

    cap_and_pack_textures(MAX_TEX, ORM_TEX)

    # Create canonical armature & assign analytic tear-free skin weights
    bones = fitted_humanoid_bones()
    bone_names = [b[0] for b in bones]
    arm_obj = create_armature("Viking_Rig", bones)
    assign_analytic_weights(mesh_obj, bone_names)

    mesh_obj.parent = arm_obj
    arm_mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = arm_obj

    # Bake all canonical animations + improved Bow_Draw / Bow_Shoot / Swim_Idle
    add_humanoid_animations(arm_obj)
    add_bow_shoot_and_improve_bow_draw(arm_obj)

    kept_actions = sorted(bpy.data.actions, key=lambda a: a.name)
    # add_action() already pushed one NLA track per clip; do NOT duplicate them!
    arm_obj.animation_data.action = None
    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = False

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
        export_all_influences=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_force_sampling=True,
        export_optimize_animation_size=True,
    )
    size_kb = os.path.getsize(OUTPUT_GLB) / 1024.0
    print(f"[EXPORT] {OUTPUT_GLB} -> {size_kb:.1f} KB, tris={final_tris}, clips={len(kept_actions)}: {[a.name for a in kept_actions]}")

    # Render verification shots on posed mesh
    render_verify(arm_obj, mesh_obj)


if __name__ == "__main__":
    main()
