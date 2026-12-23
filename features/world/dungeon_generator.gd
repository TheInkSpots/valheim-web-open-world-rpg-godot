class_name DungeonGenerator
extends RefCounted
## Deterministic integer socket-grid generator for sky-pocket dungeons.
## Guarantees connected layouts from Vector2i.ZERO, ROOM_TREASURE dead-end,
## optional ROOM_VEGVISIR dead-end, and wall caps on all dangling/mismatched sockets.

const CARDINALS: Array[Vector2i] = [
	Vector2i(0, -1), # North (0)
	Vector2i(1, 0),  # East (1)
	Vector2i(0, 1),  # South (2)
	Vector2i(-1, 0), # West (3)
]


static func compute_seed(world_seed: int, dungeon_type: StringName, zx: int, zz: int) -> int:
	return absi(hash("%d:%s:%d:%d" % [world_seed, String(dungeon_type), zx, zz]))


static func generate_layout(dungeon_seed: int, config: DungeonConfig) -> Dictionary:
	var min_r: int = maxi(4, config.min_rooms)
	var max_r: int = maxi(min_r, config.max_rooms)
	var veg_chance: float = config.vegvisir_chance
	var target_treasures: int = maxi(1, config.treasure_rooms)
	var loop_chance: float = clampf(config.loop_chance, 0.0, 0.85)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()

	for attempt: int in range(16):
		rng.seed = dungeon_seed + attempt * 7919
		var cells: Dictionary = {} # Vector2i -> {type: StringName, rot: int, dirs: Array[int]}
		var frontier: Array[Dictionary] = []

		cells[Vector2i.ZERO] = {"type": &"ENTRANCE", "rot": 0, "dirs": [0]}
		frontier.append({"pos": Vector2i(0, -1), "from_dir": 2})

		while not frontier.is_empty() and cells.size() < max_r:
			var idx: int = rng.randi_range(0, frontier.size() - 1)
			var slot: Dictionary = frontier.pop_at(idx)
			var pos: Vector2i = slot["pos"] as Vector2i
			if cells.has(pos):
				continue
			var from_dir: int = int(slot["from_dir"])
			var prefer_room: bool = cells.size() >= int(float(max_r) * 0.45) and rng.randf() < 0.40
			var mod: Dictionary = _pick_module(rng, from_dir, prefer_room, cells.size(), max_r)
			cells[pos] = mod
			var dirs: Array = mod["dirs"]
			for d_var: Variant in dirs:
				var d: int = int(d_var)
				if d == from_dir:
					continue
				var nb: Vector2i = pos + CARDINALS[d]
				if not cells.has(nb):
					frontier.append({"pos": nb, "from_dir": (d + 2) % 4})

		if loop_chance > 0.0:
			_carve_loops(cells, rng, loop_chance)

		var depths: Dictionary = _compute_depths(cells)
		var sorted_keys: Array[Vector2i] = _sorted_cell_keys(cells)
		for p: Vector2i in sorted_keys:
			var c_type: StringName = cells[p]["type"] as StringName
			if c_type in [&"T_JUNCTION", &"CROSS"] and int(depths.get(p, 0)) >= 2 and rng.randf() < 0.35:
				cells[p]["type"] = &"ROOM_HALL"

		var end_rooms: Array[Vector2i] = []
		for p: Vector2i in sorted_keys:
			if p != Vector2i.ZERO and (cells[p]["dirs"] as Array).size() == 1:
				end_rooms.append(p)

		end_rooms.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da: int = int(depths.get(a, 0))
			var db: int = int(depths.get(b, 0))
			if da != db:
				return da > db
			if a.y != b.y:
				return a.y < b.y
			return a.x < b.x
		)

		var req_ends: int = maxi(2, target_treasures)
		if cells.size() >= min_r and end_rooms.size() >= req_ends:
			var reserve_veg: bool = end_rooms.size() > target_treasures and rng.randf() <= veg_chance
			var t_count: int = mini(target_treasures, end_rooms.size() - (1 if reserve_veg else 0))
			for ti: int in range(t_count):
				cells[end_rooms[ti]]["type"] = &"ROOM_TREASURE"
			if reserve_veg and t_count < end_rooms.size():
				cells[end_rooms[t_count]]["type"] = &"ROOM_VEGVISIR"
			var layout: Dictionary = _finalize_layout(cells, dungeon_seed)
			if verify_connectivity(layout):
				return layout

	# Guaranteed complex looping fallback template so no entrance can ever fail to generate
	var fb_cells: Dictionary = _build_fallback_cells(dungeon_seed, veg_chance)
	return _finalize_layout(fb_cells, dungeon_seed)


static func _sorted_cell_keys(cells: Dictionary) -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	for p_var: Variant in cells.keys():
		keys.append(p_var as Vector2i)
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	return keys


static func _carve_loops(cells: Dictionary, rng: RandomNumberGenerator, loop_chance: float) -> void:
	var sorted_keys: Array[Vector2i] = _sorted_cell_keys(cells)
	for p: Vector2i in sorted_keys:
		if p == Vector2i.ZERO:
			continue
		var p_type: StringName = cells[p]["type"] as StringName
		if p_type == &"ROOM_SMALL":
			continue
		var p_dirs: Array = cells[p]["dirs"] as Array
		for d: int in [0, 1]:
			var nb: Vector2i = p + CARDINALS[d]
			if nb == Vector2i.ZERO or not cells.has(nb):
				continue
			var nb_type: StringName = cells[nb]["type"] as StringName
			if nb_type == &"ROOM_SMALL":
				continue
			var opp: int = (d + 2) % 4
			var nb_dirs: Array = cells[nb]["dirs"] as Array
			if not p_dirs.has(d) and not nb_dirs.has(opp) and rng.randf() < loop_chance:
				p_dirs.append(d)
				nb_dirs.append(opp)


