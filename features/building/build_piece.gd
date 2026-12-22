class_name BuildPiece
extends StaticBody3D
## Player-built structural piece with Valheim Structural Integrity support graph,
## color-coded stability (Blue -> Green -> Yellow -> Orange -> Dark Red -> Collapse),
## comfort contribution, Crafting Station radius, Bed respawn, Portal travel, and Campfire smoke.

enum StationType {
	NONE,
	WORKBENCH,
	FORGE,
	STONECUTTER,
	BLACK_FORGE,
	CAULDRON,
	ARTISAN_TABLE,
}

static var _piece_scene_cache: Dictionary = {} # StringName -> PackedScene or null

var uid: String = ""
var piece_id: StringName = &"wood_wall"
var _cached_terrain_y: float = INF
var piece_data: BuildPieceData
var current_hp: float = 200.0
var is_grounded: bool = false
var support_value: float = 100.0
var provides_station: StringName = &""
var station_type: StationType = StationType.NONE
var is_station_upgrade: bool = false
var upgrades_station: StationType = StationType.NONE
var requires_roof: bool = false
var requires_fire_below: bool = false
var interaction_range: float = 4.2
var upgrade_scan_radius: float = 5.0
var comfort_bonus: int = 0
var comfort_group: StringName = &""
var fire_lit: bool = true
var chest_items: Array[Dictionary] = [] # up to 10 stacks {"id": StringName, "amount": int}

const MAX_CHEST_SLOTS: int = 10

var _mesh_inst: MeshInstance3D
var _flame_mesh: MeshInstance3D
var _smoke_timer: float = 0.0
var _collapse_timer: float = -1.0


static func station_name_to_type(sname: StringName) -> StationType:
	match sname:
		&"workbench": return StationType.WORKBENCH
		&"forge": return StationType.FORGE
		&"stonecutter": return StationType.STONECUTTER
		&"black_forge": return StationType.BLACK_FORGE
		&"cauldron": return StationType.CAULDRON
		&"artisan_table": return StationType.ARTISAN_TABLE
		_: return StationType.NONE


static func station_type_to_name(stype: StationType) -> StringName:
	match stype:
		StationType.WORKBENCH: return &"workbench"
		StationType.FORGE: return &"forge"
		StationType.STONECUTTER: return &"stonecutter"
		StationType.BLACK_FORGE: return &"black_forge"
		StationType.CAULDRON: return &"cauldron"
		StationType.ARTISAN_TABLE: return &"artisan_table"
		_: return &""


func setup(p_uid: String, p_data: BuildPieceData) -> void:
	uid = p_uid
	piece_data = p_data
	piece_id = p_data.id
	current_hp = p_data.max_hp
	provides_station = p_data.provides_station
	station_type = station_name_to_type(p_data.provides_station)
	is_station_upgrade = p_data.is_station_upgrade
	upgrades_station = station_name_to_type(p_data.upgrades_station)
	requires_roof = p_data.requires_roof
	requires_fire_below = p_data.requires_fire_below
	comfort_bonus = p_data.comfort_bonus
	comfort_group = p_data.comfort_group
	fire_lit = p_data.emits_heat


func get_effective_station_level() -> int:
	if station_type == StationType.NONE or not is_inside_tree():
		return 1
	var unique_upgrades: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if node is BuildPiece:
			var bp: BuildPiece = node as BuildPiece
			if bp.is_station_upgrade and bp.upgrades_station == station_type:
				if global_position.distance_to(bp.global_position) <= upgrade_scan_radius:
					unique_upgrades[bp.piece_id] = true
	return 1 + unique_upgrades.size()


func _has_roof_cover() -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var dirs: Array[Vector3] = [
		Vector3.UP,
		Vector3(0.5, 0.866, 0.0),
		Vector3(-0.5, 0.866, 0.0),
		Vector3(0.0, 0.866, 0.5),
		Vector3(0.0, 0.866, -0.5),
	]
	var hits: int = 0
	for d: Vector3 in dirs:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + d.normalized() * 12.0, 1 | 2)
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			hits += 1
	return hits >= 4


