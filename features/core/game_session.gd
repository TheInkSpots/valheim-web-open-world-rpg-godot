class_name GameSession
extends RefCounted
## Facade over SaveManager + ProfileStore + NetworkManager for session-level flows that
## were previously copy-pasted across MainGame, GM Test Map, InventoryScreen and beds:
## "save now", "save as <name>", and "save & exit to menu". Callers stay one-liners and
## world meta cards (day, bosses hung, seed text, modifiers) are always kept in sync.

const MAIN_MENU_SCENE: String = "res://features/ui/main_menu.tscn"


## Saves the active session.
## Option A (Valheim-style portable character + Host-owned world):
## - Always persists the local Viking's portable progression + per-`world_id` bookmark to `ProfileStore`.
## - Solo / Host also writes the authoritative `.vweb` world save (`SaveManager.save_world`).
## - Non-host P2P Guests never overwrite a local `.vweb` with partial streamed chunks.
static func save_now(player: Node, record_meta: bool = true) -> bool:
	if player == null or not player.has_method(&"serialize_player"):
		return false
	var char_ok: bool = save_character_now(player)
	var is_remote_guest: bool = NetworkManager.is_multiplayer_active and not NetworkManager.is_world_authority()
	if is_remote_guest:
		SaveManager.has_unsaved_changes = false
		return char_ok
	var ok: bool = SaveManager.save_world(player.call(&"serialize_player"))
	if ok and record_meta:
		record_world_meta()
	return ok


## Persists only the active Viking's portable progression + per-world bookmark to `ProfileStore`.
static func save_character_now(player: Node) -> bool:
	var cid: String = ProfileStore.active_character_id
	if cid.is_empty() or player == null or not player.has_method(&"serialize_character_progression"):
		return false
	var prog: Dictionary = player.call(&"serialize_character_progression") as Dictionary
	var bm: Dictionary = player.call(&"serialize_world_bookmark") as Dictionary if player.has_method(&"serialize_world_bookmark") else {}
	return ProfileStore.save_character_progress(cid, prog, SaveManager.active_world_id, bm)


## Saves the active world under a new player-chosen name (Save As).
static func save_as(player: Node, save_name: String) -> bool:
	if player == null or not player.has_method(&"serialize_player"):
		return false
	save_character_now(player)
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
