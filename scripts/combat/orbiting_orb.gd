extends Area2D
class_name OrbitingOrb

signal orb_destroyed(orb: OrbitingOrb)

const TEX_BLUE: Texture2D = preload("res://sprites/ui/proyectil azul.png")

@export var damage: int = 1
@export var orbit_radius: float = 115.0

var angle: float = 0.0
var orbit_speed: float = 2.8
var _is_popping: bool = false

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	rotation = 0.0
	if not sprite:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if not sprite:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		sprite.texture = TEX_BLUE
		sprite.scale = Vector2(0.45, 0.45)
		add_child(sprite)
	if sprite:
		sprite.rotation = 0.0
	body_entered.connect(_on_body_entered)

func update_orbit(center: Vector2, delta: float) -> void:
	if _is_popping:
		return
	angle += orbit_speed * delta
	global_position = center + Vector2(cos(angle), sin(angle)) * orbit_radius
	rotation = 0.0
	if sprite:
		sprite.rotation = 0.0

func _on_body_entered(body: Node2D) -> void:
	if _is_popping or not body.is_in_group("enemies"):
		return
		
	_is_popping = true
	set_deferred("monitoring", false)
	
	if body.has_method("take_damage"):
		body.take_damage(damage)
		
	orb_destroyed.emit(self)
	
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.6, 1.6), 0.1)
	tween.tween_property(self, "scale", Vector2.ZERO, 0.1)
	tween.tween_callback(queue_free)
