class_name GameSession
extends RefCounted
## Facade over SaveManager + ProfileStore + NetworkManager for session-level flows that
## were previously copy-pasted across MainGame, GM Test Map, InventoryScreen and beds:
## "save now", "save as <name>", and "save & exit to menu". Callers stay one-liners and
## world meta cards (day, bosses hung, seed text, modifiers) are always kept in sync.

const MAIN_MENU_SCENE: String = "res://features/ui/main_menu.tscn"


## Saves the active world. `record_meta` also refreshes the world card + last session.
static func save_now(player: Node, record_meta: bool = true) -> bool:
	if player == null or not player.has_method(&"serialize_player"):
		return false
	var ok: bool = SaveManager.save_world(player.call(&"serialize_player"))
	if ok and record_meta:
		record_world_meta()
	return ok


## Saves the active world under a new player-chosen name (Save As).
static func save_as(player: Node, save_name: String) -> bool:
	if player == null or not player.has_method(&"serialize_player"):
		return false
	var prev_meta: Dictionary = ProfileStore.load_world_meta(SaveManager.active_world_name)
	var ok: bool = SaveManager.save_world_as(save_name, player.call(&"serialize_player"))
	if ok:
		record_world_meta(prev_meta)
	return ok


## Writes `<world>.meta.json` (keeps the original seed text & modifiers) + last session.
static func record_world_meta(source_meta: Dictionary = {}) -> void:
	var wn: String = SaveManager.active_world_name
	var meta: Dictionary = source_meta if not source_meta.is_empty() else ProfileStore.load_world_meta(wn)
	var seed_text: String = String(meta.get("seed_text", str(SaveManager.active_world_seed)))
	var mods: Dictionary = ProfileStore.active_world_modifiers
	if mods.is_empty():
		var meta_mods: Variant = meta.get("modifiers", {})
		mods = meta_mods if meta_mods is Dictionary else {}
	var hung: int = (SaveManager.world_deltas.get("hung_trophies", []) as Array).size()
	ProfileStore.save_world_meta(wn, seed_text, mods, WorldClock.day_number, hung)
	ProfileStore.save_last_session(ProfileStore.active_character_id, wn)


## Saves, disconnects multiplayer and returns to the main menu.
static func save_and_exit_to_menu(tree: SceneTree, player: Node, record_meta: bool = true) -> void:
	save_now(player, record_meta)
	NetworkManager.disconnect_session()
	if tree != null:
		tree.change_scene_to_file(MAIN_MENU_SCENE)
