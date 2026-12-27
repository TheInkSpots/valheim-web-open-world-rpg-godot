class_name LootTable
extends Resource
## Deterministic weighted loot table Resource rolled once per chest/ruin.

@export var table_id: StringName = &""
@export var min_rolls: int = 2
@export var max_rolls: int = 4
@export var entries: Array[Dictionary] = [] # {"item_id": StringName, "weight": float, "min_qty": int, "max_qty": int}


func roll_loot(seed_val: int) -> Array[Dictionary]:
	if entries.is_empty():
		return []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var total_w: float = 0.0
	for e: Dictionary in entries:
		total_w += maxf(0.0, float(e.get("weight", 1.0)))
	if total_w <= 0.0:
		return []

	var rolls: int = rng.randi_range(maxi(1, min_rolls), maxi(min_rolls, max_rolls))
	var stacks: Dictionary = {} # StringName -> int
	var order: Array[StringName] = []
	var pool: Array[Dictionary] = entries.duplicate()
	for _r: int in range(rolls):
		var src_pool: Array[Dictionary] = pool if not pool.is_empty() else entries
		var pool_w: float = 0.0
		for e: Dictionary in src_pool:
			pool_w += maxf(0.0, float(e.get("weight", 1.0)))
		if pool_w <= 0.0:
			break
		var pick_v: float = rng.randf_range(0.0, pool_w)
		var acc: float = 0.0
		var chosen_idx: int = src_pool.size() - 1
		for idx: int in range(src_pool.size()):
			acc += maxf(0.0, float(src_pool[idx].get("weight", 1.0)))
			if pick_v <= acc:
				chosen_idx = idx
				break
		var chosen: Dictionary = src_pool[chosen_idx]
		if not pool.is_empty():
			pool.remove_at(chosen_idx)
		var iid: StringName = StringName(String(chosen.get("item_id", "coins")))
		var qty: int = rng.randi_range(maxi(1, int(chosen.get("min_qty", 1))), maxi(1, int(chosen.get("max_qty", 1))))
		if not stacks.has(iid):
			stacks[iid] = 0
			order.append(iid)
		stacks[iid] = int(stacks[iid]) + qty

	var out: Array[Dictionary] = []
	for iid: StringName in order:
		if out.size() >= BuildPiece.MAX_CHEST_SLOTS:
			break
		out.append({"id": iid, "amount": int(stacks[iid])})
	return out
