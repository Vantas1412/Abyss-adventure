extends CharacterBody2D
class_name SlimeEnemy

signal died(enemy: Node2D)

@export var max_health: int = 3
var current_health: int = 3

@export var move_speed: float = 120.0
@export var puddle_drop_interval: float = 1.6

var puddle_scene = preload("res://scenes/environment/slime_puddle.tscn")

var _puddle_timer: float = 1.0
var _last_trail_pos: Vector2 = Vector2.ZERO
var _hop_cycle: float = 0.0
var _contact_damage_cooldown: float = 0.0
var _base_scale: Vector2 = Vector2(0.35, 0.35)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0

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
	if is_miniboss:
		_apply_miniboss_visuals()
	_last_trail_pos = global_position
	queue_redraw()

var is_miniboss: bool = false
var is_normal_mode: bool = false

func set_evolution(extra_hp: int, p_is_normal_mode: bool = false) -> void:
	is_normal_mode = p_is_normal_mode
	var base_hp = 2 if is_normal_mode else 3
	max_health = max(1, base_hp + extra_hp)
	current_health = max_health
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		
	# En modo normal: movimiento más lento y deja charcos con pausas más largas
	if is_normal_mode:
		move_speed = 100.0
		puddle_drop_interval = 2.5
	else:
		move_speed = 120.0
		puddle_drop_interval = 1.6
		
	if extra_hp > 0 and sprite and not is_miniboss:
		_base_scale = Vector2(0.395, 0.395)
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)

func set_miniboss(p_is_miniboss: bool = true) -> void:
	is_miniboss = p_is_miniboss
	if not is_miniboss:
		return
	max_health = int(max_health * 2.2) + 2
	current_health = max_health
	if not is_normal_mode:
		move_speed = 140.0
		puddle_drop_interval = 1.0 # Deja baba más rápido en difícil
	else:
		move_speed = 120.0
		puddle_drop_interval = 1.8
	_base_scale = Vector2(0.56, 0.56)
	_apply_miniboss_visuals()

func _apply_miniboss_visuals() -> void:
	if sprite:
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
	var col = get_node_or_null("CollisionShape2D")
	if col and col.shape:
		col.shape = col.shape.duplicate()
		if col.shape is CircleShape2D:
			col.shape.radius = 40.0
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		hp_bar.offset_left = -46.0
		hp_bar.offset_right = 46.0
		hp_bar.offset_top = -70.0
		hp_bar.offset_bottom = -62.0
	VFXGlow.apply_miniboss_crown(self, -82.0)
	VFXGlow.apply_miniboss_aura(self, Color(0.25, 1.0, 0.35, 0.95))
	queue_redraw()

func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly

