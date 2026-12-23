extends CharacterBody2D
class_name MageEnemy

signal died(enemy: Node2D)

@export var max_health: int = 1
var current_health: int = 1

@export var beam_length: float = 850.0
@export var warning_duration: float = 1.1
@export var channel_duration: float = 1.2 # Duración más breve del rayo
@export var beam_rotation_speed: float = 0.22 # Rotación aún más lenta (~12.5 deg/s)
@export var dash_speed: float = 520.0
@export var dash_duration: float = 0.38

enum State { IDLE, WARNING, CHANNELING, DASH }
var _current_state: State = State.IDLE

var _state_timer: float = 2.0
var _beam_angle: float = 0.0
var _damage_tick_timer: float = 0.0
var _base_scale: Vector2 = Vector2(0.35, 0.35)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0
var _dash_dir: Vector2 = Vector2.ZERO
var _trail_timer: float = 0.0

var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)
var _room_polygon: PackedVector2Array = []
var _cached_player: Node2D = null

func _get_player() -> Node2D:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	return _cached_player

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
	_state_timer = randf_range(1.5, 2.2)
	if is_miniboss:
		_apply_miniboss_visuals()
	queue_redraw()

var is_miniboss: bool = false
var is_normal_mode: bool = false

func set_evolution(extra_hp: int, p_is_normal_mode: bool = false) -> void:
	is_normal_mode = p_is_normal_mode
	var base_hp = 1
	max_health = max(1, base_hp + extra_hp)
	current_health = max_health
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		
	# En modo normal: telegrafiado más pausado, rotación más lenta y pausas más largas
	if is_normal_mode:
		warning_duration = 1.4
		channel_duration = 1.0
		beam_rotation_speed = 0.16
		_state_timer = randf_range(2.6, 3.4)
	else:
		warning_duration = 1.1
		channel_duration = 1.2
		beam_rotation_speed = 0.22
		
	if extra_hp > 0 and sprite and not is_miniboss:
		_base_scale = Vector2(0.395, 0.395)
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)

func set_miniboss(p_is_miniboss: bool = true) -> void:
	is_miniboss = p_is_miniboss
	if not is_miniboss:
		return
	max_health = int(max_health * 2.1) + 2
	current_health = max_health
	warning_duration = 1.1 if is_normal_mode else 0.8 # Prepara y dispara el rayo más rápido en difícil
	_base_scale = Vector2(0.56, 0.56)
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
	VFXGlow.apply_miniboss_aura(self, Color(0.75, 0.2, 1.0, 0.95))
	queue_redraw()

func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly

var _current_beam_endpoint: Vector2 = Vector2.ZERO

func _calculate_beam_endpoint(beam_dir: Vector2) -> Vector2:
	var max_reach = 3000.0 # Rango infinito
	var ray_target = global_position + (beam_dir * max_reach)
	var closest_pt = ray_target
	var min_dist = max_reach
	
	# 1. Colisión con la física de muros y obstáculos (capa 1)
	var space_state = get_world_2d().direct_space_state
	if space_state:
		var query = PhysicsRayQueryParameters2D.create(global_position, ray_target, 1, [self])
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var result = space_state.intersect_ray(query)
		if result:
			var d = global_position.distance_to(result.position)
			if d < min_dist:
				min_dist = d
				closest_pt = result.position
				
	# 2. Intersección geométrica de respaldo con los muros del polígono de la sala
	if not _room_polygon.is_empty():
		var count = _room_polygon.size()
		for i in range(count):
			var w1 = _room_polygon[i]
			var w2 = _room_polygon[(i + 1) % count]
			var hit = Geometry2D.segment_intersects_segment(global_position, ray_target, w1, w2)
			if hit != null:
				var d = global_position.distance_to(hit)
				if d < min_dist:
					min_dist = d
					closest_pt = hit
					
	return closest_pt

