extends CharacterBody2D
class_name FreezerEnemy

signal died(enemy: Node2D)

@export var max_health: int = 2
var current_health: int = 2

@export var move_speed: float = 135.0
@export var aura_radius: float = 140.0

var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)
var _room_polygon: PackedVector2Array = []

var _contact_damage_cooldown: float = 0.0
var _aura_pulse_timer: float = 0.0

var _flank_angle: float = 0.0
var _flank_retarget_timer: float = 0.0

var _sneeze_timer: float = 3.5
var _is_shuddering: bool = false
var _base_scale: Vector2 = Vector2(0.375, 0.375)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0

var _active_aura_center: Vector2 = Vector2.ZERO
var _active_aura_radius: float = 140.0
var _should_draw_aura: bool = true
var _is_combined_aura: bool = false
var _cached_player: Node2D = null

func _get_player() -> Node2D:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	return _cached_player

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HPBar
@onready var aura_sprite: Sprite2D = $AuraSprite
var _hp_bar_tween: Tween = null

const COLD_AURA_TEX: Texture2D = preload("res://sprites/particles/cold aura.png")
const SNOW_PARTICLE_TEX: Texture2D = preload("res://sprites/particles/snow.png")
var snow_particles: CPUParticles2D = null

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 2
	z_as_relative = false
	add_to_group("enemies")
	add_to_group("freezers")
	current_health = max_health
	_flank_angle = randf_range(0.0, TAU)
	_flank_retarget_timer = randf_range(2.0, 3.5)
	_sneeze_timer = randf_range(3.0, 6.0)
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		VFXGlow.setup_enemy_hp_bar(hp_bar)
	if sprite and not is_miniboss: # el minijefe ya trae su tamaño de set_miniboss()
		_base_scale = Vector2(abs(sprite.scale.x), abs(sprite.scale.y))
	if not aura_sprite:
		aura_sprite = get_node_or_null("AuraSprite") as Sprite2D
	if not aura_sprite:
		aura_sprite = Sprite2D.new()
		aura_sprite.name = "AuraSprite"
		aura_sprite.texture = COLD_AURA_TEX
		aura_sprite.z_index = 1
		aura_sprite.z_as_relative = false
		add_child(aura_sprite)
		move_child(aura_sprite, 0)
	_setup_snow_particles()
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
		
	# En modo normal: velocidad más pausada y radio de aura más reducido
	if is_normal_mode:
		move_speed = 115.0
		aura_radius = 120.0
		_active_aura_radius = 120.0
	else:
		move_speed = 135.0
		aura_radius = 140.0
		_active_aura_radius = 140.0
		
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
		aura_radius = 230.0 # Radio de congelación notablemente más amplio en difícil
		_active_aura_radius = 230.0
		move_speed = 155.0
	else:
		aura_radius = 185.0
		_active_aura_radius = 185.0
		move_speed = 135.0
	_base_scale = Vector2(0.60, 0.60)
	if snow_particles:
		snow_particles.amount = 7
		snow_particles.emission_sphere_radius = aura_radius * 0.82
		snow_particles.scale_amount_min = 0.11
		snow_particles.scale_amount_max = 0.18
	_apply_miniboss_visuals()

func _setup_snow_particles() -> void:
	if snow_particles and is_instance_valid(snow_particles):
		return
	snow_particles = CPUParticles2D.new()
	snow_particles.name = "SnowAuraParticles"
	snow_particles.texture = SNOW_PARTICLE_TEX
	snow_particles.amount = 4 if not is_miniboss else 7
	snow_particles.lifetime = 1.4
	snow_particles.preprocess = 0.0
	snow_particles.speed_scale = 1.0
	snow_particles.explosiveness = 0.0
	snow_particles.randomness = 0.5
	
	snow_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	snow_particles.emission_sphere_radius = aura_radius * 0.82
	
	snow_particles.direction = Vector2(0, 1)
	snow_particles.spread = 180.0
	snow_particles.gravity = Vector2(0, 8.0)
	snow_particles.initial_velocity_min = 5.0
	snow_particles.initial_velocity_max = 15.0
	snow_particles.angular_velocity_min = -45.0
	snow_particles.angular_velocity_max = 45.0
	
	snow_particles.scale_amount_min = 0.08 if not is_miniboss else 0.11
	snow_particles.scale_amount_max = 0.14 if not is_miniboss else 0.18
	
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.2))
	scale_curve.add_point(Vector2(0.35, 1.0))
	scale_curve.add_point(Vector2(0.70, 0.9))
	scale_curve.add_point(Vector2(1.0, 0.0))
	snow_particles.scale_amount_curve = scale_curve
	
	var grad := Gradient.new()
	grad.set_color(0, Color(0.40, 0.88, 1.0, 0.0))
	grad.add_point(0.25, Color(0.55, 0.94, 1.0, 0.85))
	grad.add_point(0.75, Color(0.38, 0.85, 1.0, 0.75))
	grad.set_color(grad.get_point_count() - 1, Color(0.30, 0.78, 1.0, 0.0))
	snow_particles.color_ramp = grad
	
	snow_particles.z_index = 1
	snow_particles.z_as_relative = true
	add_child(snow_particles)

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
	VFXGlow.apply_miniboss_aura(self, Color(0.1, 0.85, 1.0, 0.95))
	queue_redraw()

