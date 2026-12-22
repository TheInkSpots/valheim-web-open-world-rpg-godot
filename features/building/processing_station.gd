class_name ProcessingStation
extends BuildPiece
## Automated, time-based processing machine driven by ProcessorConfig (.tres):
## Charcoal Kiln, Smelter, Blast Furnace, Spinning Wheel, and Windmill.
## Supports dual physical zones (Input/Output hopper + side Fuel Hatch), Shift+E batch load,
## world-space queue billboard, and deterministic timestamp catch-up (simulate_to_time).

var config: ProcessorConfig = null
var fuel: int = 0
var input_queue: Array[StringName] = []
var output_buffer: Array[StringName] = []
var cycle_progress: float = 0.0
var last_world_time: float = 0.0

var _status_label: Label3D = null
var _rotor_node: Node3D = null
var _fuel_hatch: Area3D = null
var _sim_timer: float = 0.0
var _smoke_acc: float = 0.0


func setup(p_uid: String, p_data: BuildPieceData) -> void:
	super.setup(p_uid, p_data)
	if p_data != null and not p_data.processor_config_path.is_empty():
		var res: Resource = load(p_data.processor_config_path)
		if res is ProcessorConfig:
			config = res as ProcessorConfig
	last_world_time = WorldClock.get_total_world_seconds()


func _ready() -> void:
	super._ready()
	add_to_group(&"processing_stations")
	_build_processor_extras()
	_refresh_status_label()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if config == null:
		return

	if _rotor_node != null and not input_queue.is_empty() and (not config.requires_fuel or fuel >= config.fuel_per_item):
		var spin_rate: float = 1.6 if not config.uses_wind else lerpf(0.25, 3.2, clampf(get_effective_wind_efficiency(), 0.0, 1.0))
		_rotor_node.rotate_z(spin_rate * delta)

	_sim_timer += delta
	if _sim_timer >= 0.5:
		_sim_timer = 0.0
		if NetworkManager.is_world_authority():
			var prev_out: int = output_buffer.size()
			var prev_q: int = input_queue.size()
			simulate_to_time(WorldClock.get_total_world_seconds(), get_effective_wind_efficiency())
			if output_buffer.size() != prev_out or input_queue.size() != prev_q:
				_persist_processor()
				NetworkManager.broadcast_world_delta(&"update_processor", {"uid": uid, "state": serialize_processor_state()})
		_refresh_status_label()

	if config.emits_smoke and not input_queue.is_empty() and (not config.requires_fuel or fuel >= config.fuel_per_item):
		_smoke_acc += delta
		if _smoke_acc >= 2.8:
			_smoke_acc = 0.0
			var puff: SmokeVolume = SmokeVolume.new()
			puff.source_fire_uid = uid
			get_tree().current_scene.add_child(puff)
			var sz_y: float = piece_data.size.y if piece_data != null else 2.0
			puff.global_position = global_position + Vector3(0.0, sz_y + 0.35, 0.0)


func get_effective_wind_efficiency() -> float:
	if config == null or not config.uses_wind:
		return 1.0
	var base: float = clampf(WorldClock.wind_strength, 0.0, 1.0)
	return base * (0.5 if _has_roof_cover() else 1.0)


func simulate_to_time(now_world_time: float, wind_efficiency: float = 1.0) -> void:
	if config == null:
		return
	var dt: float = maxf(0.0, now_world_time - last_world_time)
	last_world_time = now_world_time
	if dt <= 0.0 or input_queue.is_empty():
		return

	var effective_cycle_time: float = maxf(0.5, config.base_cycle_seconds)
	if config.uses_wind:
		effective_cycle_time = lerpf(60.0, 10.0, clampf(wind_efficiency, 0.0, 1.0))

	while dt > 0.0 and not input_queue.is_empty():
		if config.requires_fuel and fuel < config.fuel_per_item:
			break
		if output_buffer.size() >= config.max_output_buffer:
			break
		var needed: float = effective_cycle_time - cycle_progress
		if dt >= needed:
			dt -= needed
			cycle_progress = 0.0
			if config.requires_fuel:
				fuel -= config.fuel_per_item
			var raw_id: StringName = input_queue.pop_front()
			if config.recipe_map.has(raw_id):
				output_buffer.append(StringName(config.recipe_map[raw_id]))
		else:
			cycle_progress += dt
			dt = 0.0
	_refresh_status_label()


func get_interact_prompt() -> String:
	if config == null:
		return ""
	var dname: String = LocaleManager.tr_key_or("PIECE_" + String(config.processor_id).to_upper(), config.display_name)
	if not output_buffer.is_empty():
		return tr("INTERACT_PROC_COLLECT_FMT") % [dname, output_buffer.size(), input_queue.size(), config.max_input_queue]
	return tr("INTERACT_PROC_LOAD_FMT") % [dname, input_queue.size(), config.max_input_queue]


