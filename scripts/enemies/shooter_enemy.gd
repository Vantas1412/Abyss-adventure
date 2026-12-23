extends CharacterBody2D
class_name ShooterEnemy

signal died(enemy: Node2D)

@export var max_health: int = 2
var current_health: int = 2

@export var move_speed: float = 95.0
@export var shoot_interval_min: float = 1.6
@export var shoot_interval_max: float = 2.6

var projectile_scene = preload("res://scenes/combat/enemy_projectile.tscn")

var _shoot_timer: float = 1.5
var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HPBar
var _hp_bar_tween: Tween = null

var is_miniboss: bool = false
var is_normal_mode: bool = false
var _base_scale: Vector2 = Vector2(0.375, 0.375)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0
var _shot_pulse: float = 1.0
var _is_aiming: bool = false
var _aim_timer: float = 0.0

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 2
	z_as_relative = false
	add_to_group("enemies")
	current_health = max_health
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		VFXGlow.setup_enemy_hp_bar(hp_bar)
	if sprite and not is_miniboss: # el minijefe ya trae su tamaño de set_miniboss()
		_base_scale = Vector2(abs(sprite.scale.x), abs(sprite.scale.y))
	_reset_shoot_timer()
	if is_miniboss:
		_apply_miniboss_visuals()
	queue_redraw()

func set_evolution(extra_hp: int, p_is_normal_mode: bool = false) -> void:
	is_normal_mode = p_is_normal_mode
	var base_hp = 1 if is_normal_mode else 2
	max_health = max(1, base_hp + extra_hp)
	current_health = max_health
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		
	# En modo normal atacan más lento y hacen pausas más largas entre disparos
	if is_normal_mode:
		shoot_interval_min = 2.4
		shoot_interval_max = 3.6
	else:
		shoot_interval_min = 1.6
		shoot_interval_max = 2.6
	_reset_shoot_timer()
		
	if extra_hp > 0 and sprite and not is_miniboss:
		_base_scale = Vector2(0.42, 0.42)
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)

func set_miniboss(p_is_miniboss: bool = true) -> void:
	is_miniboss = p_is_miniboss
	if not is_miniboss:
		return
	max_health = int(max_health * 2.1) + 2
	current_health = max_health
	if not is_normal_mode:
		shoot_interval_min *= 0.72
		shoot_interval_max *= 0.72
		move_speed *= 1.15
	else:
		shoot_interval_min *= 0.88
		shoot_interval_max *= 0.88
		move_speed *= 1.05
	_base_scale = Vector2(0.60, 0.60)
	_apply_miniboss_visuals()

func _apply_miniboss_visuals() -> void:
	if sprite:
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
	var col = get_node_or_null("CollisionShape2D")
	if col and col.shape:
		col.shape = col.shape.duplicate()
		if col.shape is CircleShape2D:
			col.shape.radius = 38.0
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		hp_bar.offset_left = -44.0
		hp_bar.offset_right = 44.0
		hp_bar.offset_top = -70.0
		hp_bar.offset_bottom = -62.0
	VFXGlow.apply_miniboss_crown(self, -82.0)
	VFXGlow.apply_miniboss_aura(self, Color(1.0, 0.22, 0.35, 0.95))
	queue_redraw()

var _room_polygon: PackedVector2Array = []
var _strafe_sign: float = 1.0
var _strafe_change_timer: float = 2.0
var _cached_player: Node2D = null

func _get_player() -> Node2D:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	return _cached_player

func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly
	_strafe_sign = 1.0 if randf() > 0.5 else -1.0

