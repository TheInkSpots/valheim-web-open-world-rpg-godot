class_name InteractionComponent
extends Node
## Scans forward from the player camera for contextual [E] interactables
## (berries, loot, Vegvisir, Forsaken Altars, Trophy Stones, Gravestones, Beds, Portals, Ships).

const INTERACT_RANGE: float = 4.6

var current_target: Object = null
var _last_prompt: String = ""


func scan(camera: Camera3D, player_body: CharacterBody3D) -> void:
	if camera == null or player_body == null:
		return

	var space: PhysicsDirectSpaceState3D = player_body.get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin,
		origin + forward * (INTERACT_RANGE + 3.8),
		1 | 2 | 16 | 64 # Terrain/Harvestables, Building, Interactable, Ship
	)
	query.collide_with_areas = true
	query.exclude = [player_body.get_rid()]

	var hit: Dictionary = space.intersect_ray(query)
	var candidate: Object = null
	var prompt: String = ""

	if not hit.is_empty():
		var col: Object = hit.get("collider")
		var hit_pos: Vector3 = hit.get("position", Vector3.ZERO)
		if col != null and col.has_method(&"get_interact_prompt") and hit_pos.distance_to(player_body.global_position) <= INTERACT_RANGE:
			var p: String = String(col.call(&"get_interact_prompt"))
			if not p.is_empty():
				candidate = col
				prompt = p

	# Fallback short-range sphere search for small ground pickups
	if candidate == null:
		var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var sphere: SphereShape3D = SphereShape3D.new()
		sphere.radius = 2.6
		sq.shape = sphere
		sq.transform = Transform3D(Basis.IDENTITY, player_body.global_position + Vector3(0.0, 0.9, 0.0))
		sq.collision_mask = 16 | 64
		sq.collide_with_areas = true
		var overlaps: Array[Dictionary] = space.intersect_shape(sq, 8)
		var best_dist: float = 999.0
		for ov: Dictionary in overlaps:
			var c: Object = ov.get("collider")
			if c is Node3D and c.has_method(&"get_interact_prompt"):
				var p: String = String(c.call(&"get_interact_prompt"))
				if p.is_empty():
					continue
				var d: float = (c as Node3D).global_position.distance_to(player_body.global_position)
				if d < best_dist:
					best_dist = d
					candidate = c
					prompt = p

	current_target = candidate
	if prompt != _last_prompt:
		_last_prompt = prompt
		EventBus.interaction_prompt_changed.emit(prompt)


func try_interact(player_body: CharacterBody3D) -> bool:
	if current_target != null and is_instance_valid(current_target) and current_target.has_method(&"interact"):
		current_target.call(&"interact", player_body)
		return true
	return false
