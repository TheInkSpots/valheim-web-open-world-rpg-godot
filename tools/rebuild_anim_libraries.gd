extends SceneTree
## Rebuilds shared assets/animations/*.res libraries from re-exported Blender GLBs
## and injects Call-Method event tracks (anim_footstep, anim_hit_start, anim_hit_end).

func _initialize() -> void:
	_build_lib(
		"res://assets/models/characters/viking.glb",
		"res://assets/animations/humanoid_locomotion.res",
		["Idle", "Walk", "Walk_B", "Walk_L", "Walk_R", "Sneak_Idle", "Sneak_Walk", "Run", "Sprint", "Jump_Start", "Swim_Idle", "Swim_Move"]
	)
	_build_lib(
		"res://assets/models/characters/viking.glb",
		"res://assets/animations/humanoid_combat.res",
		["Attack_1", "Attack_2", "Attack_3", "Attack_Heavy", "Bow_Draw", "Cast_Magic", "Block_Hold", "Dodge_Roll", "Hit_Stagger", "Hit_Front", "Hit_Back", "Death"]
	)
	_build_lib("res://assets/models/creatures/boar.glb", "res://assets/animations/quadruped_boar.res", [])
	_build_lib("res://assets/models/creatures/wolf.glb", "res://assets/animations/quadruped_wolf.res", [])
	_build_lib("res://assets/models/creatures/lox.glb", "res://assets/animations/quadruped_lox.res", [])
	quit(0)


func _build_lib(glb_path: String, out_path: String, filter_names: Array) -> void:
	var ps: PackedScene = load(glb_path) as PackedScene
	if ps == null:
		push_error("Failed to load %s" % glb_path)
		return
	var inst: Node = ps.instantiate()
	var aps: Array[Node] = inst.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		push_error("No AnimationPlayer in %s" % glb_path)
		inst.free()
		return
	var ap: AnimationPlayer = aps[0] as AnimationPlayer
	var lib: AnimationLibrary = AnimationLibrary.new()
	for anim_name_var: Variant in ap.get_animation_list():
		var aname: String = String(anim_name_var)
		if not filter_names.is_empty() and not filter_names.has(aname):
			continue
		var src: Animation = ap.get_animation(aname)
		var dup: Animation = src.duplicate(true) as Animation
		# Ensure zero root translation drift on looping locomotion clips
		if aname in ["Idle", "Walk", "Walk_B", "Walk_L", "Walk_R", "Sneak_Idle", "Sneak_Walk", "Run", "Sprint", "Swim_Idle", "Swim_Move"]:
			dup.loop_mode = Animation.LOOP_LINEAR
			for ti: int in range(dup.get_track_count()):
				if dup.track_get_type(ti) == Animation.TYPE_POSITION_3D and String(dup.track_get_path(ti)).ends_with(":Root"):
					for ki: int in range(dup.track_get_key_count(ti)):
						dup.track_set_key_value(ti, ki, Vector3.ZERO)
		# Add Call-Method marker tracks on walk/run/sprint & combat clips
		if aname in ["Walk", "Run", "Sprint"]:
			var mt: int = dup.add_track(Animation.TYPE_METHOD)
			dup.track_set_path(mt, NodePath("."))
			dup.track_insert_key(mt, dup.length * 0.25, {"method": &"emit_anim_event", "args": [&"anim_footstep"]})
			dup.track_insert_key(mt, dup.length * 0.75, {"method": &"emit_anim_event", "args": [&"anim_footstep"]})
		elif aname.begins_with("Attack_"):
			var mt2: int = dup.add_track(Animation.TYPE_METHOD)
			dup.track_set_path(mt2, NodePath("."))
			dup.track_insert_key(mt2, dup.length * 0.30, {"method": &"emit_anim_event", "args": [&"anim_hit_start"]})
			dup.track_insert_key(mt2, dup.length * 0.60, {"method": &"emit_anim_event", "args": [&"anim_hit_end"]})
		lib.add_animation(StringName(aname), dup)
	var err: Error = ResourceSaver.save(lib, out_path)
	print("[ANIM LIB] %s -> %d clips (err=%d)" % [out_path, lib.get_animation_list().size(), err])
	inst.free()
