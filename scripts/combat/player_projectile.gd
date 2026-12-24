extends Area2D
class_name PlayerProjectile

const StarBurst = preload("res://scripts/effects/star_burst.gd")

@export var speed: float = 560.0
@export var damage: int = 1
@export var lifetime: float = 3.5
@export var pierce_count: int = 0
@export var bounce_count: int = 0

var direction: Vector2 = Vector2.UP
var _hit_enemies: Array[Node2D] = []
var _is_destroyed: bool = false
var ramps_damage: bool = false # combo Carambola

# Trail / cola aerodinámica de energía azul
const MAX_TRAIL_POINTS: int = 10
var _trail: Line2D = null
var _tail: Sprite2D = null # estela del modo rendimiento
var _trail_points: Array[Vector2] = []

const TEX_BLUE: Texture2D = preload("res://sprites/ui/proyectil azul.png")
const TEX_RED: Texture2D = preload("res://sprites/ui/proyectil rojo.png")
var projectile_variant: String = "proj_default"
@onready var sprite: Sprite2D = $Sprite2D

func set_projectile_variant(variant_id: String) -> void:
	projectile_variant = variant_id
	if not is_node_ready():
		return
	if sprite:
		if variant_id == "proj_red":
			sprite.texture = TEX_RED
		else:
			sprite.texture = TEX_BLUE
	if _trail and variant_id == "proj_red":
		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 0.35, 0.35, 0.90))
		grad.set_color(1, Color(0.95, 0.15, 0.1, 0.0))
		_trail.gradient = grad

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
		sprite.z_index = 6
		sprite.z_as_relative = false
	_setup_trail()
	set_projectile_variant(projectile_variant)
	body_entered.connect(_on_body_entered)
	var timer := get_tree().create_timer(lifetime)
	timer.timeout.connect(func(): if is_instance_valid(self) and not _is_destroyed: queue_free())

func _setup_trail() -> void:
	if GameSettings and GameSettings.is_performance_mode():
		_tail = LightTail.create(self, Color(1.0, 0.35, 0.3, 0.85) if projectile_variant == "proj_red" else Color(0.35, 0.85, 1.0, 0.85))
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
	grad.set_color(0, Color(0.35, 0.88, 1.0, 0.90)) # Cyan / celeste vibrante
	grad.set_color(1, Color(0.08, 0.45, 0.95, 0.0))  # Azul desvanecido a transparente
	_trail.gradient = grad
	
	add_child(_trail)
	move_child(_trail, 0)
	var trail_pos: Vector2 = global_position - direction * 8.0
	_trail_points = [trail_pos]
	_trail.points = PackedVector2Array(_trail_points)

func _physics_process(delta: float) -> void:
	if _is_destroyed:
		return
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

func _on_body_entered(body: Node2D) -> void:
	if _is_destroyed:
		return
		
	if body.is_in_group("enemies"):
		if _hit_enemies.has(body):
			return
		_hit_enemies.append(body)
		
		if body.has_method("take_damage_from"):
			body.take_damage_from(damage, global_position)
		elif body.has_method("take_damage"):
			body.take_damage(damage)
			
		_play_hit_sound()
		StarBurst.create_burst(get_parent(), global_position, Color(0.35, 0.85, 1.0, 0.9), 0.70, 3)
			
		if pierce_count > 0:
			pierce_count -= 1
			_ramp_damage()
			# Indicador visual: el proyectil se hace más lento y pequeño al atravesar un enemigo
			speed = maxf(speed * 0.65, 180.0)
			var target_scale: Vector2 = scale * 0.72
			
			var tw := create_tween()
			tw.tween_property(self, "scale", target_scale * Vector2(1.25, 0.75), 0.04)
			tw.tween_property(self, "scale", target_scale, 0.08)
			
			# Efecto sutil de chispas arcanas al perforar
			SmokeBurst.create_burst(get_parent(), global_position, Color(0.35, 0.85, 1.0, 0.6), 0.30, 2)
		else:
			# Se agotaron las perforaciones: desaparece de inmediato al impactar
			_destroy_projectile()
			
	elif body is StaticBody2D: # Muro / Obstáculo
		if bounce_count > 0:
			bounce_count -= 1
			_ramp_damage()
			# Intersect ray para obtener la normal de colisión en capa 1 (muros)
			var space_state = get_world_2d().direct_space_state
			var ray_from = global_position - direction * 32.0
			var ray_to = global_position + direction * 32.0
			var query = PhysicsRayQueryParameters2D.create(ray_from, ray_to, 1)
			var result = space_state.intersect_ray(query)
			var bounce_normal = Vector2.ZERO
			if result and result.has("normal"):
				bounce_normal = result["normal"]
			else:
				var test_horiz = space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position - Vector2(direction.x, 0) * 24.0, global_position + Vector2(direction.x, 0) * 24.0, 1))
				if test_horiz and test_horiz.has("normal"):
					bounce_normal = test_horiz["normal"]
				else:
					bounce_normal = -direction
					
			if bounce_normal != Vector2.ZERO:
				direction = direction.bounce(bounce_normal).normalized()
			else:
				direction = -direction
				
			set_target_direction(direction)
			global_position += direction * 12.0
			_hit_enemies.clear()
			
			_play_click_sound()
				
			var tw := create_tween()
			tw.tween_property(self, "scale", scale * Vector2(1.4, 0.6), 0.04)
			tw.tween_property(self, "scale", scale, 0.08)
		else:
			_destroy_projectile_wall()

func _ramp_damage() -> void:
	if ramps_damage:
		damage += 1
		modulate = modulate.lerp(Color(1.6, 1.3, 0.5), 0.35)

func _play_hit_sound() -> void:
	if is_inside_tree() and get_tree().root.has_node("SoundManager"):
		var sm = get_tree().root.get_node("SoundManager")
		if sm.has_method("play_projectile_hit"):
			sm.play_projectile_hit()
		else:
			sm.play_sound("projectile_hit")

func _play_click_sound() -> void:
	if is_inside_tree() and get_tree().root.has_node("SoundManager"):
		get_tree().root.get_node("SoundManager").play_sound("click", randf_range(1.6, 2.0), -6.0)

func _destroy_projectile() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true
	if _trail and is_instance_valid(_trail):
		_trail.visible = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	collision_layer = 0
	collision_mask = 0
	visible = false
	StarBurst.create_burst(get_parent(), global_position, Color(0.25, 0.78, 1.0, 0.95), 0.80, 3)
	queue_free()

func _destroy_projectile_wall() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true
	if _trail and is_instance_valid(_trail):
		_trail.visible = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	collision_layer = 0
	collision_mask = 0
	visible = false
	StarBurst.create_burst(get_parent(), global_position, Color(0.35, 0.85, 1.0, 0.85), 0.70, 3)
	queue_free()
