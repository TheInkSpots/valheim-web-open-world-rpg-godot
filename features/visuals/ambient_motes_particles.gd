class_name AmbientMotesParticles
extends GPUParticles3D
## Lightweight WebGL 2.0 ambient forest dust motes / pollen / ash / snow flurries.
## Follows the active player target with a small particle budget (48 soft additive quads)
## to add atmospheric depth and sunlight "juice" without hurting WebGL frame rate.

var follow_target: Node3D = null
var _proc_mat: ParticleProcessMaterial = null
var _quad_mat: StandardMaterial3D = null


func _ready() -> void:
	name = "AmbientMotesParticles"
	amount = 48
	lifetime = 6.5
	preprocess = 2.0
	visibility_aabb = AABB(Vector3(-18.0, -8.0, -18.0), Vector3(36.0, 18.0, 36.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_proc_mat = ParticleProcessMaterial.new()
	_proc_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_proc_mat.emission_box_extents = Vector3(14.0, 5.5, 14.0)
	_proc_mat.gravity = Vector3(0.18, 0.04, 0.12)
	_proc_mat.initial_velocity_min = 0.08
	_proc_mat.initial_velocity_max = 0.28
	_proc_mat.damping_min = 0.05
	_proc_mat.damping_max = 0.15
	_proc_mat.scale_min = 0.55
	_proc_mat.scale_max = 1.35
	_proc_mat.color = Color(1.0, 0.92, 0.68, 0.42)
	process_material = _proc_mat

	_quad_mat = StandardMaterial3D.new()
	_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_quad_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_quad_mat.vertex_color_use_as_albedo = true
	_quad_mat.albedo_color = Color(1.0, 0.94, 0.74, 0.55)
	_quad_mat.no_depth_test = false
	_quad_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.08, 0.08)
	qm.material = _quad_mat
	draw_pass_1 = qm
	emitting = true


func _process(_delta: float) -> void:
	if follow_target != null and is_instance_valid(follow_target):
		global_position = follow_target.global_position + Vector3(0.0, 3.2, 0.0)


func apply_biome_theme(biome_id: int) -> void:
	if _proc_mat == null or _quad_mat == null:
		return
	match biome_id:
		int(WorldSeedGenerator.Biome.MOUNTAINS), int(WorldSeedGenerator.Biome.DEEP_NORTH):
			_proc_mat.color = Color(0.88, 0.94, 1.0, 0.65)
			_proc_mat.gravity = Vector3(0.35, -0.85, 0.25)
			_quad_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.68)
		int(WorldSeedGenerator.Biome.ASHLANDS):
			_proc_mat.color = Color(1.0, 0.48, 0.16, 0.72)
			_proc_mat.gravity = Vector3(0.28, 0.45, 0.18)
			_quad_mat.albedo_color = Color(1.0, 0.52, 0.18, 0.75)
		int(WorldSeedGenerator.Biome.MISTLANDS):
			_proc_mat.color = Color(0.68, 0.64, 0.96, 0.48)
			_proc_mat.gravity = Vector3(0.12, 0.08, 0.10)
			_quad_mat.albedo_color = Color(0.74, 0.70, 1.0, 0.52)
		_:
			_proc_mat.color = Color(1.0, 0.92, 0.68, 0.42)
			_proc_mat.gravity = Vector3(0.18, 0.04, 0.12)
			_quad_mat.albedo_color = Color(1.0, 0.94, 0.74, 0.55)
