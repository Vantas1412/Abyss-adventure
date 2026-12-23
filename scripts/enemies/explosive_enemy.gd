extends CharacterBody2D
class_name ExplosiveEnemy

signal died(enemy: Node2D)

@export var max_health: int = 3
var current_health: int = 3

@export var move_speed: float = 145.0
@export var blast_radius: float = 200.0 # Radio de explosión aumentado
@export var fuse_duration: float = 1.05 # 3 pulsaciones marcadas (0.35s cada una)

var _is_fusing: bool = false
var _fuse_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _invulnerable_timer: float = 0.0
var _last_pulse_beep_idx: int = -1

const ExplosionEffect = preload("res://scripts/effects/explosion_effect.gd")

var _base_scale: Vector2 = Vector2(0.375, 0.375)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0
var _is_landing: bool = false
var _is_airborne: bool = false
var _airborne_timer: float = 0.0
var _airborne_duration: float = 1.0
var _coin_spin_angle: float = 0.0

var _blast_anim_radius: float = 0.0
var _blast_anim_alpha: float = 0.0

var _flank_angle: float = 0.0
var _flank_retarget_timer: float = 0.0

var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)
var _room_polygon: PackedVector2Array = []

const RANGO_EXP_TEX: Texture2D = preload("res://sprites/particles/rango exp.png")

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HPBar
@onready var aura_sprite: Sprite2D = $AuraSprite
var _hp_bar_tween: Tween = null

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 2
	z_as_relative = false
	add_to_group("enemies")
	current_health = max_health
	_flank_angle = randf_range(0.0, TAU)
	_flank_retarget_timer = randf_range(2.0, 3.5)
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
		aura_sprite.texture = RANGO_EXP_TEX
		aura_sprite.z_index = 1
		aura_sprite.z_as_relative = false
		aura_sprite.visible = false
		add_child(aura_sprite)
		move_child(aura_sprite, 0)
	if is_miniboss:
		_apply_miniboss_visuals()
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
		
	# En modo normal: persecución más lenta, mecha más larga y radio algo menor
	if is_normal_mode:
		move_speed = 125.0
		blast_radius = 175.0
		fuse_duration = 1.45
	else:
		move_speed = 145.0
		blast_radius = 200.0
		fuse_duration = 1.05
		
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
		blast_radius = 250.0 # Radio de explosión ajustado para minijefe en difícil
		fuse_duration = 0.85 # Detona y ataca más rápido
		move_speed *= 1.15
	else:
		blast_radius = 210.0
		fuse_duration = 1.2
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
	VFXGlow.apply_miniboss_aura(self, Color(1.0, 0.35, 0.08, 0.95))
	queue_redraw()

var _cached_player: Node2D = null

func _get_player() -> Node2D:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	return _cached_player

func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly

