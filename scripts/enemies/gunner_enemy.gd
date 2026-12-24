extends CharacterBody2D
class_name GunnerEnemy

const PUSH_BRAKE: float = 420.0 # frenado cuando algo lo empuja (px/s²)

signal died(enemy: Node2D)

@export var max_health: int = 2
var current_health: int = 2

var projectile_scene = preload("res://scenes/combat/enemy_projectile.tscn")

var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)
var _room_polygon: PackedVector2Array = []

var _action_timer: float = 2.2
var _burst_shots_left: int = 0
var _burst_interval_timer: float = 0.0
var _is_teleporting: bool = false

var _base_scale: Vector2 = Vector2(0.4251, 0.4251)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0
var _shot_pulse: float = 1.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HPBar
var _hp_bar_tween: Tween = null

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
	if is_miniboss:
		_apply_miniboss_visuals()
	queue_redraw()

var is_miniboss: bool = false
var is_normal_mode: bool = false

func set_evolution(extra_hp: int, p_is_normal_mode: bool = false) -> void:
	is_normal_mode = p_is_normal_mode
	var base_hp = 1 if is_normal_mode else 2
	max_health = max(1, base_hp + extra_hp)
	current_health = max_health
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
	if is_normal_mode:
		_action_timer = randf_range(2.8, 3.5)
	if extra_hp > 0 and sprite and not is_miniboss:
		_base_scale = Vector2(0.4761, 0.4761)
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)

func set_miniboss(p_is_miniboss: bool = true) -> void:
	is_miniboss = p_is_miniboss
	if not is_miniboss:
		return
	max_health = int(max_health * 2.1) + 2
	current_health = max_health
	_action_timer *= (0.85 if is_normal_mode else 0.72) # En difícil teletransporte y disparo mucho más rápidos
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
	VFXGlow.apply_miniboss_aura(self, Color(0.12, 0.50, 1.0, 0.95))
	queue_redraw()

func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly

var _aiming_timer: float = 0.0
var _aiming_target_pos: Vector2 = Vector2.ZERO
var _is_aiming: bool = false
var _cached_player: Node2D = null

func _get_player() -> Node2D:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	return _cached_player

func _physics_process(delta: float) -> void:
	# El artillero es estático mientras apunta y dispara (hitbox fija)
	# Si algo lo empuja (turbo pad, revivir del jugador), frena en vez de deslizarse para siempre
	if velocity != Vector2.ZERO:
		move_and_slide()
		velocity = velocity.move_toward(Vector2.ZERO, PUSH_BRAKE * delta)
	
	if _is_teleporting:
		return
		
	var player = _get_player()
	
	# Orientar horizontalmente como una lámina/papel girando según la posición del jugador
	if player and is_instance_valid(player):
		var dir_to_p = (player.global_position.x - global_position.x)
		if dir_to_p > 8.0:
			_target_flip_x = -1.0
		elif dir_to_p < -8.0:
			_target_flip_x = 1.0
			
	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
		
	# Recuperar elasticidad de la pulsación tras cada disparo
	if _shot_pulse > 1.0:
		_shot_pulse = move_toward(_shot_pulse, 1.0, delta * 3.6)
	
	if sprite:
		sprite.flip_h = false
		sprite.scale.x = _base_scale.x * _current_flip_x * _shot_pulse
		sprite.scale.y = _base_scale.y * _shot_pulse
		
	# 1. Fase de ráfaga activa
	if _burst_shots_left > 0:
		_burst_interval_timer -= delta
		if _burst_interval_timer <= 0.0:
			_burst_interval_timer = 0.16 if is_normal_mode else 0.12
			_burst_shots_left -= 1
			_fire_single_shot()
			if _burst_shots_left <= 0:
				_teleport()
		return
		
	# 2. Fase de apuntado y telegrafiado (línea láser táctica)
	if _is_aiming:
		_aiming_timer -= delta
		if player and is_instance_valid(player):
			_aiming_target_pos = player.global_position
		queue_redraw()
		
		if _aiming_timer <= 0.0:
			_is_aiming = false
			queue_redraw()
			_start_burst()
		return
		
	# 3. Temporizador de espera entre acciones
	_action_timer -= delta
	if _action_timer <= 0.0:
		_start_aiming()

