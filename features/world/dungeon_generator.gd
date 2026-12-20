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

		var end_rooms: Array[Vector2i] = []
		for p_var: Variant in cells.keys():
			var p: Vector2i = p_var as Vector2i
			if p != Vector2i.ZERO and (cells[p]["dirs"] as Array).size() == 1:
				end_rooms.append(p)

		if cells.size() >= min_r and end_rooms.size() >= 2:
			cells[end_rooms[0]]["type"] = &"ROOM_TREASURE"
			if rng.randf() <= veg_chance:
				cells[end_rooms[1]]["type"] = &"ROOM_VEGVISIR"
			var layout: Dictionary = _finalize_layout(cells, dungeon_seed)
			if verify_connectivity(layout):
				return layout

	# Guaranteed compact fallback template so no entrance can ever fail to generate
	var fb_cells: Dictionary = _build_fallback_cells(dungeon_seed, veg_chance)
	return _finalize_layout(fb_cells, dungeon_seed)


static func _pick_module(rng: RandomNumberGenerator, req_dir: int, prefer_room: bool, count: int, max_rooms: int) -> Dictionary:
	if count >= max_rooms - 3:
		return {"type": &"ROOM_SMALL", "rot": req_dir, "dirs": [req_dir]}
	if prefer_room and rng.randf() < 0.65:
		return {"type": &"ROOM_SMALL", "rot": req_dir, "dirs": [req_dir]}
	var roll: float = rng.randf()
	if roll < 0.30:
		return {"type": &"CORRIDOR_STRAIGHT", "rot": req_dir % 2, "dirs": [req_dir, (req_dir + 2) % 4]}
	elif roll < 0.55:
		var side: int = (req_dir + (1 if rng.randf() < 0.5 else 3)) % 4
		return {"type": &"CORRIDOR_CORNER", "rot": req_dir, "dirs": [req_dir, side]}
	elif roll < 0.80:
		return {"type": &"T_JUNCTION", "rot": req_dir, "dirs": [req_dir, (req_dir + 1) % 4, (req_dir + 3) % 4]}
	return {"type": &"CROSS", "rot": 0, "dirs": [0, 1, 2, 3]}


static func _build_fallback_cells(dungeon_seed: int, veg_chance: float) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = dungeon_seed ^ 0xF00D
	var cells: Dictionary = {
		Vector2i(0, 0): {"type": &"ENTRANCE", "rot": 0, "dirs": [0]},
		Vector2i(0, -1): {"type": &"CROSS", "rot": 0, "dirs": [0, 1, 2, 3]},
		Vector2i(-1, -1): {"type": &"CORRIDOR_STRAIGHT", "rot": 1, "dirs": [1, 3]},
		Vector2i(-2, -1): {"type": &"ROOM_TREASURE", "rot": 1, "dirs": [1]},
		Vector2i(1, -1): {"type": &"CORRIDOR_STRAIGHT", "rot": 1, "dirs": [1, 3]},
		Vector2i(2, -1): {"type": &"ROOM_VEGVISIR" if rng.randf() <= veg_chance else &"ROOM_SMALL", "rot": 3, "dirs": [3]},
		Vector2i(0, -2): {"type": &"T_JUNCTION", "rot": 2, "dirs": [1, 2, 3]},
		Vector2i(-1, -2): {"type": &"ROOM_SMALL", "rot": 1, "dirs": [1]},
		Vector2i(1, -2): {"type": &"ROOM_SMALL", "rot": 3, "dirs": [3]},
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