func _physics_process(delta: float) -> void:
	var player := _get_player()
	
	if player and is_instance_valid(player):
		var to_player = player.global_position - global_position
		var dist = to_player.length()
		var dir_to_player = to_player.normalized()
		
		# Alternar sentido de strafe periódicamente o si choca con muro
		_strafe_change_timer -= delta
		if _strafe_change_timer <= 0.0 or is_on_wall():
			_strafe_change_timer = randf_range(1.8, 3.2)
			_strafe_sign *= -1.0
			
		var lateral_dir = Vector2(-dir_to_player.y, dir_to_player.x) * _strafe_sign
		var desired_move_dir := Vector2.ZERO
		
		# Kiting táctico según distancia al jugador
		if dist < 240.0:
			# Muy cerca: retroceder con componente lateral para no quedar arrinconado
			desired_move_dir = (-dir_to_player * 0.75 + lateral_dir * 0.55).normalized()
		elif dist > 440.0:
			# Lejos: acercarse con leve desvío angular para esquivar proyectiles frontales
			desired_move_dir = (dir_to_player * 0.7 + lateral_dir * 0.5).normalized()
		else:
			# Distancia ideal de combate (240 - 440 px): rodear y flanquear
			desired_move_dir = lateral_dir
			
		# Añadir repulsión de paredes (evita quedar atrapado en esquinas o chocar con muros)
		var wall_avoid = _get_wall_avoidance_vector()
		if wall_avoid != Vector2.ZERO:
			desired_move_dir = (desired_move_dir * 0.5 + wall_avoid * 1.2).normalized()
			
		# Separación con otros enemigos
		var sep = _get_separation_vector()
		desired_move_dir = (desired_move_dir + sep * 0.45).normalized()
		
		velocity = velocity.move_toward(desired_move_dir * move_speed, 750.0 * delta)
		move_and_slide()
		
		if dir_to_player.x > 0.05:
			_target_flip_x = -1.0
		elif dir_to_player.x < -0.05:
			_target_flip_x = 1.0
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		move_and_slide()
		
	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
		
	if _shot_pulse > 1.0:
		_shot_pulse = move_toward(_shot_pulse, 1.0, delta * 3.2)
		
	if sprite:
		sprite.flip_h = false
		sprite.scale.x = _base_scale.x * _current_flip_x * _shot_pulse
		sprite.scale.y = _base_scale.y * _shot_pulse
		
	# Estado de apuntado / anticipación antes de disparar
	if _is_aiming:
		_aim_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 650.0 * delta)
		move_and_slide()
		if _aim_timer <= 0.0:
			_is_aiming = false
			_fire_projectiles()
			_reset_shoot_timer()
		return
		
	# Lógica de disparo hacia el jugador
	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_start_aim()

func _get_separation_vector() -> Vector2:
	var sep = Vector2.ZERO
	var parent_node = get_parent()
	if not parent_node:
		return sep
	var child_cnt = parent_node.get_child_count()
	for i in range(child_cnt):
		var e = parent_node.get_child(i)
		if is_instance_valid(e) and e != self and e is Node2D:
			var d_sq: float = global_position.distance_squared_to(e.global_position)
			if d_sq < 3600.0 and d_sq > 0.001:
				var d: float = sqrt(d_sq)
				sep += (global_position - e.global_position) / (d * (d / 60.0))
	return sep.normalized() if sep.length_squared() > 0.01 else Vector2.ZERO

func _get_wall_avoidance_vector() -> Vector2:
	if _room_polygon.is_empty():
		return Vector2.ZERO
	if _room_bounds.size.x > 0.0 and _room_bounds.grow(-75.0).has_point(global_position):
		return Vector2.ZERO
	var is_inside: bool = Geometry2D.is_point_in_polygon(global_position, _room_polygon)
	var avoid := Vector2.ZERO
	var count = _room_polygon.size()
	for i in range(count):
		var p1 = _room_polygon[i]
		var p2 = _room_polygon[(i + 1) % count]
		var closest = Geometry2D.get_closest_point_to_segment(global_position, p1, p2)
		var dist = global_position.distance_to(closest)
		if dist < 70.0 and dist > 0.1:
			var push = (global_position - closest).normalized()
			if not is_inside:
				push = -push
			avoid += push * ((70.0 - dist) / 70.0)
	if not is_inside and avoid == Vector2.ZERO:
		avoid = (_room_bounds.get_center() - global_position).normalized()
	return avoid.normalized() if avoid.length() > 0.05 else Vector2.ZERO

