class_name FoodSlotState
extends RefCounted
## Active food slot entry in Valheim's 3-Slot Food System.
## As remaining time drops below 50%, stat bonuses smoothly diminish.

var item_id: StringName = &""
var display_name: String = ""
var max_health_bonus: float = 0.0
var max_stamina_bonus: float = 0.0
var max_eitr_bonus: float = 0.0
var regen_per_sec: float = 0.0
var total_duration: float = 600.0
var remaining_time: float = 600.0
var icon_color: Color = Color.WHITE


static func from_item(item: ItemData) -> FoodSlotState:
	var slot: FoodSlotState = FoodSlotState.new()
	slot.item_id = item.id
	slot.display_name = item.display_name
	slot.max_health_bonus = item.food_health
	slot.max_stamina_bonus = item.food_stamina
	slot.max_eitr_bonus = item.food_eitr
	slot.regen_per_sec = item.food_regen
	slot.total_duration = maxf(60.0, item.food_duration)
	slot.remaining_time = slot.total_duration
	slot.icon_color = item.icon_color
	return slot


func get_efficiency() -> float:
	if total_duration <= 0.0:
		return 0.0
	var ratio: float = clampf(remaining_time / total_duration, 0.0, 1.0)
	if ratio >= 0.5:
		return 1.0
	return lerpf(0.25, 1.0, ratio / 0.5)


func get_effective_health() -> float:
	return max_health_bonus * get_efficiency()


func get_effective_stamina() -> float:
	return max_stamina_bonus * get_efficiency()


func get_effective_eitr() -> float:
	return max_eitr_bonus * get_efficiency()


func can_refresh() -> bool:
	return (remaining_time / maxf(1.0, total_duration)) <= 0.5


func serialize() -> Dictionary:
	return {
		"item_id": String(item_id),
		"remaining_time": remaining_time,
	}
