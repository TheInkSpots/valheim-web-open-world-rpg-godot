class_name ProgressionTasks
extends RefCounted
## Hugin-inspired guided progression task chain (Phase 0 First Steps -> Phase 5 Mistlands+).

static func get_all_tasks() -> Array[Dictionary]:
	return [
		{
			"id": "t_gather_basics", "phase": 0, "priority": "primary",
			"title": "Gather Wood & Stone",
			"hint": "Chop trees or pick up branches & stones ([E]).",
			"condition": "own_items", "target": "wood:6,stone:4", "required_count": 1, "prereqs": [],
		},
		{
			"id": "t_craft_tools", "phase": 0, "priority": "primary",
			"title": "Craft Hammer & Stone Axe",
			"hint": "Press [Tab] -> Craft tab to make starter tools.",
			"condition": "own_items", "target": "hammer:1,stone_axe:1", "required_count": 1, "prereqs": ["t_gather_basics"],
		},
		{
			"id": "t_build_shelter", "phase": 0, "priority": "hint",
			"title": "Build a Sheltered Camp",
			"hint": "Equip Hammer (1-8), press [B] to place Campfire & Bed.",
			"condition": "piece_placed", "target": "campfire", "required_count": 1, "prereqs": ["t_craft_tools"],
		},
		{
			"id": "t_use_workbench", "phase": 1, "priority": "primary",
			"title": "Open a Roofed Workbench",
			"hint": "Place walls + roof over Workbench, then press [E].",
			"condition": "station_opened", "target": "workbench", "required_count": 1, "prereqs": ["t_craft_tools"],
		},
		{
			"id": "t_eat_three", "phase": 1, "priority": "hint",
			"title": "Fill All 3 Food Slots",
			"hint": "RMB/click 3 different foods in [Tab] Bag.",
			"condition": "food_slots_full", "target": "3", "required_count": 3, "prereqs": [],
		},
		{
			"id": "t_prep_eikthyr", "phase": 1, "priority": "hint",
			"title": "Hunt Deer & Gear Up",
			"hint": "Sneak (Ctrl) near deer for 2x Deer Trophy + craft bow/shield.",
			"condition": "own_items", "target": "deer_trophy:2", "required_count": 1, "prereqs": ["t_use_workbench"],
		},
		{
			"id": "t_kill_eikthyr", "phase": 1, "priority": "primary",
			"title": "Defeat Eikthyr",
			"hint": "Offer 2x Deer Trophy at the glowing deer altar.",
			"condition": "boss_defeated", "target": "eikthyr", "required_count": 1, "prereqs": ["t_use_workbench"],
		},
		{
			"id": "t_antler_pick", "phase": 2, "priority": "primary",
			"title": "Craft Antler Pickaxe",
			"hint": "Use Hard Antler at Workbench to mine Copper & Tin.",
			"condition": "item_crafted", "target": "antler_pickaxe", "required_count": 1, "prereqs": ["t_kill_eikthyr"],
		},
		{
			"id": "t_build_smelters", "phase": 2, "priority": "hint",
			"title": "Build Kiln & Smelter",
			"hint": "Loot Surtling Cores from Skeletons/Blobs; place via [B].",
			"condition": "piece_placed", "target": "smelter", "required_count": 1, "prereqs": ["t_antler_pick"],
		},
		{
			"id": "t_smelt_bronze", "phase": 2, "priority": "primary",
			"title": "Smelt & Alloy Bronze",
			"hint": "Smelt Copper+Tin in Smelter, alloy Bronze at Forge.",
			"condition": "own_items", "target": "bronze:1", "required_count": 1, "prereqs": ["t_antler_pick"],
		},
		{
			"id": "t_kill_elder", "phase": 2, "priority": "primary",
			"title": "Defeat The Elder",
			"hint": "Offer 3x Ancient Seed at The Elder's altar.",
			"condition": "boss_defeated", "target": "the_elder", "required_count": 1, "prereqs": ["t_smelt_bronze"],
		},
		{
			"id": "t_swamp_iron", "phase": 3, "priority": "primary",
			"title": "Mine & Smelt Iron",
			"hint": "Smelt Scrap Iron from Swamps inside a Smelter.",
			"condition": "own_items", "target": "iron:5", "required_count": 1, "prereqs": ["t_kill_elder"],
		},
		{
			"id": "t_cauldron_mead", "phase": 3, "priority": "hint",
			"title": "Brew Poison Resist Mead",
			"hint": "Hang Cauldron over a lit Campfire, then craft Mead.",
			"condition": "item_crafted", "target": "poison_resist_mead", "required_count": 1, "prereqs": ["t_kill_elder"],
		},
		{
			"id": "t_kill_bonemass", "phase": 3, "priority": "primary",
			"title": "Defeat Bonemass",
			"hint": "Bring Blunt weapon + Poison Resist; offer 10x Withered Bone.",
			"condition": "boss_defeated", "target": "bonemass", "required_count": 1, "prereqs": ["t_swamp_iron"],
		},
		{
			"id": "t_stonecutter", "phase": 4, "priority": "primary",
			"title": "Build Stonecutter & Find Silver",
			"hint": "Equip Wishbone in Mountains to ping Silver veins.",
			"condition": "own_items", "target": "silver:1", "required_count": 1, "prereqs": ["t_kill_bonemass"],
		},
		{
			"id": "t_artisan_queues", "phase": 4, "priority": "primary",
			"title": "Unlock Late-Game Processors",
			"hint": "Build Artisan Table (Dragon Tears), Windmill & Blast Furnace.",
			"condition": "piece_placed", "target": "artisan_table", "required_count": 1, "prereqs": ["t_stonecutter"],
		},
		{
			"id": "t_mistlands", "phase": 5, "priority": "primary",
			"title": "Enter Mistlands & Black Forge",
			"hint": "Craft Wisplight (Torn Spirit) & place Black Forge.",
			"condition": "own_items", "target": "wisplight:1", "required_count": 1, "prereqs": ["t_artisan_queues"],
		},
	]


static func validate_tasks() -> Array[String]:
	var errors: Array[String] = []
	var tasks: Array[Dictionary] = get_all_tasks()
	var by_id: Dictionary = {}
	for t: Dictionary in tasks:
		var tid: String = String(t.get("id", ""))
		if tid.is_empty():
			errors.append("Task missing id")
			continue
		if by_id.has(tid):
			errors.append("Duplicate task id: %s" % tid)
		by_id[tid] = t
	for tid_var: Variant in by_id.keys():
		var tid: String = String(tid_var)
		var prereqs: Array = by_id[tid].get("prereqs", [])
		for pr_var: Variant in prereqs:
			var pr: String = String(pr_var)
			if not by_id.has(pr):
				errors.append("Task '%s' references missing prereq '%s'" % [tid, pr])
	# DFS cycle detection
	var state: Dictionary = {} # 0=unvisited, 1=visiting, 2=done
	for tid_var: Variant in by_id.keys():
		var tid: String = String(tid_var)
		if int(state.get(tid, 0)) == 0:
			if _has_cycle(tid, by_id, state):
				errors.append("Circular task prerequisite detected at '%s'" % tid)
	return errors


static func _has_cycle(tid: String, by_id: Dictionary, state: Dictionary) -> bool:
	state[tid] = 1
	var prereqs: Array = by_id[tid].get("prereqs", [])
	for pr_var: Variant in prereqs:
		var pr: String = String(pr_var)
		if not by_id.has(pr):
			continue
		var st: int = int(state.get(pr, 0))
		if st == 1:
			return true
		if st == 0 and _has_cycle(pr, by_id, state):
			return true
	state[tid] = 2
	return false
