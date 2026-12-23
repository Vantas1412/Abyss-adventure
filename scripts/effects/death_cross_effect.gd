extends Node2D
class_name DeathCrossEffect

const SCENE: PackedScene = preload("res://scenes/effects/death_cross_effect.tscn")

@onready var sprite: Sprite2D = $Sprite2D

func play_death_cross(target_size_px: float = 50.0) -> void:
	if not sprite:
		sprite = get_node_or_null("Sprite2D")
		
	var final_size: float = maxf(target_size_px, 50.0)
	# La textura original es de 150x150 px
	var target_scale_val: float = final_size / 150.0
	
	scale = Vector2.ZERO
	modulate = Color(1.0, 0.12, 0.18, 0.0)
	
	var tw := create_tween()
	
	# Fase 1: Agrandándose rápidamente con impacto y apareciendo (0.0s -> 0.35s)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * (target_scale_val * 1.18), 0.35)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "modulate:a", 1.0, 0.25)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation", deg_to_rad(12.0), 0.7)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		
	# Fase 2: Pausa intermedia con leve pulsación (0.35s -> 0.70s)
	tw.chain().tween_property(self, "scale", Vector2.ONE * (target_scale_val * 0.96), 0.35)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		
	# Fase 3: Encogiéndose y desvaneciéndose hasta desaparecer (0.70s -> 1.50s, duración 0.80s)
	tw.parallel().tween_property(self, "scale", Vector2.ZERO, 0.80)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.75)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation", deg_to_rad(36.0), 0.80)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		
	tw.chain().tween_callback(queue_free)

static func create_cross(parent: Node, pos: Vector2, target_size_px: float = 50.0) -> DeathCrossEffect:
	if not parent or not is_instance_valid(parent):
		return null
	var inst: DeathCrossEffect = SCENE.instantiate()
	inst.top_level = true
	inst.global_position = pos
	parent.add_child(inst)
	inst.reset_physics_interpolation()
	inst.play_death_cross(target_size_px)
	return inst
