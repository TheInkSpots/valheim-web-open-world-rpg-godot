extends Node
## Global typed Signal Bus (Autoload) strictly limited to cross-system lifecycle & HUD events.
## Follows "Signal Up, Call Down" — never passes freed Node references across boundaries.

signal game_started(world_seed: int, world_name: String)
signal player_vitals_changed(hp: float, max_hp: float, stamina: float, max_stamina: float, eitr: float, max_eitr: float)
signal player_foods_changed(food_slots: Array)
signal player_status_effects_changed(effects: Dictionary)
signal player_died(death_position: Vector3)
signal player_respawned(spawn_position: Vector3)
signal interaction_prompt_changed(prompt_text: String)
signal notification_posted(message: String, color: Color)
signal biome_changed(biome_id: int, biome_name: String)
signal boss_encounter_updated(boss_name: String, hp: float, max_hp: float, active: bool)
signal build_mode_changed(active: bool, piece_id: StringName, support_ratio: float, can_place: bool)
signal sailing_state_changed(active: bool, ship_name: String, throttle: int, wind_angle_deg: float, speed_knots: float)
signal forsaken_power_updated(power_id: StringName, active_remaining: float, cooldown_remaining: float)
signal pvp_toggled(enabled: bool)
signal crafting_station_interacted(station_id: StringName, station_name: String, station_node: Node, station_level: int)
signal chest_interacted(chest_piece: Node)
signal task_event_triggered(event_kind: StringName, target_id: StringName, amount: int)
signal gm_teleport_requested(target_pos: Vector3)
signal mount_state_changed(active: bool, mount_name: String, stamina: float, max_stamina: float)
signal blood_magic_xp_earned(owner_peer_id: int, xp_amount: float)
signal player_chill_changed(chill_value: float, stage: int)
# V8 architecture events (Observer pattern) — UI/HUD subscribe, emitters never hold UI refs.
signal world_saved(world_name: String, location: String, success: bool)
signal language_changed(locale: String)
signal browser_shortcut_blocked(combo_text: String)
