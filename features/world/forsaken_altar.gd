class_name ForsakenAltar
extends StaticBody3D
## Procedural Boss Summoning Altar placed in each biome.
## Consumes the boss's tribute offering items and summons the Forsaken Boss.

signal boss_summoned(boss_id: StringName, spawn_position: Vector3)

var boss_id: StringName = &"eikthyr"
var _boss_data: BossData


func setup(p_boss_id: StringName) -> void:
	boss_id = p_boss_id
	_boss_data = ItemDatabase.get_boss(boss_id)


func _ready() -> void:
	if _boss_data == null:
		_boss_data = ItemDatabase.get_boss(boss_id)
	collision_layer = 1 | 16
	collision_mask = 0
	_build_altar_mesh()


func _build_altar_mesh() -> void:
	var accent: Color = _boss_data.accent_color if _boss_data != null else Color(0.85, 0.25, 0.20)

	var col: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 2.6
	cyl.height = 1.4
	col.shape = cyl
	col.position.y = 0.7
	add_child(col)

	var altar_glb: String = "res://assets/models/world/altars/forsaken_altar.glb"
	if ResourceLoader.exists(altar_glb):
		var ap: PackedScene = load(altar_glb) as PackedScene
		if ap != null:
			var a_inst: Node3D = ap.instantiate() as Node3D
			a_inst.scale = Vector3(1.6, 1.6, 1.6)
			VisualRigAdapter.apply_nearest_filter(a_inst, Color.WHITE, accent * 0.4)
			add_child(a_inst)
	else:
		var base: MeshInstance3D = MeshInstance3D.new()
		var bm: CylinderMesh = CylinderMesh.new()
		bm.top_radius = 2.4
		bm.bottom_radius = 2.9
		bm.height = 1.2
		bm.radial_segments = 8
		base.mesh = bm
		base.position.y = 0.6
		base.material_override = PixelMaterialLibrary.get_material(&"altar_stone", Color(0.32, 0.34, 0.38))
		add_child(base)

	# Four rune pillars surrounding the offering bowl
	for i: int in range(4):
		var ang: float = float(i) * PI * 0.5 + PI * 0.25
		var pillar: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.75, 4.2, 0.75)
		pillar.mesh = pm
		pillar.position = Vector3(cos(ang) * 3.6, 2.1, sin(ang) * 3.6)
		pillar.material_override = PixelMaterialLibrary.get_material(&"altar_pillar", Color(0.28, 0.30, 0.34), 0.85, accent * 0.35)
		add_child(pillar)

	var bowl: MeshInstance3D = MeshInstance3D.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 0.7
	bowl.mesh = sphere
	bowl.position.y = 1.45
	bowl.material_override = PixelMaterialLibrary.get_material(&"altar_bowl", accent, 0.4, accent * 0.9)
	add_child(bowl)


func get_interact_prompt() -> String:
	if _boss_data == null:
		return tr("INTERACT_ALTAR_FALLBACK")
	var offering: ItemData = ItemDatabase.get_item(_boss_data.summoning_item_id)
	var offering_fallback: String = offering.display_name if offering != null else String(_boss_data.summoning_item_id)
	var offering_name: String = LocaleManager.tr_key_or("ITEM_" + String(_boss_data.summoning_item_id).to_upper(), offering_fallback)
	var bname: String = LocaleManager.tr_key_or("BOSS_%s_NAME" % String(_boss_data.id).to_upper(), _boss_data.display_name)
	return tr("INTERACT_ALTAR_SUMMON_FMT") % [_boss_data.summoning_count, offering_name, bname]


func interact(player: Node) -> void:
	if _boss_data == null:
		return
	var inv: Node = player.get_node_or_null("InventoryComponent")
	if inv == null:
		return
	var bname: String = LocaleManager.tr_key_or("BOSS_%s_NAME" % String(_boss_data.id).to_upper(), _boss_data.display_name)
	if not inv.call(&"has_item", _boss_data.summoning_item_id, _boss_data.summoning_count):
		var offering: ItemData = ItemDatabase.get_item(_boss_data.summoning_item_id)
		var offering_fallback: String = offering.display_name if offering != null else String(_boss_data.summoning_item_id)
		var offering_name: String = LocaleManager.tr_key_or("ITEM_" + String(_boss_data.summoning_item_id).to_upper(), offering_fallback)
		EventBus.notification_posted.emit(
			tr("NOTIFY_ALTAR_REQUIRE_FMT") % [_boss_data.summoning_count, offering_name, bname],
			Color(0.95, 0.42, 0.25)
		)
		return

	inv.call(&"remove_item", _boss_data.summoning_item_id, _boss_data.summoning_count)
	ProceduralAudio.play_sfx(&"boss_horn", -3.0, 0.02)
	var btitle: String = LocaleManager.tr_key_or("BOSS_%s_TITLE" % String(_boss_data.id).to_upper(), _boss_data.title)
	EventBus.notification_posted.emit(tr("NOTIFY_ALTAR_AWAKEN_FMT") % [bname, btitle], _boss_data.accent_color)
	boss_summoned.emit(boss_id, global_position + Vector3(0.0, 1.5, 8.0))
	var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.5, 8.0)
	if NetworkManager.is_world_authority():
		get_tree().call_group(&"boss_spawner_listeners", &"spawn_forsaken_boss", boss_id, spawn_pos)
	else:
		NetworkManager.request_summon_boss(boss_id, spawn_pos)