func _physics_process(delta: float) -> void:
	if _current_state != State.IDLE and _current_state != State.DASH:
		velocity = Vector2.ZERO # El mago se mantiene fijo al apuntar y canalizar
	
	if _damage_tick_timer > 0.0:
		_damage_tick_timer -= delta
		
	var player = _get_player()
	
	match _current_state:
		State.IDLE:
			_state_timer -= delta
			if sprite:
				sprite.rotation = lerp_angle(sprite.rotation, 0.0, delta * 10.0)
			if player and is_instance_valid(player):
				var to_player = player.global_position - global_position
				var dist = to_player.length()
				var dir = to_player.normalized()
				var desired := Vector2.ZERO
				
				# Si el jugador está demasiado cerca, el mago levita suavemente hacia atrás
				if dist < 220.0:
					desired = -dir
				elif dist > 480.0:
					desired = dir
				else:
					desired = Vector2(-dir.y, dir.x) * 0.5
					
				var wall_avoid = _get_wall_avoidance_vector()
				if wall_avoid != Vector2.ZERO:
					desired = (desired * 0.5 + wall_avoid * 1.1).normalized()
					
				velocity = velocity.move_toward(desired * 60.0, 300.0 * delta)
				move_and_slide()
				if dir.x > 0.05:
					_target_flip_x = -1.0
				elif dir.x < -0.05:
					_target_flip_x = 1.0
			else:
				velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
				move_and_slide()
				
			if _state_timer <= 0.0:
				_enter_warning()
				
		State.WARNING:
			_state_timer -= delta
			var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
			_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)
			
			if beam_dir.x > 0.05:
				_target_flip_x = -1.0
			elif beam_dir.x < -0.05:
				_target_flip_x = 1.0
				
			if sprite:
				# Mantener erguido mirando al frente hacia el objetivo
				sprite.rotation = lerp_angle(sprite.rotation, 0.0, delta * 14.0)
				# Vibración preparatoria sutil previa a que se desate el rayo
				if _state_timer < 0.22:
					var pre_shake = randf_range(-1.2, 1.2)
					sprite.position = Vector2(pre_shake, pre_shake)
				else:
					sprite.position = Vector2.ZERO
					
			queue_redraw()
			if _state_timer <= 0.0:
				_enter_channeling()
				
		State.CHANNELING:
			_state_timer -= delta
			
			# Rotar lentamente hacia la posición actual del jugador
			if player and is_instance_valid(player):
				var target_angle = (player.global_position - global_position).angle()
				_beam_angle = rotate_toward(_beam_angle, target_angle, beam_rotation_speed * delta)
					
			var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
			_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)
			
			if beam_dir.x > 0.05:
				_target_flip_x = -1.0
			elif beam_dir.x < -0.05:
				_target_flip_x = 1.0
			
			# Vibración/temblor por la emisión del láser (hitbox fija)
			if sprite:
				var shake_intensity = 3.5 if is_miniboss else 2.4
				var shake_offset = Vector2(
					randf_range(-shake_intensity, shake_intensity),
					randf_range(-shake_intensity, shake_intensity)
				)
				var shake_rot = deg_to_rad(randf_range(-4.0, 4.0))
				sprite.position = shake_offset
				sprite.rotation = shake_rot
			
			# Detectar si el rayo impacta al jugador
			_check_beam_hit_player(player)
			queue_redraw()
			
			if _state_timer <= 0.0:
				_enter_dash()
				
		State.DASH:
			_state_timer -= delta
			_trail_timer -= delta
			
			# Generar silueta de velocidad periódica
			if _trail_timer <= 0.0:
				_trail_timer = 0.04
				_spawn_dash_trail()
				
			var progress = clampf(_state_timer / dash_duration, 0.0, 1.0)
			var current_spd = dash_speed * (0.35 + 0.65 * progress)
			if is_miniboss:
				current_spd *= 1.15
				
			velocity = _dash_dir * current_spd
			move_and_slide()
			
			# Animación aerodinámica de dash: inclinación enérgica y estiramiento en la dirección de impulso
			if sprite:
				var lean = clampf(_dash_dir.x * 0.28, -0.32, 0.32)
				sprite.rotation = lerp_angle(sprite.rotation, lean, delta * 18.0)
				
				var stretch_x = 1.0 + (0.28 * progress)
				var squish_y = 1.0 - (0.18 * progress)
				sprite.flip_h = false
				sprite.scale = Vector2(_base_scale.x * _current_flip_x * stretch_x, _base_scale.y * squish_y)
				
			if _state_timer <= 0.0:
				_finish_dash()

	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
		
	if sprite:
		sprite.flip_h = false
		if _current_state == State.DASH:
			pass
		else:
			sprite.scale.x = _base_scale.x * _current_flip_x
			sprite.scale.y = _base_scale.y
			if _current_state != State.WARNING and _current_state != State.CHANNELING:
				sprite.position = Vector2.ZERO