func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly

var _fusion_check_timer: float = 0.0
var _cached_nearby_freezers: Array[FreezerEnemy] = []

func _physics_process(delta: float) -> void:
	if _contact_damage_cooldown > 0.0:
		_contact_damage_cooldown -= delta
	
	# Manejo del estornudo / estremecimiento periódico ("achoo")
	if not _is_shuddering:
		_sneeze_timer -= delta
		if _sneeze_timer <= 0.0:
			_trigger_sneeze()
	
	var player = _get_player()
	
	# 1. Movimiento inteligente con flanqueo al jugador
	if player and is_instance_valid(player):
		_flank_retarget_timer -= delta
		if _flank_retarget_timer <= 0.0:
			_flank_retarget_timer = randf_range(2.0, 3.5)
			_flank_angle = fmod(_flank_angle + randf_range(PI * 0.35, PI * 0.75), TAU)
			
		var to_player = player.global_position - global_position
		var dist = to_player.length()
		var direct_dir = to_player.normalized()
		
		# Punto de flanqueo asignado alrededor del jugador
		var flank_target = player.global_position + Vector2(cos(_flank_angle), sin(_flank_angle)) * 105.0
		var flank_dir = (flank_target - global_position).normalized()
		
		# Rodea por el flanco a distancia y converge directamente al acortar distancia
		var flank_weight = clamp((dist - 80.0) / 130.0, 0.0, 0.65)
		var target_dir = direct_dir.lerp(flank_dir, flank_weight).normalized()
		
		# Separación con otros enemigos
		var sep = _get_separation_vector()
		target_dir = (target_dir + sep * 0.4).normalized()
		
		# Repulsión de paredes para fluidez en esquinas y pasillos
		var wall_avoid = _get_wall_avoidance_vector()
		if wall_avoid != Vector2.ZERO:
			target_dir = (target_dir * 0.6 + wall_avoid * 1.1).normalized()
		
		velocity = velocity.move_toward(target_dir * move_speed, 850.0 * delta)
		move_and_slide()
		
		if velocity.x > 5.0:
			_target_flip_x = -1.0
		elif velocity.x < -5.0:
			_target_flip_x = 1.0
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		move_and_slide()
		
	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
		
	if sprite and not _is_shuddering:
		sprite.flip_h = false
		sprite.scale.x = _base_scale.x * _current_flip_x
		sprite.scale.y = _base_scale.y

	# 2. Fusión de radios si dos o más congeladores están juntos (actualizado a 10 Hz para evitar sobrecarga en WASM)
	_fusion_check_timer -= delta
	if _fusion_check_timer <= 0.0:
		_fusion_check_timer = 0.10
		var all_freezers = get_tree().get_nodes_in_group("freezers")
		_cached_nearby_freezers.clear()
		for f in all_freezers:
			if is_instance_valid(f) and f is FreezerEnemy:
				if global_position.distance_to(f.global_position) <= 240.0:
					_cached_nearby_freezers.append(f)
					
	var nearby_freezers = _cached_nearby_freezers
				
	if nearby_freezers.size() > 1:
		# Elegir el congelador ancla (con menor id de instancia) para dibujar y aplicar el radio único
		var is_anchor = true
		for f in nearby_freezers:
			if f.get_instance_id() < get_instance_id():
				is_anchor = false
				break
				
		if is_anchor:
			var sum_pos = Vector2.ZERO
			for f in nearby_freezers:
				sum_pos += f.global_position
			_active_aura_center = sum_pos / float(nearby_freezers.size())
			# El radio único crece al estar juntos
			_active_aura_radius = aura_radius + float(nearby_freezers.size() - 1) * 80.0
			_should_draw_aura = true
			_is_combined_aura = true
			
			# Ralentizar al jugador dentro del radio único combinado
			if player and is_instance_valid(player):
				if player.global_position.distance_to(_active_aura_center) <= _active_aura_radius:
					if player.has_method("apply_slow"):
						player.apply_slow(0.60 if is_normal_mode else 0.45, 0.25)
		else:
			_should_draw_aura = false
			_is_combined_aura = true
	else:
		# Separados: el tamaño vuelve a la normalidad en su propia posición
		_active_aura_center = global_position
		_active_aura_radius = aura_radius
		_should_draw_aura = true
		_is_combined_aura = false
		
		if player and is_instance_valid(player):
			if global_position.distance_to(player.global_position) <= _active_aura_radius:
				if player.has_method("apply_slow"):
					player.apply_slow(0.65 if is_normal_mode else 0.5, 0.25)

	# Actualizar posición y tamaño de partículas de nieve según el aura activa
	if snow_particles and is_instance_valid(snow_particles):
		snow_particles.position = to_local(_active_aura_center)
		snow_particles.emission_sphere_radius = _active_aura_radius * 0.82
		snow_particles.visible = _should_draw_aura

	# 3. Daño al tocar al jugador
	if player and is_instance_valid(player):
		var dist_player = global_position.distance_to(player.global_position)
		if dist_player <= 38.0 and _contact_damage_cooldown <= 0.0:
			_contact_damage_cooldown = 0.8
			if player.has_method("take_damage"):
				player.take_damage(1, self)
				if sprite:
					var tw := create_tween()
					tw.tween_property(sprite, "scale", Vector2(_base_scale.x * 1.2 * _current_flip_x, _base_scale.y * 0.8), 0.08)
					tw.tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.1)

	# Actualizar y animar el sprite del aura de frío con aumento y reducción suave de brillo
	if aura_sprite and is_instance_valid(aura_sprite):
		aura_sprite.visible = _should_draw_aura
		if _should_draw_aura:
			aura_sprite.position = to_local(_active_aura_center)
			# La textura cold aura.png mide 150x150 (radio base 75px)
			var target_scale: float = _active_aura_radius / 75.0
			aura_sprite.scale = Vector2(target_scale, target_scale)
			
			# Animación suave de brillo (respiración / pulso de luz)
			_aura_pulse_timer += delta * 2.5
			var pulse: float = (sin(_aura_pulse_timer) + 1.0) * 0.5 # Rango 0.0 a 1.0
			var brightness: float = lerpf(0.85, 1.45, pulse) if not _is_combined_aura else lerpf(1.2, 1.85, pulse)
			var alpha: float = lerpf(0.70, 0.95, pulse)
			aura_sprite.modulate = Color(brightness, brightness * 1.05, brightness * 1.15, alpha)