func _physics_process(delta: float) -> void:
	var player = _get_player()
	
	if _invulnerable_timer > 0.0:
		_invulnerable_timer -= delta
		
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
		
	# 1. Estado en el aire tras explotar (vuelo parabólico y giro vertical de moneda)
	if _is_airborne:
		velocity = Vector2.ZERO
		move_and_slide() # Mantiene la hitbox física intacta y fija en el suelo
		
		_airborne_timer += delta
		var t = clampf(_airborne_timer / _airborne_duration, 0.0, 1.0)
		
		# Altura parabólica en el aire (máximo 150px en t = 0.5)
		var jump_height = 150.0
		var current_y = -4.0 * jump_height * t * (1.0 - t)
		
		if sprite:
			sprite.position.y = current_y
			
			# Giro vertical como una moneda tirada al aire (scale.y oscilando por el coseno)
			_coin_spin_angle += delta * 24.0 # ~4 vueltas completas en 1s
			sprite.scale.y = _base_scale.y * cos(_coin_spin_angle)
			sprite.scale.x = _base_scale.x * _target_flip_x
			
		queue_redraw()
		
		if t >= 1.0:
			_is_airborne = false
			# Pausa más larga al aterrizar antes de poder iniciar otra mecha en normal
			_cooldown_timer = 3.2 if is_normal_mode else 2.0
			_is_landing = true
			_current_flip_x = _target_flip_x
			if sprite:
				sprite.position = Vector2.ZERO
				sprite.modulate = Color.WHITE
				# Rebote de aterrizaje con la orientación horizontal correcta
				var land_flip = _target_flip_x
				var land_tw := create_tween()
				land_tw.tween_property(sprite, "scale", Vector2(_base_scale.x * 1.3 * land_flip, _base_scale.y * 0.7), 0.08)
				land_tw.tween_property(sprite, "scale", Vector2(_base_scale.x * land_flip, _base_scale.y), 0.12)
				land_tw.tween_callback(func(): _is_landing = false)
		return

	# 2. Estado de mecha con 3 pulsaciones antes de explotar
	if _is_fusing:
		_fuse_timer -= delta
		var elapsed = fuse_duration - _fuse_timer
		var total_progress = clampf(elapsed / fuse_duration, 0.0, 1.0)
		
		# Asegurar orientación completa hacia el jugador sin aplastarse
		_current_flip_x = _target_flip_x
		
		# 3 pulsaciones marcadas (0, 1, 2)
		var pulse_idx = int(floor(total_progress * 3.0))
		pulse_idx = clamp(pulse_idx, 0, 2)
		if pulse_idx != _last_pulse_beep_idx:
			_last_pulse_beep_idx = pulse_idx
			if SoundManager:
				SoundManager.play_fuse_beep(pulse_idx)
				
		var sub_progress = fmod(total_progress * 3.0, 1.0)
		var pulse_curve = sin(sub_progress * PI)
		
		if sprite:
			# Aumentar la escala con cada pulsación sucesiva manteniendo el ancho completo
			var swell_amplitude = 0.18 + float(pulse_idx) * 0.12 # 0.18, 0.30, 0.42
			var current_scale_mult = 1.0 + (swell_amplitude * pulse_curve)
			sprite.flip_h = false
			sprite.scale = Vector2(_base_scale.x * current_scale_mult * _target_flip_x, _base_scale.y * current_scale_mult)
			
			# Destello de color en cada pulsación
			var flash_colors = [
				Color(1.0, 0.60, 0.15, 1.0), # Pulso 1: Naranja brillante
				Color(1.0, 0.88, 0.20, 1.0), # Pulso 2: Amarillo fuego
				Color(2.5, 0.45, 0.20, 1.0)  # Pulso 3: Blanco/rojo incandescente
			]
			var col = flash_colors[pulse_idx]
			sprite.modulate = Color.WHITE.lerp(col, 0.35 + 0.65 * pulse_curve)
			
		# Mostrar aura amarilla del radio de explosión en el suelo con aumento y reducción suave de brillo
		if aura_sprite and is_instance_valid(aura_sprite):
			aura_sprite.visible = true
			var target_scale: float = blast_radius / 75.0
			aura_sprite.scale = Vector2(target_scale, target_scale)
			var pulse_glow: float = (sin(_fuse_timer * 16.0) + 1.0) * 0.5
			var brightness: float = lerpf(0.9, 1.55, pulse_glow)
			var alpha: float = lerpf(0.5, 0.88, pulse_glow)
			# Tinte amarillo vibrante sobre la escala de grises de rango exp.png
			aura_sprite.modulate = Color(brightness * 1.15, brightness * 0.95, brightness * 0.20, alpha)
		
		# Detener movimiento para concentrar la energía de las pulsaciones
		velocity = velocity.move_toward(Vector2.ZERO, 800.0 * delta)
		move_and_slide()
		
		if _fuse_timer <= 0.0:
			_explode()
	else:
		if aura_sprite and is_instance_valid(aura_sprite):
			aura_sprite.visible = false
		# 3. Persecución inteligente con flanqueo al jugador
		if player and is_instance_valid(player):
			_flank_retarget_timer -= delta
			if _flank_retarget_timer <= 0.0:
				_flank_retarget_timer = randf_range(2.0, 3.5)
				_flank_angle = fmod(_flank_angle + randf_range(PI * 0.35, PI * 0.75), TAU)
				
			var to_player = player.global_position - global_position
			var dist = to_player.length()
			var direct_dir = to_player.normalized()
			
			# Punto de flanqueo asignado alrededor del jugador
			var flank_target = player.global_position + Vector2(cos(_flank_angle), sin(_flank_angle)) * 110.0
			var flank_dir = (flank_target - global_position).normalized()
			
			# Si está lejos, busca rodear por el flanco; al acercarse, converge directo al jugador
			var flank_weight = clamp((dist - 80.0) / 130.0, 0.0, 0.65)
			var target_dir = direct_dir.lerp(flank_dir, flank_weight).normalized()
			
			# Separación con otros enemigos cercanos para evitar amontonamiento
			var sep = _get_separation_vector()
			target_dir = (target_dir + sep * 0.4).normalized()
			
			# Repulsión de paredes para sortear esquinas y corredores con fluidez
			var wall_avoid = _get_wall_avoidance_vector()
			if wall_avoid != Vector2.ZERO:
				target_dir = (target_dir * 0.6 + wall_avoid * 1.1).normalized()
			
			velocity = velocity.move_toward(target_dir * move_speed, 900.0 * delta)
			move_and_slide()
			
			if velocity.x > 5.0:
				_target_flip_x = -1.0
			elif velocity.x < -5.0:
				_target_flip_x = 1.0
				
			if not _is_airborne and _current_flip_x != _target_flip_x:
				_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
				
			if sprite and not _is_airborne and not _is_fusing and not _is_landing:
				sprite.flip_h = false
				sprite.scale.x = _base_scale.x * _current_flip_x
				sprite.scale.y = _base_scale.y
				
			# Iniciar mecha si está cerca del jugador y no está en enfriamiento
			if dist <= 165.0 and _cooldown_timer <= 0.0:
				_start_fuse()
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
			move_and_slide()
			if not _is_airborne and _current_flip_x != _target_flip_x:
				_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
			if sprite and not _is_airborne and not _is_fusing and not _is_landing:
				sprite.flip_h = false
				sprite.scale.x = _base_scale.x * _current_flip_x
				sprite.scale.y = _base_scale.y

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
	if _room_bounds.size.x > 0.0 and _room_bounds.grow(-70.0).has_point(global_position):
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