func _has_lit_fire_below() -> bool:
	if not is_inside_tree():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"build_pieces"):
		if node is BuildPiece:
			var bp: BuildPiece = node as BuildPiece
			if bp != self and bp.is_lit_fire():
				var dx: float = bp.global_position.x - global_position.x
				var dz: float = bp.global_position.z - global_position.z
				var dy: float = bp.global_position.y - global_position.y
				if Vector2(dx, dz).length() <= 1.4 and dy >= -1.5 and dy <= 0.4:
					return true
	return false


func can_interact(_player: Node3D = null) -> Dictionary:
	if station_type == StationType.NONE:
		return {"ok": false, "reason": ""}
	var dname: String = LocaleManager.tr_key_or("PIECE_" + String(piece_data.id).to_upper(), piece_data.display_name) if piece_data != null else LocaleManager.tr_key_or("STATION_" + String(provides_station).to_upper(), String(provides_station))
	if requires_roof and not _has_roof_cover():
		return {"ok": false, "reason": tr("STATION_NEED_ROOF_FMT") % dname}
	if requires_fire_below and not _has_lit_fire_below():
		return {"ok": false, "reason": tr("STATION_NEED_FIRE_FMT") % dname}
	return {"ok": true, "reason": ""}


func _ready() -> void:
	add_to_group(&"build_pieces")
	if provides_station != &"":
		add_to_group(&"crafting_stations")
	if piece_data != null and piece_data.is_bed:
		add_to_group(&"player_beds")
	if piece_data != null and piece_data.is_portal:
		add_to_group(&"portals")

	collision_layer = 2 | 16 # Layer 2: Building + Layer 5: Interactable
	collision_mask = 0
	_build_geometry()


func _physics_process(delta: float) -> void:
	if _collapse_timer > 0.0:
		_collapse_timer -= delta
		if _collapse_timer <= 0.0:
			collapse_and_drop()
			return

	if piece_data != null and piece_data.emits_smoke:
		_tick_campfire(delta)


func is_lit_fire() -> bool:
	return piece_data != null and piece_data.emits_heat and fire_lit


func get_stability_ratio() -> float:
	if piece_data == null:
		return 1.0
	if is_grounded:
		return 1.0
	var span: float = maxf(1.0, piece_data.get_max_support() - piece_data.get_min_support())
	return clampf((support_value - piece_data.get_min_support()) / span, 0.0, 1.0)


static func get_stability_color(grounded: bool, ratio: float) -> Color:
	if grounded:
		return Color(0.22, 0.56, 0.98) # Blue: Grounded Foundation
	if ratio > 0.72:
		return Color(0.24, 0.86, 0.34) # Green: Strong
	if ratio > 0.45:
		return Color(0.95, 0.88, 0.24) # Yellow: Moderate
	if ratio > 0.20:
		return Color(0.96, 0.52, 0.16) # Orange: Strained
	return Color(0.75, 0.12, 0.12) # Dark Red: Critical


func schedule_collapse_if_unsupported() -> void:
	if piece_data == null:
		return
	if not is_grounded and support_value < piece_data.get_min_support():
		if _collapse_timer < 0.0:
			_collapse_timer = 0.65
	else:
		_collapse_timer = -1.0


func collapse_and_drop() -> void:
	SaveManager.remove_building_by_uid(uid)
	if NetworkManager.is_world_authority():
		NetworkManager.broadcast_world_delta(&"remove_building", {"uid": uid})
		var tree: SceneTree = get_tree()
		if piece_data != null and tree != null:
			var idx: int = 0
			for mat_id: StringName in piece_data.cost.keys():
				var l_uid: String = "col_%s_%d" % [uid, idx]
				idx += 1
				LootPickup.spawn_synced(tree, mat_id, int(piece_data.cost[mat_id]), global_position + Vector3(0.0, 0.5, 0.0), l_uid, true)
	EventBus.notification_posted.emit("%s collapsed (insufficient structural support)!" % (piece_data.display_name if piece_data != null else "Structure"), Color(0.95, 0.36, 0.22))
	queue_free()