func interact(player: Node) -> void:
	if config == null:
		return
	var inv: InventoryComponent = player.get_node_or_null("InventoryComponent") as InventoryComponent
	if inv == null:
		return

	# Priority 1: collect completed outputs
	if not output_buffer.is_empty():
		var collected: int = 0
		var remaining_out: Array[StringName] = []
		for out_id: StringName in output_buffer:
			if inv.add_item(out_id, 1):
				collected += 1
				EventBus.task_event_triggered.emit(&"ore_smelted", out_id, 1)
			else:
				remaining_out.append(out_id)
		output_buffer = remaining_out
		if collected > 0:
			ProceduralAudio.play_sfx(&"pickup", -7.0)
			EventBus.notification_posted.emit("Collected %d item(s) from %s!" % [collected, config.display_name], Color(0.65, 0.96, 0.65))
			_sync_state()
		return

	# Priority 2: feed matching raw input(s)
	var batch: bool = Input.is_key_pressed(KEY_SHIFT)
	var loaded: int = _feed_inputs(inv, batch)
	if loaded > 0:
		ProceduralAudio.play_sfx(&"ui_click", -8.0)
		EventBus.notification_posted.emit("Loaded %d into %s (%d/%d)." % [loaded, config.display_name, input_queue.size(), config.max_input_queue], Color(0.95, 0.85, 0.45))
		_sync_state()
	elif input_queue.size() >= config.max_input_queue:
		EventBus.notification_posted.emit("%s queue is full!" % config.display_name, Color(0.95, 0.62, 0.25))
	elif not config.reject_hint.is_empty():
		EventBus.notification_posted.emit(config.reject_hint, Color(0.95, 0.58, 0.28))


func feed_fuel_from_player(player: Node) -> int:
	if config == null or not config.requires_fuel:
		return 0
	var inv: InventoryComponent = player.get_node_or_null("InventoryComponent") as InventoryComponent
	if inv == null:
		return 0
	var batch: bool = Input.is_key_pressed(KEY_SHIFT)
	var added: int = 0
	while fuel < config.max_fuel and inv.has_item(config.fuel_item, 1):
		inv.remove_item(config.fuel_item, 1)
		fuel += 1
		added += 1
		if not batch:
			break
	if added > 0:
		ProceduralAudio.play_sfx(&"ui_click", -8.0)
		EventBus.notification_posted.emit("Added %d %s (%d/%d)." % [added, String(config.fuel_item), fuel, config.max_fuel], Color(0.95, 0.72, 0.30))
		_sync_state()
	else:
		EventBus.notification_posted.emit("Need %s to fuel %s (or already full)." % [String(config.fuel_item), config.display_name], Color(0.95, 0.55, 0.28))
	return added


func try_feed_item(item_id: StringName) -> Dictionary:
	if config == null:
		return {"ok": false, "reason": "No processor config"}
	if not config.recipe_map.has(item_id):
		return {"ok": false, "reason": config.reject_hint}
	if input_queue.size() >= config.max_input_queue:
		return {"ok": false, "reason": "%s queue is full!" % config.display_name}
	input_queue.append(item_id)
	_sync_state()
	return {"ok": true, "reason": ""}


func _feed_inputs(inv: InventoryComponent, batch: bool) -> int:
	var loaded: int = 0
	for raw_var: Variant in config.recipe_map.keys():
		var raw_id: StringName = raw_var as StringName
		while input_queue.size() < config.max_input_queue and inv.has_item(raw_id, 1):
			inv.remove_item(raw_id, 1)
			input_queue.append(raw_id)
			loaded += 1
			if not batch:
				return loaded
	return loaded


func serialize_processor_state() -> Dictionary:
	var q_arr: Array = []
	for s: StringName in input_queue:
		q_arr.append(String(s))
	var o_arr: Array = []
	for s: StringName in output_buffer:
		o_arr.append(String(s))
	return {
		"fuel": fuel,
		"input_queue": q_arr,
		"output_buffer": o_arr,
		"cycle_progress": cycle_progress,
		"last_world_time": last_world_time,
	}


func apply_processor_state(state: Dictionary) -> void:
	fuel = int(state.get("fuel", 0))
	input_queue.clear()
	for v: Variant in state.get("input_queue", []):
		input_queue.append(StringName(String(v)))
	output_buffer.clear()
	for v: Variant in state.get("output_buffer", []):
		output_buffer.append(StringName(String(v)))
	cycle_progress = float(state.get("cycle_progress", 0.0))
	last_world_time = float(state.get("last_world_time", WorldClock.get_total_world_seconds()))
	if NetworkManager.is_world_authority():
		simulate_to_time(WorldClock.get_total_world_seconds(), get_effective_wind_efficiency())
	_refresh_status_label()


