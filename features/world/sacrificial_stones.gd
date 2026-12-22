class_name SacrificialStones
extends Node3D
## Central World Origin monument at (0, 0) featuring 8 Boss Trophy Hooks.
## Hang defeated Boss Trophies to unlock their Forsaken Power; interact again to equip it.

var _hook_visuals: Dictionary = {} # StringName -> Node3D


func _ready() -> void:
	_build_stone_circle()
	refresh_hung_trophies()
	NetworkManager.remote_world_delta_received.connect(_on_remote_world_delta)


func _on_remote_world_delta(delta_type: StringName, payload: Dictionary) -> void:
	if delta_type == &"hang_trophy":
		var boss_id: StringName = StringName(String(payload.get("boss_id", "")))
		if boss_id != &"":
			SaveManager.mark_trophy_hung(boss_id)
			refresh_hung_trophies()


func _build_stone_circle() -> void:
	# Central carved Nordic rune dais
	var dais: MeshInstance3D = MeshInstance3D.new()
	var dm: CylinderMesh = CylinderMesh.new()
	dm.top_radius = 6.5
	dm.bottom_radius = 7.2
	dm.height = 0.45
	dm.radial_segments = 16
	dais.mesh = dm
	dais.position.y = 0.2
	dais.material_override = PixelMaterialLibrary.get_material(&"sacrificial_dais", Color(0.42, 0.44, 0.48))
	add_child(dais)

	var order: Array[StringName] = ItemDatabase.boss_order
	var count: int = maxi(1, order.size())
	for i: int in range(count):
		var boss_id: StringName = order[i]
		var boss: BossData = ItemDatabase.get_boss(boss_id)
		var angle: float = (float(i) / float(count)) * TAU
		var radius: float = 9.5

		var hook_body: StaticBody3D = StaticBody3D.new()
		hook_body.name = "Stone_%s" % String(boss_id)
		hook_body.position = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		hook_body.look_at_from_position(hook_body.position, Vector3(0.0, 0.0, 0.0), Vector3.UP)
		hook_body.collision_layer = 1 | 16
		hook_body.collision_mask = 0
		hook_body.set_script(_create_stone_hook_script())
		hook_body.set(&"boss_id", boss_id)
		hook_body.set(&"parent_circle", self)
		add_child(hook_body)

		var col: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = Vector3(1.6, 4.4, 0.9)
		col.shape = bs
		col.position.y = 2.2
		hook_body.add_child(col)

		var stone_glb: String = "res://assets/models/world/altars/sacrificial_stone.glb"
		if ResourceLoader.exists(stone_glb):
			var sp: PackedScene = load(stone_glb) as PackedScene
			if sp != null:
				var s_inst: Node3D = sp.instantiate() as Node3D
				VisualRigAdapter.apply_nearest_filter(s_inst)
				hook_body.add_child(s_inst)
		else:
			var monolith: MeshInstance3D = MeshInstance3D.new()
			var mm: BoxMesh = BoxMesh.new()
			mm.size = Vector3(1.5, 4.3, 0.75)
			monolith.mesh = mm
			monolith.position.y = 2.15
			monolith.material_override = PixelMaterialLibrary.get_material(&"monolith", Color(0.36, 0.38, 0.42), 0.9, boss.accent_color * 0.15)
			hook_body.add_child(monolith)

		var trophy_node: Node3D = null
		var t_glb: String = "res://assets/models/items/trophies/%s.glb" % String(boss.trophy_item_id)
		if ResourceLoader.exists(t_glb):
			var tp: PackedScene = load(t_glb) as PackedScene
			if tp != null:
				trophy_node = tp.instantiate() as Node3D
				VisualRigAdapter.apply_nearest_filter(trophy_node)
		if trophy_node == null:
			var trophy_mesh: MeshInstance3D = MeshInstance3D.new()
			var tm: SphereMesh = SphereMesh.new()
			tm.radius = 0.48
			tm.height = 0.96
			trophy_mesh.mesh = tm
			trophy_mesh.material_override = PixelMaterialLibrary.get_material(boss.trophy_item_id, boss.accent_color, 0.4, boss.accent_color * 0.85)
			trophy_node = trophy_mesh
		trophy_node.position = Vector3(0.0, 2.3, -0.52)
		trophy_node.visible = false
		hook_body.add_child(trophy_node)
		_hook_visuals[boss_id] = trophy_node