func _start_aiming() -> void:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if not player or not is_instance_valid(player):
		_action_timer = 2.0 if is_normal_mode else 1.5
		return
		
	_is_aiming = true
	_aiming_timer = 0.65 if is_normal_mode else 0.45
	_aiming_target_pos = player.global_position
	
	if SoundManager:
		SoundManager.play_robot_reload(true)
	
	if sprite:
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color(2.0, 2.3, 3.0, 1.0), 0.12)
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func _start_burst() -> void:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if not player or not is_instance_valid(player):
		_action_timer = 2.0 if is_normal_mode else 1.5
		return
		
	# En modo normal dispara levemente menos proyectiles (3 normal, 4 minijefe vs 4 y 6 en difícil)
	if is_normal_mode:
		_burst_shots_left = 4 if is_miniboss else 3
	else:
		_burst_shots_left = 6 if is_miniboss else 4
	_burst_interval_timer = 0.0

func _fire_single_shot() -> void:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if not player or not is_instance_valid(player):
		return
		
	var dir = (player.global_position - global_position).normalized()
	# Añadir un leve jitter/dispersión a la ráfaga para dinamismo
	var spread = deg_to_rad(randf_range(-6.0, 6.0))
	dir = dir.rotated(spread)
	
	var proj: EnemyProjectile = projectile_scene.instantiate()
	proj.source_enemy = self
	proj.global_position = global_position + (dir * (34.0 if is_miniboss else 26.0))
	if is_miniboss:
		proj.scale = Vector2(1.25, 1.25)
	if is_normal_mode:
		proj.speed = 225.0 # Proyectiles ligeramente más lentos en modo normal
	proj.set_target_direction(dir)
	get_parent().add_child(proj)
	
	# Mirar directamente hacia el jugador al disparar
	if dir.x > 0.05:
		_target_flip_x = -1.0
	elif dir.x < -0.05:
		_target_flip_x = 1.0
		
	# Leve expansión / pulsación al disparar (solo afecta apariencia visual, hitbox intacta)
	_shot_pulse = 1.25 if not is_miniboss else 1.32
	if SoundManager:
		SoundManager.play_enemy_attack()
	if sprite:
		var flash_tw := create_tween()
		flash_tw.tween_property(sprite, "modulate", Color(2.0, 2.0, 2.0, 1.0), 0.04)
		flash_tw.tween_property(sprite, "modulate", Color.WHITE, 0.08)

func _draw() -> void:
	if not _is_teleporting:
		VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)
	if _is_aiming:
		var local_target = to_local(_aiming_target_pos)
		# Láser de fijación azul telegrafiado
		var pulse = (sin(Time.get_ticks_msec() * 0.03) + 1.0) * 0.5
		var laser_color = Color(0.15, 0.55, 1.0, 0.4 + pulse * 0.45)
		draw_line(Vector2.ZERO, local_target, laser_color, 2.0)
		draw_circle(local_target, 4.0 + pulse * 4.0, Color(0.4, 0.8, 1.0, 0.7))

func _teleport() -> void:
	_is_teleporting = true
	_is_aiming = false
	queue_redraw()
	
	# Desvanecimiento / encogimiento antes de teletransportarse
	if sprite:
		var tw_out := create_tween()
		tw_out.tween_property(sprite, "scale", Vector2(_base_scale.x * 0.2 * _current_flip_x, _base_scale.y * 1.6), 0.15)
		tw_out.parallel().tween_property(sprite, "modulate:a", 0.0, 0.15)
		tw_out.tween_callback(_on_teleport_disappeared)