func _enter_dash() -> void:
	if sprite:
		sprite.position = Vector2.ZERO
	_current_state = State.DASH
	_state_timer = dash_duration
	_trail_timer = 0.0
	_current_beam_endpoint = Vector2.ZERO
	queue_redraw()
	
	# Seleccionar dirección aleatoria hacia espacio abierto evitando paredes
	var angle := randf_range(0.0, TAU)
	var candidate_dir := Vector2.RIGHT.rotated(angle)
	var wall_avoid := _get_wall_avoidance_vector()
	if wall_avoid != Vector2.ZERO:
		candidate_dir = (candidate_dir + wall_avoid * 1.6).normalized()
		
	# Separación leve de otros enemigos
	var enemy_avoid := Vector2.ZERO
	var parent_node = get_parent()
	if parent_node:
		var child_cnt = parent_node.get_child_count()
		for i in range(child_cnt):
			var e = parent_node.get_child(i)
			if is_instance_valid(e) and e != self and e is Node2D:
				var d_sq: float = global_position.distance_squared_to(e.global_position)
				if d_sq < 4900.0 and d_sq > 0.01:
					enemy_avoid += (global_position - e.global_position) / sqrt(d_sq)
	if enemy_avoid != Vector2.ZERO:
		candidate_dir = (candidate_dir + enemy_avoid.normalized() * 0.8).normalized()
		
	_dash_dir = candidate_dir
	
	if _dash_dir.x > 0.05:
		_target_flip_x = -1.0
	elif _dash_dir.x < -0.05:
		_target_flip_x = 1.0
		
	# Efecto visual: destello al iniciar el dash
	if sprite:
		sprite.modulate = Color(2.6, 1.4, 3.2, 1.0)
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.2)
		
	if SoundManager:
		SoundManager.play_robot_action(true, 1)

func _finish_dash() -> void:
	velocity = Vector2.ZERO
	if sprite:
		sprite.position = Vector2.ZERO
		var tw := create_tween()
		tw.tween_property(sprite, "rotation", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_enter_idle()

func _spawn_dash_trail() -> void:
	if not sprite or not sprite.texture:
		return
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.texture_filter = sprite.texture_filter
	ghost.scale = sprite.scale
	ghost.rotation = sprite.rotation
	ghost.flip_h = sprite.flip_h
	ghost.global_position = sprite.global_position
	var trail_col = Color(0.9, 0.35, 1.0, 0.60) if not is_miniboss else Color(1.0, 0.45, 0.85, 0.70)
	ghost.modulate = trail_col
	ghost.z_index = z_index - 1
	var parent_node := get_parent()
	if parent_node:
		parent_node.add_child(ghost)
		var tw := ghost.create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.24).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ghost, "scale", ghost.scale * 0.82, 0.24)
		tw.tween_callback(ghost.queue_free)

func _enter_idle() -> void:
	if sprite:
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
	_current_state = State.IDLE
	# Pausa más larga antes del próximo ataque en modo normal
	_state_timer = randf_range(3.0, 4.0) if is_normal_mode else randf_range(2.0, 2.8)
	queue_redraw()

func _enter_warning() -> void:
	_current_state = State.WARNING
	_state_timer = warning_duration
	
	var player = _get_player()
	if player and is_instance_valid(player):
		_beam_angle = (player.global_position - global_position).angle()
			
	var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
	_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)
	
	if beam_dir.x > 0.05:
		_target_flip_x = -1.0
		_current_flip_x = -1.0
	elif beam_dir.x < -0.05:
		_target_flip_x = 1.0
		_current_flip_x = 1.0
	
	if sprite:
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color(2.5, 1.2, 3.0, 1.0), 0.15)
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.25)
	if SoundManager:
		SoundManager.play_robot_reload(true)
	queue_redraw()