func _physics_process(delta: float) -> void:
	var player = _get_player()
	
	if player and is_instance_valid(player):
		var to_player = player.global_position - global_position
		var dir = to_player.normalized()
		
		# Giro horizontal fluido estilo papel al cambiar de dirección
		if dir.x > 0.05:
			_target_flip_x = -1.0
		elif dir.x < -0.05:
			_target_flip_x = 1.0
			
		if _current_flip_x != _target_flip_x:
			_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
		
		# Animación viscosa de salto y baba
		_hop_cycle += delta * 7.0
		var hop_factor = sin(_hop_cycle)
		
		# Salto elástico vertical con deformación líquida y volteo horizontal combinado
		if sprite:
			var squish_x = 1.0 - (hop_factor * 0.18)
			var squish_y = 1.0 + (hop_factor * 0.22)
			sprite.flip_h = false
			sprite.scale = Vector2(_base_scale.x * squish_x * _current_flip_x, _base_scale.y * squish_y)
			sprite.position.y = -max(0.0, hop_factor) * 8.0
				
		var sep = _get_separation_vector()
		var wall_avoid = _get_wall_avoidance_vector()
		# Amortiguación de aproximación cuando ya está pegado al jugador para evitar superposición
		var player_avoid = -dir * 0.8 if to_player.length() < 46.0 else Vector2.ZERO
		var desired_dir = (dir + sep * 0.4 + wall_avoid * 0.8 + player_avoid).normalized()
		
		# Se mueve dando impulsos viscosos
		var speed_mult = 0.5 + 0.8 * max(0.0, hop_factor)
		velocity = velocity.move_toward(desired_dir * move_speed * speed_mult, 800.0 * delta)
		move_and_slide()
		
		if _contact_damage_cooldown > 0.0:
			_contact_damage_cooldown -= delta
			
		# Daño al contacto directo con el jugador (por colisión física o proximidad de toque)
		var touched_player: bool = false
		for i in range(get_slide_collision_count()):
			var col = get_slide_collision(i)
			var collider = col.get_collider()
			if collider is Player and is_instance_valid(collider):
				touched_player = true
				break
				
		var max_touch_dist = 58.0 if is_miniboss else 52.0
		if not touched_player and global_position.distance_to(player.global_position) <= max_touch_dist:
			touched_player = true
			
		if touched_player and _contact_damage_cooldown <= 0.0:
			_contact_damage_cooldown = 0.55 if is_miniboss else 0.6
			if player.has_method("take_damage"):
				player.take_damage(1, self)
				velocity = -dir * 140.0
				
		# Dejar manchas de fango verdoso suaves que se conectan visualmente
		if _last_trail_pos == Vector2.ZERO:
			_last_trail_pos = global_position
		var moved_dist: float = global_position.distance_to(_last_trail_pos)
		var min_sep: float = 60.0 if is_miniboss else 44.0
		if moved_dist >= min_sep:
			_last_trail_pos = global_position
			var puddle_r: float = 34.0 if is_miniboss else 22.0
			var puddle_dur: float = 3.6 if is_miniboss else 2.6
			_drop_puddle(puddle_r, puddle_dur)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()

func _drop_puddle(p_radius: float = -1.0, p_duration: float = -1.0) -> void:
	if not puddle_scene:
		return
	var puddle: SlimePuddle = puddle_scene.instantiate()
	puddle.global_position = global_position
	if p_radius > 0.0:
		puddle.puddle_radius = p_radius
	elif is_miniboss:
		puddle.puddle_radius = 34.0
	else:
		puddle.puddle_radius = 22.0
		
	if p_duration > 0.0:
		puddle.duration = p_duration
	elif is_miniboss:
		puddle.duration = 3.6
	else:
		puddle.duration = 2.6
		
	# Colocar el charco en PuddlesContainer (capa entre el terreno Z=0 y los personajes Z=2)
	var target_parent: Node = null
	if is_inside_tree():
		var room = get_tree().get_first_node_in_group("combat_room")
		if room and room.has_node("PuddlesContainer"):
			target_parent = room.get_node("PuddlesContainer")
		elif get_parent() and get_parent().get_parent() and get_parent().get_parent().has_node("PuddlesContainer"):
			target_parent = get_parent().get_parent().get_node("PuddlesContainer")
	if not target_parent:
		target_parent = get_parent()
		
	if target_parent:
		# Limitar acumulación excesiva si hay demasiados charcos en la sala
		if target_parent.get_child_count() > 20:
			var oldest = target_parent.get_child(0)
			if is_instance_valid(oldest) and oldest is SlimePuddle:
				oldest.queue_free()
		target_parent.call_deferred("add_child", puddle)

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)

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
			if d_sq < 2500.0 and d_sq > 0.001:
				var d: float = sqrt(d_sq)
				sep += (global_position - e.global_position) / (d * (d / 50.0))
	return sep.normalized() if sep.length_squared() > 0.01 else Vector2.ZERO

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
		# Deformación gelatinosa reactiva al recibir impacto
		tw.parallel().tween_property(sprite, "scale", Vector2(_base_scale.x * 1.35 * _current_flip_x, _base_scale.y * 0.7), 0.08)
		tw.tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.1)
	if current_health <= 0:
		_die()

func _die() -> void:
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemies")
	died.emit(self)
	
	# Al morir deja una mancha final de fango
	if global_position.distance_to(_last_trail_pos) >= 20.0:
		_drop_puddle(40.0 if is_miniboss else 28.0, 4.2)
	
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("on_enemy_killed"):
		player.on_enemy_killed()
		
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