var bed_claimed: bool = false


func get_interact_prompt() -> String:
	if piece_data == null:
		return ""
	var dname: String = LocaleManager.tr_key_or("PIECE_" + String(piece_data.id).to_upper(), piece_data.display_name)
	if piece_data.is_bed:
		if bed_claimed:
			return tr("INTERACT_BED_SLEEP")
		if WorldClock.is_night():
			return tr("INTERACT_BED_SLEEP_SPAWN")
		return tr("INTERACT_BED_CLAIM")
	if piece_data.is_chest:
		return tr("INTERACT_OPEN_CHEST_FMT") % [dname, chest_items.size(), MAX_CHEST_SLOTS]
	if piece_data.is_portal:
		return tr("INTERACT_ENTER_PORTAL")
	if piece_data.emits_heat:
		return tr("INTERACT_FIRE_STOKE") if not fire_lit else tr("INTERACT_FIRE_WARMING")
	if provides_station != &"":
		var check: Dictionary = can_interact(null)
		if not bool(check["ok"]):
			return tr("INTERACT_STATION_REASON_FMT") % [dname, String(check["reason"])]
		return tr("INTERACT_STATION_USE_FMT") % [dname, get_effective_station_level()]
	return ""


func interact(player: Node) -> void:
	if piece_data == null:
		return
	if piece_data.is_bed and player.has_method(&"set_respawn_point"):
		var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.0, 0.0)
		var already_claimed: bool = bed_claimed or (player.get(&"respawn_position") is Vector3 and (player.get(&"respawn_position") as Vector3).distance_to(spawn_pos) <= 1.5)
		if not already_claimed:
			player.call(&"set_respawn_point", spawn_pos)
		bed_claimed = true
		if already_claimed or WorldClock.is_night():
			WorldClock.advance_to_morning()
			NetworkManager.broadcast_world_delta(&"sleep_advance", {"day": WorldClock.day_number, "time": WorldClock.time_of_day})
			var stats: Node = player.get_node_or_null("SurvivalStatsComponent")
			if stats != null:
				stats.call(&"add_status_effect", &"rested", 480.0 + float(int(stats.get(&"comfort_level"))) * 60.0)
			var hp_comp: Node = player.get_node_or_null("HealthComponent")
			if hp_comp != null:
				hp_comp.call(&"heal", 999.0)
			if player.has_method(&"serialize_player"):
				GameSession.save_now(player)
			EventBus.notification_posted.emit("Day %d — Morning breaks! You slept until dawn and feel rested." % WorldClock.day_number, Color(1.0, 0.90, 0.50))
		else:
			EventBus.notification_posted.emit("Spawn point set to Bed! Press [E] again to sleep until next morning.", Color(0.95, 0.88, 0.56))
		return
	if piece_data.is_chest:
		ProceduralAudio.play_sfx(&"ui_click", -10.0)
		EventBus.chest_interacted.emit(self)
		return
	if provides_station != &"":
		var check: Dictionary = can_interact(player as Node3D)
		if not bool(check["ok"]):
			EventBus.notification_posted.emit(String(check["reason"]), Color(0.96, 0.56, 0.28))
			return
		ProceduralAudio.play_sfx(&"ui_click", -10.0)
		var lv: int = get_effective_station_level()
		EventBus.crafting_station_interacted.emit(provides_station, piece_data.display_name, self, lv)
		EventBus.task_event_triggered.emit(&"station_opened", provides_station, 1)
		return
	if piece_data.emits_heat and not fire_lit:
		fire_lit = true
		_update_flame_visual()
		NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": true})
		EventBus.notification_posted.emit("Relit Campfire.", Color(0.98, 0.65, 0.24))
		return
	if piece_data.is_portal:
		_use_portal(player)


