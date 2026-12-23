class_name RuinLootChest
extends StaticBody3D
## Deterministic single-roll loot chest inside static ruins and procedural dungeons.
## Lives on collision layer 1|16 (never joins "build_pieces"). Persists remaining slots in
## SaveManager.world_deltas["poi_chests"] or DungeonDeltaStore so players cannot reload-reroll.

const MAX_CHEST_SLOTS: int = 10

var chest_uid: String = ""
var dungeon_id: String = ""
var dungeon_chest_idx: int = -1
var display_name: String = "Ancient Chest"
var chest_items: Array[Dictionary] = []
var chest_revision: int = 0
var _initialized_loot: bool = false


func setup_ruin_chest(p_uid: String, p_name: String, loot_table_path: String, roll_seed: int) -> void:
	chest_uid = p_uid
	display_name = p_name
	_init_loot(loot_table_path, roll_seed)


func setup_dungeon_chest(p_dungeon_id: String, p_idx: int, p_name: String, loot_table_path: String, roll_seed: int) -> void:
	dungeon_id = p_dungeon_id
	dungeon_chest_idx = p_idx
	chest_uid = "%s_c%d" % [p_dungeon_id, p_idx]
	display_name = p_name
	_init_loot(loot_table_path, roll_seed)


func _init_loot(loot_table_path: String, roll_seed: int) -> void:
	if _initialized_loot:
		return
	_initialized_loot = true
	if not dungeon_id.is_empty():
		var saved_d: Variant = DungeonDeltaStore.get_chest_items(dungeon_id, dungeon_chest_idx)
		if saved_d is Array:
			apply_chest_items(saved_d as Array, false)
			return
	else:
		var poi_map: Dictionary = SaveManager.world_deltas.get("poi_chests", {})
		if poi_map.has(chest_uid):
			apply_chest_items(poi_map[chest_uid] as Array, false)
			return

	var rolled: Array[Dictionary] = []
	if not loot_table_path.is_empty() and ResourceLoader.exists(loot_table_path):
		var lt: LootTable = load(loot_table_path) as LootTable
		if lt != null:
			rolled = lt.roll_loot(roll_seed)
	chest_items = rolled
	_persist_items()


func _ready() -> void:
	add_to_group(&"ruin_chests")
	collision_layer = 1 | 16 # Layer 1 + Interactable (NOT Layer 2 / build_pieces)
	collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(1.15, 0.72, 0.72)
	col.shape = bs
	col.position.y = 0.36
	add_child(col)

	var ps: PackedScene = BuildPiece.preload_piece_scene(&"wood_chest")
	if ps != null:
		var vis: Node3D = ps.instantiate() as Node3D
		if vis != null:
			VisualRigAdapter.apply_nearest_filter(vis, Color(0.88, 0.80, 0.66))
			add_child(vis)
			return
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.15, 0.72, 0.72)
	mi.mesh = bm
	mi.position.y = 0.36
	mi.material_override = PixelMaterialLibrary.get_material(&"ruin_chest", Color(0.46, 0.30, 0.16))
	add_child(mi)


const _RUIN_NAME_KEYS: Dictionary = {
	"Meadows Shack": "RUIN_RUIN_MEADOWS_SHACK",
	"Watchtower Ruin": "RUIN_RUIN_WATCHTOWER",
	"Standing Stones": "RUIN_RUIN_STANDING_STONES",
	"Black Forest Stone Tower": "RUIN_RUIN_BF_STONE_TOWER",
	"Forest Bridge Outpost": "RUIN_RUIN_BF_BRIDGE_OUTPOST",
	"Swamp Stilted Shack": "RUIN_RUIN_SWAMP_SHACK",
	"Mountain Keep": "RUIN_RUIN_MOUNTAIN_KEEP",
	"Plains Pillar Camp": "RUIN_RUIN_PLAINS_PILLAR_CAMP",
	"Coastal Shipwreck": "RUIN_RUIN_SHIPWRECK",
}
const _DUNGEON_NAME_KEYS: Dictionary = {
	"Burial Chambers": "DUNGEON_BURIAL_CHAMBER",
	"Sunken Crypts": "DUNGEON_SUNKEN_CRYPT",
	"Frost Caves": "DUNGEON_FROST_CAVE",
	"Infested Mines": "DUNGEON_INFESTED_MINE",
}


func _localized_display_name() -> String:
	if display_name.ends_with(" Chest"):
		var base: String = display_name.trim_suffix(" Chest")
		var key: String = String(_RUIN_NAME_KEYS.get(base, ""))
		var loc_base: String = LocaleManager.tr_key_or(key, base) if not key.is_empty() else base
		return tr("RUIN_CHEST_FMT") % loc_base
	if display_name.ends_with(" Vault"):
		var base: String = display_name.trim_suffix(" Vault")
		var key: String = String(_DUNGEON_NAME_KEYS.get(base, ""))
		var loc_base: String = LocaleManager.tr_key_or(key, base) if not key.is_empty() else base
		return tr("DUNGEON_VAULT_FMT") % loc_base
	if display_name == "Ancient Chest":
		return tr("OBJ_ANCIENT_CHEST")
	return display_name


func get_interact_prompt() -> String:
	return tr("INTERACT_LOOT_CHEST_FMT") % [_localized_display_name(), chest_items.size(), MAX_CHEST_SLOTS]


func interact(_player: Node) -> void:
	ProceduralAudio.play_sfx(&"ui_click", -10.0)
	EventBus.chest_interacted.emit(self)


func deposit_to_chest(item_id: StringName, amount: int) -> int:
	if amount <= 0:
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
		chest_revision += 1
		_persist_items()
		if NetworkManager.is_world_authority() and NetworkManager.is_multiplayer_active:
			NetworkManager.notify_chest_watchers(chest_uid, chest_revision, serialize_chest_items())
	return deposited


func withdraw_from_chest(index: int) -> Dictionary:
	if index < 0 or index >= chest_items.size():
		return {}
	var taken: Dictionary = chest_items[index].duplicate()
	chest_items.remove_at(index)
	chest_revision += 1
	_persist_items()
	if NetworkManager.is_world_authority() and NetworkManager.is_multiplayer_active:
		NetworkManager.notify_chest_watchers(chest_uid, chest_revision, serialize_chest_items())
	return taken


func serialize_chest_items() -> Array:
	var out: Array = []
	for entry: Dictionary in chest_items:
		out.append({"id": String(entry["id"]), "amount": int(entry["amount"])})
	return out


func apply_chest_items(items_arr: Array, persist: bool = true, new_revision: int = -1) -> void:
	chest_items.clear()
	for entry_var: Variant in items_arr:
		if entry_var is Dictionary and chest_items.size() < MAX_CHEST_SLOTS:
			var d: Dictionary = entry_var as Dictionary
			chest_items.append({"id": StringName(String(d.get("id", ""))), "amount": int(d.get("amount", 1))})
	if new_revision >= 0:
		chest_revision = new_revision
	if persist:
		_persist_items()


func _persist_items() -> void:
	if not dungeon_id.is_empty():
		DungeonDeltaStore.set_chest_items(dungeon_id, dungeon_chest_idx, serialize_chest_items())
		return
	if not SaveManager.world_deltas.has("poi_chests"):
		SaveManager.world_deltas["poi_chests"] = {}
	(SaveManager.world_deltas["poi_chests"] as Dictionary)[chest_uid] = serialize_chest_items()
	SaveManager.has_unsaved_changes = true
