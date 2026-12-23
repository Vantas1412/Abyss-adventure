extends Node2D
class_name MinibossCrown

const CROWN_TEX: Texture2D = preload("res://sprites/ui/crown.svg")

@export var base_y: float = -78.0
var _anim_time: float = 0.0
var sprite: Sprite2D = null

func _ready() -> void:
	z_index = 6 # Garantiza que la corona flote por encima del sprite y barra de vida
	position.x = 0.0
	position.y = base_y
	sprite = Sprite2D.new()
	sprite.name = "CrownSprite"
	sprite.texture = CROWN_TEX
	# crown.svg mide 96.22 x 62.33; a escala 0.40 queda en ~38x25 px
	sprite.scale = Vector2(0.40, 0.40)
	add_child(sprite)

func _process(delta: float) -> void:
	_anim_time += delta * 3.5
	# Animación sutil de levitación flotante
	position.y = base_y + sin(_anim_time) * 2.5