func deposit_to_chest(item_id: StringName, amount: int) -> int:
	if piece_data == null or not piece_data.is_chest or amount <= 0:
		return 0
	var it: ItemData = ItemDatabase.get_item(item_id)
	if it == null:
		return 0
	var remaining: int = amount
	for entry: Dictionary in chest_items:
		if StringName(entry["id"]) == item_id:
			var space: int = it.max_stack - int(entry["amount"])
			if space > 0:
				var add_amt: int = mini(space, remaining)
				entry["amount"] = int(entry["amount"]) + add_amt
				remaining -= add_amt
				if remaining <= 0:
					break
	while remaining > 0 and chest_items.size() < MAX_CHEST_SLOTS:
		var add_amt: int = mini(it.max_stack, remaining)
		chest_items.append({"id": item_id, "amount": add_amt})
		remaining -= add_amt
	var deposited: int = amount - remaining
	if deposited > 0:
		_persist_chest()
		NetworkManager.broadcast_world_delta(&"update_chest", {"uid": uid, "items": serialize_chest_items()})
	return deposited


func withdraw_from_chest(index: int) -> Dictionary:
	if index < 0 or index >= chest_items.size():
		return {}
	var taken: Dictionary = chest_items[index].duplicate()
	chest_items.remove_at(index)
	_persist_chest()
	NetworkManager.broadcast_world_delta(&"update_chest", {"uid": uid, "items": serialize_chest_items()})
	return taken


func serialize_chest_items() -> Array:
	var out: Array = []
	for entry: Dictionary in chest_items:
		out.append({"id": String(entry["id"]), "amount": int(entry["amount"])})
	return out


func apply_chest_items(items_arr: Array) -> void:
	chest_items.clear()
	for entry_var: Variant in items_arr:
		if entry_var is Dictionary and chest_items.size() < MAX_CHEST_SLOTS:
			var d: Dictionary = entry_var as Dictionary
			chest_items.append({"id": StringName(String(d.get("id", ""))), "amount": int(d.get("amount", 1))})
	_persist_chest()


func _persist_chest() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["chest_items"] = serialize_chest_items()
			SaveManager.has_unsaved_changes = true
			return


func _use_portal(player: Node) -> void:
	var inv: Node = player.get_node_or_null("InventoryComponent")
	if inv != null and bool(inv.call(&"has_non_teleportable_ore")):
		EventBus.notification_posted.emit("Metal ores cannot pass through Portals! Sail them by ship instead.", Color(0.95, 0.38, 0.25))
		return

	var portals: Array[Node] = get_tree().get_nodes_in_group(&"portals")
	for p: Node in portals:
		if p != self and p is Node3D:
			(player as Node3D).global_position = (p as Node3D).global_position + Vector3(0.0, 1.2, 2.0)
			ProceduralAudio.play_sfx(&"forsaken_power", -6.0)
			EventBus.notification_posted.emit("Teleported through Runic Portal!", Color(0.65, 0.85, 1.0))
			return
	EventBus.notification_posted.emit("No paired Portal found! Build a second Runic Portal elsewhere.", Color(0.95, 0.72, 0.30))


func _tick_campfire(delta: float) -> void:
	# Check rain without roof & trapped smoke suffocation
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var roof_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.5, 0.0),
		global_position + Vector3(0.0, 10.0, 0.0),
		2
	)
	var has_roof: bool = not space.intersect_ray(roof_ray).is_empty()

	if fire_lit and WorldClock.is_raining_or_storm() and not has_roof:
		if NetworkManager.is_world_authority():
			fire_lit = false
			_update_flame_visual()
			NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": false})
			EventBus.notification_posted.emit("Rain extinguished an unsheltered Campfire!", Color(0.60, 0.78, 0.95))
		return

	if not fire_lit:
		return

	_smoke_timer += delta
	if _smoke_timer >= 2.2:
		_smoke_timer = 0.0
		var trapped_count: int = 0
		for sm: Node in get_tree().get_nodes_in_group(&"smoke_volumes"):
			if sm is SmokeVolume and (sm as SmokeVolume).source_fire_uid == uid and (sm as SmokeVolume).is_trapped:
				trapped_count += 1
		if trapped_count >= 4:
			if NetworkManager.is_world_authority():
				fire_lit = false
				_update_flame_visual()
				NetworkManager.broadcast_world_delta(&"set_fire_lit", {"uid": uid, "lit": false})
				EventBus.notification_posted.emit("Campfire smothered by trapped smoke! Build a roof chimney vent.", Color(0.85, 0.65, 0.45))
			return
		var puff: SmokeVolume = SmokeVolume.new()
		puff.source_fire_uid = uid
		get_tree().current_scene.add_child(puff)
		puff.global_position = global_position + Vector3(0.0, 0.65, 0.0)