static func _compute_depths(cells: Dictionary) -> Dictionary:
	var depths: Dictionary = {Vector2i.ZERO: 0}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var cur_d: int = int(depths[cur])
		for d_var: Variant in cells[cur]["dirs"]:
			var d: int = int(d_var)
			var nb: Vector2i = cur + CARDINALS[d]
			var opp: int = (d + 2) % 4
			if cells.has(nb) and (cells[nb]["dirs"] as Array).has(opp) and not depths.has(nb):
				depths[nb] = cur_d + 1
				queue.append(nb)
	return depths


static func _pick_module(rng: RandomNumberGenerator, req_dir: int, prefer_room: bool, count: int, max_rooms: int) -> Dictionary:
	if count >= max_rooms - 4:
		return {"type": &"ROOM_SMALL", "rot": req_dir, "dirs": [req_dir]}
	if prefer_room and rng.randf() < 0.65:
		return {"type": &"ROOM_SMALL", "rot": req_dir, "dirs": [req_dir]}
	var roll: float = rng.randf()
	if roll < 0.25:
		return {"type": &"CORRIDOR_STRAIGHT", "rot": req_dir % 2, "dirs": [req_dir, (req_dir + 2) % 4]}
	elif roll < 0.48:
		var side: int = (req_dir + (1 if rng.randf() < 0.5 else 3)) % 4
		return {"type": &"CORRIDOR_CORNER", "rot": req_dir, "dirs": [req_dir, side]}
	elif roll < 0.78:
		return {"type": &"T_JUNCTION", "rot": req_dir, "dirs": [req_dir, (req_dir + 1) % 4, (req_dir + 3) % 4]}
	return {"type": &"CROSS", "rot": 0, "dirs": [0, 1, 2, 3]}


static func _build_fallback_cells(dungeon_seed: int, veg_chance: float) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = dungeon_seed ^ 0xF00D
	var cells: Dictionary = {
		Vector2i(0, 0): {"type": &"ENTRANCE", "rot": 0, "dirs": [0]},
		Vector2i(0, -1): {"type": &"CROSS", "rot": 0, "dirs": [0, 1, 2, 3]},
		Vector2i(-1, -1): {"type": &"CORRIDOR_STRAIGHT", "rot": 1, "dirs": [1, 3]},
		Vector2i(-2, -1): {"type": &"T_JUNCTION", "rot": 0, "dirs": [0, 1, 3]},
		Vector2i(-3, -1): {"type": &"ROOM_TREASURE", "rot": 1, "dirs": [1]},
		Vector2i(-2, -2): {"type": &"CORRIDOR_CORNER", "rot": 1, "dirs": [1, 2]},
		Vector2i(-1, -2): {"type": &"ROOM_HALL", "rot": 1, "dirs": [1, 3]},
		Vector2i(0, -2): {"type": &"CROSS", "rot": 0, "dirs": [0, 1, 2, 3]},
		Vector2i(0, -3): {"type": &"ROOM_VEGVISIR" if rng.randf() <= veg_chance else &"ROOM_SMALL", "rot": 2, "dirs": [2]},
		Vector2i(1, -1): {"type": &"CORRIDOR_STRAIGHT", "rot": 1, "dirs": [1, 3]},
		Vector2i(2, -1): {"type": &"T_JUNCTION", "rot": 0, "dirs": [0, 1, 3]},
		Vector2i(3, -1): {"type": &"ROOM_TREASURE", "rot": 3, "dirs": [3]},
		Vector2i(2, -2): {"type": &"CORRIDOR_CORNER", "rot": 2, "dirs": [2, 3]},
		Vector2i(1, -2): {"type": &"ROOM_HALL", "rot": 1, "dirs": [1, 3]},
	}
	return cells


static func _finalize_layout(cells: Dictionary, dungeon_seed: int) -> Dictionary:
	var caps: Array[Dictionary] = []
	for p_var: Variant in cells.keys():
		var p: Vector2i = p_var as Vector2i
		for d_var: Variant in cells[p]["dirs"]:
			var d: int = int(d_var)
			var nb: Vector2i = p + CARDINALS[d]
			var opp: int = (d + 2) % 4
			if not cells.has(nb) or not (cells[nb]["dirs"] as Array).has(opp):
				caps.append({"pos": p, "dir": d})
	return {"ok": true, "cells": cells, "caps": caps, "seed": dungeon_seed}


static func verify_connectivity(layout: Dictionary) -> bool:
	if not bool(layout.get("ok", false)):
		return false
	var cells: Dictionary = layout.get("cells", {})
	if not cells.has(Vector2i.ZERO):
		return false
	var caps_map: Dictionary = {}
	for c_var: Variant in layout.get("caps", []):
		var c: Dictionary = c_var as Dictionary
		caps_map["%s_%d" % [str(c["pos"]), int(c["dir"])]] = true

	var visited: Dictionary = {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d_var: Variant in cells[cur]["dirs"]:
			var d: int = int(d_var)
			var nb: Vector2i = cur + CARDINALS[d]
			var opp: int = (d + 2) % 4
			var mutual: bool = cells.has(nb) and (cells[nb]["dirs"] as Array).has(opp)
			if mutual:
				if not visited.has(nb):
					visited[nb] = true
					queue.append(nb)
			else:
				if not caps_map.has("%s_%d" % [str(cur), d]):
					return false
	return visited.size() == cells.size()