func _start_fuse() -> void:
	_is_fusing = true
	_fuse_timer = fuse_duration
	_last_pulse_beep_idx = -1
	
	# Fijar orientación hacia el jugador para detonar de frente
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		_target_flip_x = -1.0 if player.global_position.x >= global_position.x else 1.0
	else:
		_target_flip_x = -1.0 if _target_flip_x <= 0.0 else 1.0
		
	# Completar el volteo inmediatamente a escala completa para evitar que quede aplastado o a medio voltear
	_current_flip_x = _target_flip_x
	if sprite:
		sprite.flip_h = false
		sprite.scale = Vector2(_base_scale.x * _target_flip_x, _base_scale.y)

func _explode() -> void:
	_is_fusing = false
	if aura_sprite and is_instance_valid(aura_sprite):
		aura_sprite.visible = false
	_invulnerable_timer = 1.0 # Inmune durante 1 segundo tras explotar
	
	# Daño al jugador si está en el radio de la explosión
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= blast_radius:
			if player.has_method("take_damage"):
				player.take_damage(1, self)
				
	if SoundManager:
		SoundManager.play_explosion()
	# Explosión usando ExplosionEffect con range exp.png escalado al radio exacto
	ExplosionEffect.create_explosion(get_parent(), global_position, blast_radius / 75.0, false)
	if player and is_instance_valid(player) and player.has_method("apply_screen_shake"):
		var dist_to_player = global_position.distance_to(player.global_position)
		if dist_to_player < blast_radius * 1.5:
			player.apply_screen_shake(3.0, 0.16)
	
	# Texto en arco ("Bam!", "Bum!" o "Kaboom!")
	_spawn_arc_comic_text()
	
	# Lanzamiento por los aires con giro vertical de moneda y pulsación inicial
	_start_airborne_coin_flip()

func _start_airborne_coin_flip() -> void:
	_is_airborne = true
	_airborne_timer = 0.0
	_coin_spin_angle = 0.0
	velocity = Vector2.ZERO
	if sprite:
		sprite.scale = Vector2(_base_scale.x * 1.45 * _target_flip_x, _base_scale.y * 1.45)

func _spawn_arc_comic_text() -> void:
	var words = ["Bam!", "Bum!", "Kaboom!"]
	var chosen_word: String = words.pick_random()
	
	var container := Node2D.new()
	container.global_position = global_position
	get_parent().add_child(container)
	
	var letter_count = chosen_word.length()
	var arc_spread = deg_to_rad(38.0)
	var arc_radius = 70.0
	var arc_center = Vector2(0, -45.0)
	
	for i in range(letter_count):
		var char_str = chosen_word[i]
		var t_norm = 0.0
		if letter_count > 1:
			t_norm = (float(i) / float(letter_count - 1)) - 0.5
		
		var angle = -PI * 0.5 + (t_norm * arc_spread)
		var char_pos = arc_center + Vector2(cos(angle), sin(angle)) * arc_radius
		
		var lbl := Label.new()
		lbl.text = char_str
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		
		# Estilo cómic de impacto
		var f_size = 32 if chosen_word.length() <= 4 else 26
		lbl.add_theme_font_size_override("font_size", f_size)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.15, 1.0))
		lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.02, 1.0))
		lbl.add_theme_constant_override("outline_size", 6)
		
		lbl.position = char_pos - Vector2(16.0, 22.0)
		lbl.pivot_offset = Vector2(16.0, 22.0)
		lbl.rotation = angle + (PI * 0.5)
		lbl.scale = Vector2.ZERO
		container.add_child(lbl)
		
		var tw := lbl.create_tween()
		var delay = float(i) * 0.025
		tw.tween_interval(delay)
		tw.tween_property(lbl, "scale", Vector2(1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.06)
		tw.tween_interval(0.4)
		tw.parallel().tween_property(lbl, "position:y", lbl.position.y - 25.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.35)
		
	var cleanup_tw := container.create_tween()
	cleanup_tw.tween_interval(1.1)
	cleanup_tw.tween_callback(container.queue_free)

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)

func take_damage(amount: int) -> void:
	if _invulnerable_timer > 0.0:
		return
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
	if aura_sprite and is_instance_valid(aura_sprite):
		aura_sprite.visible = false
	_is_airborne = false
	_is_fusing = false
	_is_landing = false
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