func refresh_fire_visual() -> void:
	_update_flame_visual()


func _update_flame_visual() -> void:
	if _flame_mesh != null:
		_flame_mesh.visible = fire_lit


static func preload_piece_scene(id: StringName) -> PackedScene:
	if _piece_scene_cache.has(id):
		return _piece_scene_cache[id] as PackedScene
	var glb_path: String = _find_piece_glb_path(id)
	var ps: PackedScene = load(glb_path) as PackedScene if not glb_path.is_empty() else null
	_piece_scene_cache[id] = ps
	return ps


static func _find_piece_glb_path(id: StringName) -> String:
	var s_id: String = String(id)
	for dir_path: String in [
		"res://assets/models/buildings/stations/",
		"res://assets/models/buildings/processors/",
		"res://assets/models/buildings/furniture/",
		"res://assets/models/buildings/structures/",
		"res://assets/models/buildings/upgrades/",
	]:
		var candidate: String = "%s%s.glb" % [dir_path, s_id]
		if ResourceLoader.exists(candidate):
			return candidate
	return ""


func _build_geometry() -> void:
	var sz: Vector3 = piece_data.size if piece_data != null else Vector3(2.0, 2.0, 0.25)
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	col.position.y = sz.y * 0.5
	add_child(col)

	var ps: PackedScene = preload_piece_scene(piece_id)
	var loaded_glb: bool = false
	if ps != null:
		var inst: Node3D = ps.instantiate() as Node3D
		if inst != null:
			var em_glb: Color = piece_data.color * 0.25 if (piece_data != null and piece_data.is_portal) else Color.BLACK
			VisualRigAdapter.apply_nearest_filter(inst, Color.WHITE, em_glb)
			add_child(inst)
			var first_mesh: Array[Node] = inst.find_children("*", "MeshInstance3D", true, false)
			if not first_mesh.is_empty():
				_mesh_inst = first_mesh[0] as MeshInstance3D
			loaded_glb = true

	if not loaded_glb:
		_mesh_inst = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = sz
		_mesh_inst.mesh = bm
		_mesh_inst.position.y = sz.y * 0.5
		var tex_key: StringName = piece_data.texture_key if piece_data != null else &"wood"
		var base_col: Color = piece_data.color if piece_data != null else Color(0.55, 0.38, 0.22)
		var em: Color = base_col * 0.35 if (piece_data != null and piece_data.is_portal) else Color.BLACK
		_mesh_inst.material_override = PixelMaterialLibrary.get_material(tex_key, base_col, 0.85, em)
		add_child(_mesh_inst)

	if piece_data != null and piece_data.emits_heat:
		_flame_mesh = MeshInstance3D.new()
		var fm: SphereMesh = SphereMesh.new()
		fm.radius = 0.36
		fm.height = 0.65
		_flame_mesh.mesh = fm
		_flame_mesh.position.y = 0.55
		_flame_mesh.material_override = PixelMaterialLibrary.get_material(&"flame", Color(1.0, 0.52, 0.14), 0.2, Color(1.0, 0.45, 0.08) * 1.8)
		add_child(_flame_mesh)

		var light: OmniLight3D = OmniLight3D.new()
		light.position.y = 1.1
		light.light_color = Color(1.0, 0.64, 0.28)
		light.light_energy = 1.8
		light.omni_range = 11.0
		light.shadow_enabled = false # WebGL 2.0 budget
		_flame_mesh.add_child(light)


func serialize() -> Dictionary:
	var out: Dictionary = {
		"uid": uid,
		"piece_id": String(piece_id),
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot_y": rotation.y,
	}
	if piece_data != null and piece_data.is_chest:
		out["chest_items"] = serialize_chest_items()
	return out