func _enter_channeling() -> void:
	_current_state = State.CHANNELING
	_state_timer = channel_duration
	_damage_tick_timer = 0.0
	var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
	_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)
	if SoundManager:
		SoundManager.play_laser(true)
	queue_redraw()

func _check_beam_hit_player(player: Node2D) -> void:
	if not player or not is_instance_valid(player) or _damage_tick_timer > 0.0:
		return
		
	var p1 = global_position
	var p2 = _current_beam_endpoint
	
	var closest_pt = Geometry2D.get_closest_point_to_segment(player.global_position, p1, p2)
	var hit_dist = 36.0 if is_miniboss else 24.0
	if player.global_position.distance_to(closest_pt) <= hit_dist:
		_damage_tick_timer = 0.5 if is_miniboss else 0.6 # Intervalo entre golpes del rayo
		if player.has_method("take_damage"):
			player.take_damage(1, self)

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)
	var local_end = to_local(_current_beam_endpoint)
	
	if _current_state == State.WARNING:
		# Línea de aviso fina y punteada/pulsante que se detiene en muros
		var pulse = (sin(Time.get_ticks_msec() * 0.02) + 1.0) * 0.5
		var col = Color(1.0, 0.2, 0.8, 0.35 + (pulse * 0.4))
		draw_line(Vector2.ZERO, local_end, col, 3.5 if is_miniboss else 2.0)
		draw_circle(Vector2.ZERO, (14.0 if is_miniboss else 10.0) + pulse * 6.0, Color(0.9, 0.3, 1.0, 0.5))
		draw_circle(local_end, 8.0 if is_miniboss else 6.0, col)
		
	elif _current_state == State.CHANNELING:
		var beam_w_outer = 40.0 if is_miniboss else 26.0
		var beam_w_mid = 22.0 if is_miniboss else 14.0
		var beam_w_core = 8.0 if is_miniboss else 5.0
		# Resplandor exterior del rayo canalizado
		draw_line(Vector2.ZERO, local_end, Color(0.6, 0.1, 0.9, 0.35), beam_w_outer)
		# Haz de energía violeta brillante
		draw_line(Vector2.ZERO, local_end, Color(0.8, 0.3, 1.0, 0.85), beam_w_mid)
		# Núcleo blanco caliente central
		draw_line(Vector2.ZERO, local_end, Color(1.0, 1.0, 1.0, 0.95), beam_w_core)
		# Orbe de origen en el mago
		draw_circle(Vector2.ZERO, 24.0 if is_miniboss else 18.0, Color(0.85, 0.4, 1.0, 0.9))
		draw_circle(Vector2.ZERO, 14.0 if is_miniboss else 10.0, Color(1.0, 1.0, 1.0, 1.0))
		# Destello de impacto contra la pared
		draw_circle(local_end, 20.0 if is_miniboss else 15.0, Color(1.0, 0.4, 0.9, 0.8))
		draw_circle(local_end, 11.0 if is_miniboss else 8.0, Color(1.0, 1.0, 1.0, 0.95))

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
	if sprite:
		sprite.position = Vector2.ZERO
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

func _get_wall_avoidance_vector() -> Vector2:
	if _room_polygon.is_empty():
		return Vector2.ZERO
	if _room_bounds.size.x > 0.0 and _room_bounds.grow(-65.0).has_point(global_position):
		return Vector2.ZERO
	var is_inside: bool = Geometry2D.is_point_in_polygon(global_position, _room_polygon)
	var avoid := Vector2.ZERO
	var count = _room_polygon.size()
	for i in range(count):
		var p1 = _room_polygon[i]
		var p2 = _room_polygon[(i + 1) % count]
		var closest = Geometry2D.get_closest_point_to_segment(global_position, p1, p2)
		var dist = global_position.distance_to(closest)
		if dist < 65.0 and dist > 0.1:
			var push = (global_position - closest).normalized()
			if not is_inside:
				push = -push
			avoid += push * ((65.0 - dist) / 65.0)
	if not is_inside and avoid == Vector2.ZERO:
		avoid = (_room_bounds.get_center() - global_position).normalized()
	return avoid.normalized() if avoid.length() > 0.05 else Vector2.ZERO