func _trigger_sneeze() -> void:
	_is_shuddering = true
	_sneeze_timer = randf_range(6.5, 9.5) if is_normal_mode else randf_range(4.5, 7.5) # Intervalo entre estornudos
	
	if not sprite:
		_is_shuddering = false
		return
		
	# Animación de estremecimiento / anticipación de estornudo:
	# 1. Tiembla de frío (escalofrío rápido)
	# 2. Se infla hacia atrás aguantando el estornudo
	# 3. Estornuda hacia adelante soltando el texto "achoo"
	# 4. Regresa suavemente a la escala base
	var tw := create_tween()
	
	# Escalofrío previo (pequeña vibración lateral)
	tw.tween_property(sprite, "rotation", deg_to_rad(8.0), 0.05)
	tw.tween_property(sprite, "rotation", deg_to_rad(-8.0), 0.05)
	tw.tween_property(sprite, "rotation", deg_to_rad(6.0), 0.05)
	tw.tween_property(sprite, "rotation", deg_to_rad(-6.0), 0.05)
	tw.tween_property(sprite, "rotation", 0.0, 0.04)
	
	# Inhalación / compresión previa
	tw.parallel().tween_property(sprite, "scale", Vector2(_base_scale.x * 0.85 * _current_flip_x, _base_scale.y * 1.22), 0.16)
	
	# ¡ESTORNUDO! Expansión explosiva hacia adelante
	tw.tween_callback(_spawn_achoo_text)
	tw.tween_property(sprite, "scale", Vector2(_base_scale.x * 1.35 * _current_flip_x, _base_scale.y * 0.72), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	# Recuperación elástica
	tw.tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_is_shuddering = false
		if sprite:
			sprite.rotation = 0.0
			sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
	)

func _spawn_achoo_text() -> void:
	var label := Label.new()
	label.text = "achoo"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	# Celeste gélido con borde azul oscuro escarchado
	label.add_theme_color_override("font_color", Color(0.7, 0.95, 1.0, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.15, 0.32, 1.0))
	label.add_theme_constant_override("outline_size", 6)
	label.pivot_offset = Vector2(30, 15)
	label.scale = Vector2.ZERO
	label.global_position = global_position + Vector2(-30, -50)
	
	var parent_node = get_parent()
	if not parent_node:
		parent_node = self
	parent_node.add_child(label)
	
	var tw := label.create_tween()
	# Pop elástico al aparecer
	tw.tween_property(label, "scale", Vector2(1.25, 1.25), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2(1.0, 1.0), 0.06)
	# Flota hacia arriba inclinándose como un suspiro helado
	tw.parallel().tween_property(label, "position:y", label.position.y - 35.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "rotation", deg_to_rad(randf_range(-12.0, 12.0)), 0.6)
	tw.tween_interval(0.2)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(label, "position:y", label.position.y - 50.0, 0.25)
	tw.tween_callback(label.queue_free)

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
			if d_sq < 3025.0 and d_sq > 0.001:
				var d: float = sqrt(d_sq)
				sep += (global_position - e.global_position) / (d * (d / 55.0))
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

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)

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
	if snow_particles and is_instance_valid(snow_particles):
		snow_particles.emitting = false
	if aura_sprite and is_instance_valid(aura_sprite):
		var tw_a := create_tween()
		tw_a.tween_property(aura_sprite, "modulate:a", 0.0, 0.18)
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemies")
	remove_from_group("freezers")
	died.emit(self)
	
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("on_enemy_killed"):
		player.on_enemy_killed()
		
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
