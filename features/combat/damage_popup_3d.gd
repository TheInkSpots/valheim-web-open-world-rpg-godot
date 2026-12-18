class_name DamagePopup3D
extends Label3D
## Floating 3D combat number colored by Valheim damage feedback:
## Yellow = Weak/Crit, Grey = Resistant, White = Normal, Cyan = Shield/Parry!

var _velocity: Vector3 = Vector3(0.0, 1.8, 0.0)
var _life: float = 0.95


static func spawn(parent_node: Node, world_pos: Vector3, text_val: String, tag: StringName) -> void:
	if parent_node == null or DisplayServer.get_name() == "headless":
		return
	var pop: DamagePopup3D = DamagePopup3D.new()
	pop.text = text_val
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.no_depth_test = true
	pop.font_size = 42 if tag == &"crit" else 32
	match tag:
		&"crit":
			pop.modulate = Color(1.0, 0.78, 0.15)
		&"weak":
			pop.modulate = Color(1.0, 0.95, 0.28)
		&"resist":
			pop.modulate = Color(0.65, 0.68, 0.72)
		&"parry":
			pop.modulate = Color(0.42, 0.92, 1.0)
		&"shield":
			pop.modulate = Color(0.92, 0.28, 0.52)
		_:
			pop.modulate = Color.WHITE
	parent_node.add_child(pop)
	pop.global_position = world_pos + Vector3(randf_range(-0.35, 0.35), 1.6, randf_range(-0.35, 0.35))


func _process(delta: float) -> void:
	global_position += _velocity * delta
	_velocity.y = maxf(0.2, _velocity.y - 2.2 * delta)
	_life -= delta
	modulate.a = clampf(_life / 0.45, 0.0, 1.0)
	if _life <= 0.0:
		queue_free()