func serialize() -> Dictionary:
	var out: Dictionary = super.serialize()
	out["processor_state"] = serialize_processor_state()
	return out


func _sync_state() -> void:
	_persist_processor()
	_refresh_status_label()
	NetworkManager.broadcast_world_delta(&"update_processor", {"uid": uid, "state": serialize_processor_state()})


func _persist_processor() -> void:
	var saved: Array = SaveManager.world_deltas.get("placed_buildings", [])
	for i: int in range(saved.size()):
		if saved[i] is Dictionary and String((saved[i] as Dictionary).get("uid", "")) == uid:
			(saved[i] as Dictionary)["processor_state"] = serialize_processor_state()
			SaveManager.has_unsaved_changes = true
			return


func _refresh_status_label() -> void:
	if _status_label == null or config == null:
		return
	var next_sec: int = 0
	if not input_queue.is_empty():
		var eff_t: float = lerpf(60.0, 10.0, clampf(get_effective_wind_efficiency(), 0.0, 1.0)) if config.uses_wind else config.base_cycle_seconds
		next_sec = maxi(0, int(ceil(eff_t - cycle_progress)))
	var fuel_txt: String = "Fuel: %d/%d | " % [fuel, config.max_fuel] if config.requires_fuel else ""
	var wind_txt: String = " | Wind: %d%%" % int(round(get_effective_wind_efficiency() * 100.0)) if config.uses_wind else ""
	_status_label.text = "%s\n%sQueue: %d/%d | Ready: %d | Next: %ds%s" % [
		config.display_name,
		fuel_txt,
		input_queue.size(),
		config.max_input_queue,
		output_buffer.size(),
		next_sec,
		wind_txt,
	]


func _build_processor_extras() -> void:
	var sz: Vector3 = piece_data.size if piece_data != null else Vector3(2.0, 2.0, 2.0)
	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, sz.y + 0.95, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 24
	_status_label.outline_size = 6
	_status_label.visibility_range_end = 14.0
	add_child(_status_label)

	if config != null and (config.uses_wind or config.processor_id == &"spinning_wheel"):
		_rotor_node = Node3D.new()
		_rotor_node.position = Vector3(0.0, sz.y * (0.85 if config.uses_wind else 0.55), sz.z * 0.5 + 0.25)
		add_child(_rotor_node)
		var blade_len: float = 3.2 if config.uses_wind else 1.0
		for i: int in range(4):
			var arm: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(0.28, blade_len * 0.5, 0.08)
			arm.mesh = bm
			arm.position = Vector3(0.0, blade_len * 0.25, 0.0).rotated(Vector3.FORWARD, float(i) * PI * 0.5)
			arm.rotation.z = float(i) * PI * 0.5
			arm.material_override = PixelMaterialLibrary.get_material(&"wood_sail", Color(0.92, 0.86, 0.72))
			_rotor_node.add_child(arm)

	if config != null and config.requires_fuel:
		_fuel_hatch = Area3D.new()
		_fuel_hatch.name = "FuelHatch"
		_fuel_hatch.position = Vector3(sz.x * 0.5 + 0.55, 0.9, 0.0)
		_fuel_hatch.collision_layer = 16
		_fuel_hatch.collision_mask = 0
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.9, 1.2, 0.9)
		col.shape = box
		_fuel_hatch.add_child(col)
		var hatch_mesh: MeshInstance3D = MeshInstance3D.new()
		var hm: BoxMesh = BoxMesh.new()
		hm.size = Vector3(0.45, 0.55, 0.45)
		hatch_mesh.mesh = hm
		hatch_mesh.material_override = PixelMaterialLibrary.get_material(&"coal_hatch", Color(0.18, 0.16, 0.15), 0.7, Color(0.9, 0.35, 0.1) * 0.35)
		_fuel_hatch.add_child(hatch_mesh)
		var hatch_script: GDScript = GDScript.new()
		hatch_script.source_code = """
extends Area3D
var station: Node = null
func get_interact_prompt() -> String:
	if station == null:
		return ""
	return tr("INTERACT_PROC_COAL_FMT") % [int(station.get(&"fuel")), int(station.config.max_fuel) if station.config != null else 20]
func interact(player: Node) -> void:
	if station != null and station.has_method(&"feed_fuel_from_player"):
		station.call(&"feed_fuel_from_player", player)
"""
		hatch_script.reload()
		_fuel_hatch.set_script(hatch_script)
		_fuel_hatch.set(&"station", self)
		add_child(_fuel_hatch)
