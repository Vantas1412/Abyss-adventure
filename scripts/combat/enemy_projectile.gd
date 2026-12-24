extends Area2D
class_name EnemyProjectile

const StarBurst = preload("res://scripts/effects/star_burst.gd")
const TEX_PROJECTILE_BLUE: Texture2D = preload("res://sprites/ui/proyectil azul.png")
const TEX_PROJECTILE_RED: Texture2D = preload("res://sprites/ui/proyectil rojo.png")

@export var speed: float = 280.0
@export var damage: int = 1
@export var lifetime: float = 5.0

var direction: Vector2 = Vector2.DOWN
var is_reflected: bool = false
var source_enemy: Node2D = null

# Trail / cola aerodinámica de energía (roja por defecto, azul al reflejarse)
const MAX_TRAIL_POINTS: int = 10
var _trail: Line2D = null
var _tail: Sprite2D = null # estela del modo rendimiento
var _trail_points: Array[Vector2] = []

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	rotation = 0.0
	add_to_group("enemy_projectiles")
	if not sprite:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if not sprite:
		sprite = Sprite2D.new()
		sprite.name = "Sprite2D"
		sprite.texture = TEX_PROJECTILE_RED
		sprite.scale = Vector2(0.45, 0.45)
		add_child(sprite)
	if sprite:
		sprite.rotation = 0.0
		sprite.z_index = 6
		sprite.z_as_relative = false
	_setup_trail()
	body_entered.connect(_on_body_entered)
	var timer := get_tree().create_timer(lifetime)
	timer.timeout.connect(func(): if is_instance_valid(self): queue_free())

func _setup_trail() -> void:
	if GameSettings and GameSettings.is_performance_mode():
		_tail = LightTail.create(self, Color(1.0, 0.3, 0.22, 0.85))
		_tail.rotation = direction.angle()
		return
	_trail = Line2D.new()
	_trail.name = "Trail"
	_trail.show_behind_parent = true
	_trail.top_level = true
	_trail.z_index = 2 # Claramente por debajo del proyectil (z=5) y sprite (z=6)
	_trail.z_as_relative = false
	_trail.width = 17.0
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	_trail.width_curve = curve
	
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.28, 0.20, 0.90)) # Rojo carmesí fuego
	grad.set_color(1, Color(0.70, 0.05, 0.05, 0.0))  # Rojo oscuro desvanecido
	_trail.gradient = grad
	
	add_child(_trail)
	move_child(_trail, 0)
	var trail_pos: Vector2 = global_position - direction * 8.0
	_trail_points = [trail_pos]
	_trail.points = PackedVector2Array(_trail_points)

func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	if GameSettings and GameSettings.is_performance_mode():
		if _trail and is_instance_valid(_trail):
			_trail.visible = false
	elif _trail and is_instance_valid(_trail):
		_trail.visible = true
		var trail_pos: Vector2 = global_position - direction * 8.0
		_trail_points.push_front(trail_pos)
		if _trail_points.size() > MAX_TRAIL_POINTS:
			_trail_points.pop_back()
		_trail.points = PackedVector2Array(_trail_points)

func set_target_direction(dir: Vector2) -> void:
	direction = dir.normalized()
	if _tail:
		_tail.rotation = direction.angle()
	rotation = 0.0
	if sprite:
		sprite.rotation = 0.0
	if _trail and is_instance_valid(_trail):
		if GameSettings and GameSettings.is_performance_mode():
			_trail.visible = false
		else:
			var trail_pos: Vector2 = global_position - direction * 8.0
			_trail_points = [trail_pos, trail_pos - direction * 6.0]
			_trail.points = PackedVector2Array(_trail_points)

func reflect(new_dir: Vector2) -> void:
	is_reflected = true
	remove_from_group("enemy_projectiles")
	add_to_group("player_projectiles")
	speed = 540.0
	damage = max(2, damage * 2) # Proyectil reflejado hace más daño
	direction = new_dir.normalized()
	rotation = 0.0
	if sprite:
		sprite.rotation = 0.0
	collision_layer = 8 # Capa del jugador
	collision_mask = 3  # Daña a enemigos y choca con entorno
	if sprite:
		sprite.texture = TEX_PROJECTILE_BLUE
	if _tail:
		_tail.rotation = direction.angle()
		_tail.modulate = Color(0.35, 0.85, 1.0, 0.85)
	if _trail and is_instance_valid(_trail):
		if GameSettings and GameSettings.is_performance_mode():
			_trail.visible = false
		else:
			var grad := Gradient.new()
			grad.set_color(0, Color(0.35, 0.88, 1.0, 0.90)) # Cola azul celeste al ser reflejado
			grad.set_color(1, Color(0.08, 0.45, 0.95, 0.0))
			_trail.gradient = grad
			var trail_pos: Vector2 = global_position - direction * 8.0
			_trail_points = [trail_pos, trail_pos - direction * 6.0]
			_trail.points = PackedVector2Array(_trail_points)

func _on_body_entered(body: Node2D) -> void:
	if _trail and is_instance_valid(_trail):
		_trail.visible = false
	if is_reflected:
		if body.is_in_group("enemies"):
			if body.has_method("take_damage"):
				body.take_damage(damage)
			StarBurst.create_burst(get_parent(), global_position, Color(0.25, 0.78, 1.0, 0.95), 0.75, 3)
			queue_free()
		elif body is StaticBody2D: # Muro / Obstáculo
			StarBurst.create_burst(get_parent(), global_position, Color(0.25, 0.78, 1.0, 0.95), 0.65, 2)
			queue_free()
	else:
		if body is Player:
			var valid_source: Node2D = source_enemy if is_instance_valid(source_enemy) else null
			body.take_damage(damage, valid_source)
			StarBurst.create_burst(get_parent(), global_position, Color(1.0, 0.20, 0.25, 0.95), 0.75, 3)
			queue_free()
		elif body is StaticBody2D: # Muro / Obstáculo
			StarBurst.create_burst(get_parent(), global_position, Color(1.0, 0.20, 0.25, 0.95), 0.65, 2)
			queue_free()