func _on_teleport_disappeared() -> void:
	# Buscar un nuevo punto válido estrictamente alejado de paredes
	var new_pos := _get_random_valid_pos()
	global_position = new_pos
	
	# Reaparecer con destello
	if sprite:
		sprite.scale = Vector2(_base_scale.x * 1.6 * _current_flip_x, _base_scale.y * 0.2)
		sprite.modulate.a = 1.0
		var tw_in := create_tween()
		tw_in.tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw_in.tween_callback(func():
			_is_teleporting = false
			# En modo normal la pausa antes de volver a apuntar es mayor
			_action_timer = randf_range(2.8, 3.6) if is_normal_mode else randf_range(2.0, 2.6)
		)

func _is_point_safe_from_walls(pt: Vector2, min_wall_dist: float = 65.0) -> bool:
	if not _room_polygon.is_empty():
		if not Geometry2D.is_point_in_polygon(pt, _room_polygon):
			return false
		var count = _room_polygon.size()
		for i in range(count):
			var p1 = _room_polygon[i]
			var p2 = _room_polygon[(i + 1) % count]
			var closest = Geometry2D.get_closest_point_to_segment(pt, p1, p2)
			if pt.distance_to(closest) < min_wall_dist:
				return false
				
	# Comprobar colisión física real contra cuerpos estáticos y muros
	var space = get_world_2d().direct_space_state
	if space:
		var shape_query = PhysicsShapeQueryParameters2D.new()
		var circle = CircleShape2D.new()
		circle.radius = 32.0 # Margen generoso (el radio real es 24px)
		shape_query.shape = circle
		shape_query.transform = Transform2D(0.0, pt)
		shape_query.collision_mask = 1 # Capa 1: paredes y obstáculos
		shape_query.collide_with_areas = false
		shape_query.collide_with_bodies = true
		var hits = space.intersect_shape(shape_query, 1)
		if not hits.is_empty():
			return false
			
	return true

func _get_random_valid_pos() -> Vector2:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	var player_pos = player.global_position if (player and is_instance_valid(player)) else Vector2.ZERO
	var enemies = get_tree().get_nodes_in_group("enemies")
	
	# Intento 1: Distancia ideal de combate (a >180px y <520px del jugador, lejos de otros enemigos y paredes)
	for attempt in range(50):
		var rx = randf_range(_room_bounds.position.x + 60.0, _room_bounds.end.x - 60.0)
		var ry = randf_range(_room_bounds.position.y + 60.0, _room_bounds.end.y - 60.0)
		var pt = Vector2(rx, ry)
		
		if not _is_point_safe_from_walls(pt, 65.0):
			continue
			
		var d_player = pt.distance_to(player_pos)
		if d_player < 180.0 or d_player > 540.0:
			continue
			
		var too_close_to_enemy = false
		for e in enemies:
			if is_instance_valid(e) and e != self and e is Node2D:
				if pt.distance_to(e.global_position) < 60.0:
					too_close_to_enemy = true
					break
		if too_close_to_enemy:
			continue
			
		return pt
		
	# Intento 2: Relajar restricción de distancia al jugador, pero mantener seguridad estricta de muros
	for attempt in range(35):
		var rx = randf_range(_room_bounds.position.x + 60.0, _room_bounds.end.x - 60.0)
		var ry = randf_range(_room_bounds.position.y + 60.0, _room_bounds.end.y - 60.0)
		var pt = Vector2(rx, ry)
		if _is_point_safe_from_walls(pt, 55.0) and pt.distance_to(player_pos) > 130.0:
			return pt
			
	# Fallback seguro: el centro de la sala verificado
	var center = _room_bounds.get_center()
	if _is_point_safe_from_walls(center, 40.0):
		return center
	return global_position

func take_damage(amount: int) -> void:
	current_health -= amount
	if SoundManager:
		SoundManager.play_enemy_hit()
	if hp_bar:
		hp_bar.value = max(0, current_health)
		_hp_bar_tween = VFXGlow.flash_enemy_hp_bar(self, hp_bar, _hp_bar_tween)
	if sprite:
		sprite.modulate = Color(3.0, 3.0, 3.0, 1.0)
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.12)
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
		
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