func _reset_shoot_timer() -> void:
	_shoot_timer = randf_range(shoot_interval_min, shoot_interval_max)

func _start_aim() -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_shoot_timer = 0.4
		return
		
	# Comprobar línea de visión física (evita disparar directamente contra una pared sólida)
	var space = get_world_2d().direct_space_state
	if space:
		var query = PhysicsRayQueryParameters2D.create(global_position, player.global_position, 1, [self])
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit = space.intersect_ray(query)
		if hit and hit.collider is StaticBody2D:
			_shoot_timer = 0.35
			return
			
	var shoot_dir: Vector2 = (player.global_position - global_position).normalized()
	if shoot_dir.x > 0.05:
		_target_flip_x = -1.0
	elif shoot_dir.x < -0.05:
		_target_flip_x = 1.0

	_is_aiming = true
	_aim_timer = 0.22 # Breve anticipación al activar el ataque
	
	if SoundManager:
		SoundManager.play_robot_reload(true)
		
	if sprite:
		var orig_mod = sprite.modulate
		var flash_tw := create_tween()
		flash_tw.tween_property(sprite, "modulate", orig_mod.lightened(0.55), 0.07)
		flash_tw.tween_property(sprite, "modulate", orig_mod, 0.14)

func _fire_projectiles() -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		return
			
	var shoot_dir: Vector2 = (player.global_position - global_position).normalized()
	
	if is_miniboss and not is_normal_mode:
		# Disparo doble en arco para el minijefe en modo difícil (un sonido por proyectil)
		var spread_ang = deg_to_rad(12.0)
		for off in [-spread_ang, spread_ang]:
			var dir_rot = shoot_dir.rotated(off)
			var proj: EnemyProjectile = projectile_scene.instantiate()
			proj.source_enemy = self
			proj.global_position = global_position + (dir_rot * 32.0)
			proj.scale = Vector2(1.25, 1.25)
			proj.set_target_direction(dir_rot)
			get_parent().add_child(proj)
			if SoundManager:
				SoundManager.play_enemy_attack()
	else:
		# 1 proyectil para enemigos estándar (y minijefe en modo normal, menos proyectiles)
		var proj: EnemyProjectile = projectile_scene.instantiate()
		proj.source_enemy = self
		proj.global_position = global_position + (shoot_dir * (30.0 if is_miniboss else 25.0))
		if is_miniboss:
			proj.scale = Vector2(1.25, 1.25)
		if is_normal_mode:
			proj.speed = 220.0 # Velocidad de proyectil más suave en normal
		proj.set_target_direction(shoot_dir)
		get_parent().add_child(proj)
		if SoundManager:
			SoundManager.play_enemy_attack()
	
	# Leve expansión / pulsación al disparar (solo afecta apariencia visual, hitbox intacta)
	_shot_pulse = 1.28 if not is_miniboss else 1.34
	if sprite:
		var orig_mod = sprite.modulate
		var flash_tw := create_tween()
		flash_tw.tween_property(sprite, "modulate", orig_mod.lightened(0.45), 0.05)
		flash_tw.tween_property(sprite, "modulate", orig_mod, 0.12)

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)

func take_damage(amount: int) -> void:
	current_health -= amount
	if SoundManager:
		SoundManager.play_enemy_hit()
	if hp_bar:
		hp_bar.value = max(0, current_health)
		_hp_bar_tween = VFXGlow.flash_enemy_hp_bar(self, hp_bar, _hp_bar_tween)
		
	# Flash blanco de impacto
	if sprite:
		sprite.modulate = Color(3.0, 3.0, 3.0, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)
		
	if current_health <= 0:
		_die()

func _die() -> void:
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemies")
	died.emit(self)
	
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("on_enemy_killed"):
		player.on_enemy_killed()
	
	# Efecto de desvanecimiento al morir
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