func refresh_hung_trophies() -> void:
	for boss_id: StringName in _hook_visuals.keys():
		var mesh: Node3D = _hook_visuals[boss_id] as Node3D
		if is_instance_valid(mesh):
			mesh.visible = SaveManager.is_trophy_hung(boss_id)


func interact_stone(boss_id: StringName, player: Node) -> void:
	var boss: BossData = ItemDatabase.get_boss(boss_id)
	if boss == null:
		return

	var bkey: String = "BOSS_%s" % String(boss_id).to_upper()
	var bname: String = LocaleManager.tr_key_or(bkey + "_NAME", boss.display_name)
	var pname: String = LocaleManager.tr_key_or(bkey + "_POWER", boss.forsaken_power_name)
	var pdesc: String = LocaleManager.tr_key_or(bkey + "_POWER_DESC", boss.forsaken_power_desc)

	if SaveManager.is_trophy_hung(boss_id):
		var stats: Node = player.get_node_or_null("SurvivalStatsComponent")
		if stats != null and stats.has_method(&"equip_forsaken_power"):
			stats.call(&"equip_forsaken_power", boss_id)
			ProceduralAudio.play_sfx(&"forsaken_power", -6.0)
			EventBus.notification_posted.emit(tr("NOTIFY_STONE_EQUIPPED_FMT") % [pname, pdesc], boss.accent_color)
		return

	var inv: Node = player.get_node_or_null("InventoryComponent")
	if inv != null and inv.call(&"has_item", boss.trophy_item_id, 1):
		inv.call(&"remove_item", boss.trophy_item_id, 1)
		SaveManager.mark_trophy_hung(boss_id)
		NetworkManager.broadcast_world_delta(&"hang_trophy", {"boss_id": String(boss_id)})
		EventBus.task_event_triggered.emit(&"trophy_hung", boss_id, 1)
		refresh_hung_trophies()
		var stats: Node = player.get_node_or_null("SurvivalStatsComponent")
		if stats != null and stats.has_method(&"equip_forsaken_power"):
			stats.call(&"equip_forsaken_power", boss_id)
		ProceduralAudio.play_sfx(&"forsaken_power", -4.0)
		EventBus.notification_posted.emit(
			tr("NOTIFY_STONE_HUNG_FMT") % [bname, pname],
			boss.accent_color
		)
	else:
		EventBus.notification_posted.emit(
			tr("NOTIFY_STONE_NEED_FMT") % [bname, pname],
			Color(0.85, 0.80, 0.65)
		)


static func _create_stone_hook_script() -> GDScript:
	var s: GDScript = GDScript.new()
	s.source_code = """
extends StaticBody3D
var boss_id: StringName = &"eikthyr"
var parent_circle: Node = null

func get_interact_prompt() -> String:
	var boss: BossData = ItemDatabase.get_boss(boss_id)
	if boss == null:
		return tr("INTERACT_STONE_FALLBACK")
	var bkey: String = "BOSS_%s" % String(boss_id).to_upper()
	var bname: String = LocaleManager.tr_key_or(bkey + "_NAME", boss.display_name)
	if SaveManager.is_trophy_hung(boss_id):
		var pname: String = LocaleManager.tr_key_or(bkey + "_POWER", boss.forsaken_power_name)
		return tr("INTERACT_STONE_EQUIP_FMT") % [pname, bname]
	return tr("INTERACT_STONE_HANG_FMT") % bname

func interact(player: Node) -> void:
	if parent_circle != null:
		parent_circle.call(&"interact_stone", boss_id, player)
"""
	s.reload()
	return s
