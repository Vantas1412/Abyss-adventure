extends CharacterBody2D
class_name DummyEnemy

@export var max_health: int = 50
var current_health: int = 50

var _target_flip_x: float = 1.0
var _current_flip_x: float = 1.0
var _base_scale: Vector2 = Vector2.ONE

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 2
	z_as_relative = false
	current_health = max_health
	_update_label()
	if sprite:
		_base_scale = sprite.scale
	queue_redraw()

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, 0.125, 0.0, 30.0, 22.0, 9.5)

func _physics_process(delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		var dx = player.global_position.x - global_position.x
		if dx > 8.0:
			_target_flip_x = 1.0
		elif dx < -8.0:
			_target_flip_x = -1.0
	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
	if sprite:
		sprite.flip_h = false
		sprite.scale.x = _base_scale.x * _current_flip_x
		sprite.scale.y = _base_scale.y

func take_damage(amount: int) -> void:
	current_health = max(0, current_health - amount)
	_update_label()
	if SoundManager:
		SoundManager.play_enemy_hit()
	
	# Flash visual blanco al recibir golpe
	if sprite:
		sprite.modulate = Color(2.5, 2.5, 2.5, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color(0.9, 0.25, 0.25, 1.0), 0.15)
		
	if current_health <= 0:
		# Resetear salud para seguir probando
		var timer := get_tree().create_timer(0.4)
		timer.timeout.connect(func():
			current_health = max_health
			_update_label()
		)

func _update_label() -> void:
	if label:
		label.text = "HP: %d/%d" % [current_health, max_health]
