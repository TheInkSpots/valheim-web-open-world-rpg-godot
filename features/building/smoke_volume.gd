class_name SmokeVolume
extends Node3D
## Rising 3D smoke puff emitted by Campfires & Hearths.
## Checks for indoor ceilings; if trapped without a chimney vent, lingers to suffocate players
## and smother the fire beneath it (per CONTEXT.md Smoke Simulation).

var source_fire_uid: String = ""
var is_trapped: bool = false
var _life: float = 11.0
var _rise_speed: float = 0.72
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group(&"smoke_volumes")
	_mesh = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.62
	sm.height = 1.05
	sm.radial_segments = 6
	sm.rings = 4
	_mesh.mesh = sm

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.24, 0.25, 0.28, 0.45)
	mat.roughness = 1.0
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return

	# Check directly above for a roof/ceiling blocking smoke ventilation
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position,
		global_position + Vector3(0.0, 0.85, 0.0),
		2 # Layer 2: Building
	)
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		is_trapped = false
		global_position.y += _rise_speed * delta
		global_position.x += WorldClock.wind_direction.x * 0.25 * delta
		global_position.z += WorldClock.wind_direction.y * 0.25 * delta
	else:
		is_trapped = true
		# Spread horizontally under the roof searching for a chimney vent
		global_position.x += sin(_life * 3.0) * 0.35 * delta
		global_position.z += cos(_life * 3.0) * 0.35 * delta

	if _mesh != null and _mesh.material_override is StandardMaterial3D:
		var m: StandardMaterial3D = _mesh.material_override as StandardMaterial3D
		m.albedo_color.a = clampf(_life / 4.0, 0.0, 0.48)
