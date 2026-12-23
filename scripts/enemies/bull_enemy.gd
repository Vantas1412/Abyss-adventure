extends CharacterBody2D
class_name BullEnemy

signal died(enemy: Node2D)

@export var max_health: int = 3
var current_health: int = 3

@export var charge_speed: float = 520.0
@export var prepare_time: float = 0.8
@export var stun_duration: float = 2.0
@export var impact_blast_radius: float = 120.0

const ExplosionEffect = preload("res://scripts/effects/explosion_effect.gd")
const StarBurst = preload("res://scripts/effects/star_burst.gd")
const STAR_PARTICLE_TEX: Texture2D = preload("res://sprites/particles/star.png")

enum State { PREPARE, CHARGING, STUNNED }
var _current_state: State = State.PREPARE

var _state_timer: float = 0.8
var _charge_dir: Vector2 = Vector2.DOWN
var _hit_player_during_charge: bool = false
var _dizzy_angle: float = 0.0
var _coin_spin_angle: float = 0.0

var _base_scale: Vector2 = Vector2(0.375, 0.375)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0
var _charge_run_time: float = 0.0
var _trail_timer: float = 0.0
var _bounce_velocity: Vector2 = Vector2.ZERO
var _bounce_decay: float = 0.0

var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)
var _room_polygon: PackedVector2Array = []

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
	_enter_prepare()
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
		
	# En modo normal atacan más lento, pausan más tiempo al preparar y al aturdirse
	if is_normal_mode:
		prepare_time = 1.15
		stun_duration = 2.6
		charge_speed = 460.0
		impact_blast_radius = 105.0
	else:
		prepare_time = 0.8
		stun_duration = 2.0
		charge_speed = 520.0
		impact_blast_radius = 120.0
		
	if extra_hp > 0 and sprite and not is_miniboss:
		_base_scale = Vector2(0.42, 0.42)
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)

func set_miniboss(p_is_miniboss: bool = true) -> void:
	is_miniboss = p_is_miniboss
	if not is_miniboss:
		return
	max_health = int(max_health * 2.2) + 2
	current_health = max_health
	if not is_normal_mode:
		prepare_time = 0.55 # Se prepara y ataca más rápido
		charge_speed = 620.0 # Embestida más veloz
		impact_blast_radius = 145.0 # Onda expansiva mayor
	else:
		prepare_time = 0.9 # Minijefe en normal tiene más anticipación
		charge_speed = 520.0
		impact_blast_radius = 120.0
	_base_scale = Vector2(0.60, 0.60)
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
	VFXGlow.apply_miniboss_aura(self, Color(1.0, 0.24, 0.08, 0.95))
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
	
	# Solución antideslizamiento y antiatasco: asegurar que nunca quede encajado en un muro
	_resolve_wall_penetration()
	
	if _current_state != State.STUNNED and _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
	
	match _current_state:
		State.PREPARE:
			velocity = Vector2.ZERO
			_state_timer -= delta
			
			# Orientar hacia el jugador antes de embestir
			if player and is_instance_valid(player):
				var to_player = (player.global_position - global_position).normalized()
				if to_player != Vector2.ZERO:
					_charge_dir = to_player
				if _charge_dir.x > 0.05:
					_target_flip_x = -1.0
				elif _charge_dir.x < -0.05:
					_target_flip_x = 1.0
				if sprite:
					sprite.flip_h = false
					sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
			
			# Redibujar la trayectoria de puntería en tiempo real para que coincida con el jugador
			queue_redraw()
			
			if _state_timer <= 0.0:
				_enter_charging()
				
		State.CHARGING:
			_charge_run_time += delta
			_trail_timer -= delta
			if _trail_timer <= 0.0:
				_trail_timer = 0.045
				_spawn_charge_trail()
			
			if _charge_dir.x > 0.05:
				_target_flip_x = -1.0
			elif _charge_dir.x < -0.05:
				_target_flip_x = 1.0
			
			# Carrera firme y estable en el suelo (sin saltitos)
			if sprite:
				sprite.position = Vector2.ZERO
				sprite.rotation = 0.0
				sprite.flip_h = false
				sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
				queue_redraw()
				
			velocity = _charge_dir * charge_speed
			move_and_slide()
			
			# Choque contra el jugador: provoca explosión que causa 1 de daño
			if player and is_instance_valid(player) and not _hit_player_during_charge:
				if global_position.distance_to(player.global_position) <= 44.0:
					_hit_player_during_charge = true
					_trigger_impact_explosion(-_charge_dir)
					return
						
			# Detectar colisiones: empujar suavemente a otros enemigos y explotar contra muros
			var hit_wall = is_on_wall()
			var wall_normal = Vector2.ZERO
			
			for i in range(get_slide_collision_count()):
				var col = get_slide_collision(i)
				var collider = col.get_collider()
				if collider and is_instance_valid(collider):
					if collider is StaticBody2D or collider.is_in_group("walls"):
						hit_wall = true
						wall_normal = col.get_normal()
					elif collider is Player:
						if not _hit_player_during_charge:
							_hit_player_during_charge = true
							_trigger_impact_explosion(-_charge_dir)
							return
					elif collider.is_in_group("enemies") and collider != self:
						# Empuje suave con velocidad acotada (límite máximo 160.0)
						var push_dir = (collider.global_position - global_position).normalized()
						if push_dir == Vector2.ZERO:
							push_dir = Vector2(-_charge_dir.y, _charge_dir.x)
						if collider is CharacterBody2D:
							collider.velocity = push_dir * 140.0
						_safe_nudge_enemy(collider, push_dir * (120.0 * delta))
						
			# Apartar con límite de velocidad seguro a cualquier enemigo cercano en el camino
			var nearby_enemies = get_tree().get_nodes_in_group("enemies")
			for enemy in nearby_enemies:
				if is_instance_valid(enemy) and enemy != self and enemy is CharacterBody2D:
					var d = global_position.distance_to(enemy.global_position)
					if d <= 48.0:
						var push_dir = (enemy.global_position - global_position).normalized()
						if push_dir == Vector2.ZERO:
							push_dir = Vector2(-_charge_dir.y, _charge_dir.x)
						# Límite seguro de velocidad para que no salgan disparados
						enemy.velocity = push_dir * 140.0
						_safe_nudge_enemy(enemy, push_dir * (140.0 * delta))
						
			# Solo se aturde, rebota y explota al chocar contra un muro
			if hit_wall:
				if wall_normal == Vector2.ZERO:
					wall_normal = -_charge_dir
				_trigger_impact_explosion(wall_normal)
				return
				
		State.STUNNED:
			_state_timer -= delta
			_dizzy_angle += delta * 6.0
			
			# Aplicar rebote elástico hacia afuera de la pared durante el primer instante del aturdimiento
			if _bounce_decay > 0.0:
				_bounce_decay -= delta
				velocity = _bounce_velocity * clampf(_bounce_decay / 0.16, 0.0, 1.0)
				move_and_slide()
			else:
				velocity = Vector2.ZERO
				# Mantiene la hitbox física intacta y fija en su sitio
				move_and_slide()
			
			# Animación de aturdimiento: giro horizontal rotando sobre sí mismo
			# como una moneda girando tambaleándose (modulando scale.x con wobble en Y y rotación)
			_coin_spin_angle += delta * 18.0 # Giros horizontales rítmicos
			if sprite:
				# Rotación horizontal tipo moneda (coseno sobre el eje X)
				var spin_x = cos(_coin_spin_angle)
				# Tambaleo oscilante tipo mareo
				var wobble_tilt = sin(_coin_spin_angle * 0.5) * deg_to_rad(14.0)
				var wobble_y_offset = -abs(sin(_coin_spin_angle)) * 3.5
				
				sprite.scale.x = _base_scale.x * spin_x
				sprite.scale.y = _base_scale.y * (1.0 + 0.12 * abs(sin(_coin_spin_angle)))
				sprite.rotation = wobble_tilt
				sprite.position = Vector2(0.0, wobble_y_offset)
				
			# Redibujar para animar el giro orbital 3D de las estrellitas de mareo
			queue_redraw()
			
			if _state_timer <= 0.0:
				_enter_prepare()

# Solución para evitar que los enemigos queden atascados dentro de las paredes
func _resolve_wall_penetration() -> void:
	if _room_polygon.is_empty():
		return
	if _room_bounds.size.x > 0.0 and _room_bounds.grow(-35.0).has_point(global_position):
		return
	var is_inside: bool = Geometry2D.is_point_in_polygon(global_position, _room_polygon)
	var min_safe_dist: float = 28.0 # Radio del toro + margen de muro
	var closest_overall: Vector2 = Vector2.ZERO
	var min_dist_found: float = 999999.0
	var count = _room_polygon.size()
	for i in range(count):
		var p1 = _room_polygon[i]
		var p2 = _room_polygon[(i + 1) % count]
		var closest = Geometry2D.get_closest_point_to_segment(global_position, p1, p2)
		var dist = global_position.distance_to(closest)
		if dist < min_dist_found:
			min_dist_found = dist
			closest_overall = closest
			
	if min_dist_found < min_safe_dist or not is_inside:
		var push_dir: Vector2
		if is_inside:
			push_dir = (global_position - closest_overall).normalized()
		else:
			push_dir = (closest_overall - global_position).normalized()
		if push_dir == Vector2.ZERO:
			push_dir = (_room_bounds.get_center() - global_position).normalized()
		if push_dir == Vector2.ZERO:
			push_dir = Vector2.UP
		global_position = closest_overall + (push_dir * min_safe_dist)

# Desplazamiento seguro que no empuje a otro enemigo dentro de las paredes
func _safe_nudge_enemy(target_enemy: CharacterBody2D, offset: Vector2) -> void:
	var next_pos = target_enemy.global_position + offset
	if not _room_polygon.is_empty():
		if not Geometry2D.is_point_in_polygon(next_pos, _room_polygon):
			return
		var count = _room_polygon.size()
		var too_close = false
		for i in range(count):
			var p1 = _room_polygon[i]
			var p2 = _room_polygon[(i + 1) % count]
			var closest = Geometry2D.get_closest_point_to_segment(next_pos, p1, p2)
			if next_pos.distance_to(closest) < 28.0:
				too_close = true
				break
		if not too_close:
			target_enemy.global_position = next_pos
	else:
		target_enemy.global_position = next_pos

func _trigger_impact_explosion(wall_normal: Vector2) -> void:
	# Rebote de rechazo al chocar contra la pared (impulso hacia la normal del muro)
	var bounce_dir = wall_normal.normalized()
	_bounce_velocity = bounce_dir * 180.0
	_bounce_decay = 0.16
	
	# Efecto visual de explosión (utiliza ExplosionEffect con range exp.png)
	ExplosionEffect.create_explosion(get_parent(), global_position, 1.15, true)
	StarBurst.create_burst(get_parent(), global_position, Color(1.0, 0.88, 0.25, 1.0), 1.15, 6)
	
	# Mostrar texto "Bonk!"
	_spawn_bonk_text()
	if SoundManager:
		SoundManager.play_projectile_hit()
	
	# Deformación al chocar: se estrecha fuertemente hacia la dirección donde chocó
	# (como si se presionara contra la pared)
	_play_wall_impact_squish(_charge_dir)
	
	# Daño de la explosión al jugador si está en el radio
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= impact_blast_radius:
			if player.has_method("take_damage"):
				player.take_damage(1, self)
				
	_enter_stunned()

func _play_wall_impact_squish(impact_dir: Vector2) -> void:
	if not sprite:
		return
		
	var squish_tw := create_tween()
	# Se aplasta en el eje de impacto y se ensancha en el perpendicular
	var nx = abs(impact_dir.x)
	var ny = abs(impact_dir.y)
	
	# Si choca más horizontalmente, se estrecha en X y se alarga en Y; viceversa en vertical
	var squish_scale = Vector2(
		_base_scale.x * lerp(1.4, 0.45, nx) * _current_flip_x,
		_base_scale.y * lerp(1.4, 0.45, ny)
	)
	
	squish_tw.tween_property(sprite, "scale", squish_scale, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	squish_tw.tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _spawn_bonk_text() -> void:
	var label := Label.new()
	label.text = "Bonk!"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.2, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.02, 1.0))
	label.add_theme_constant_override("outline_size", 8)
	label.pivot_offset = Vector2(40, 20)
	label.scale = Vector2(0.4, 0.4)
	label.global_position = global_position + Vector2(-40, -55)
	
	var parent_node = get_parent()
	if not parent_node:
		parent_node = self
	parent_node.add_child(label)
	
	var tw := label.create_tween()
	tw.parallel().tween_property(label, "scale", Vector2(1.35, 1.35), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "position:y", label.position.y - 45.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2(1.0, 1.0), 0.08)
	tw.tween_interval(0.3)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(label, "position:y", label.position.y - 65.0, 0.25)
	tw.tween_callback(label.queue_free)

func _enter_prepare() -> void:
	_current_state = State.PREPARE
	_state_timer = prepare_time
	_hit_player_during_charge = false
	_charge_run_time = 0.0
	_coin_spin_angle = 0.0
	
	# Calcular la dirección hacia el jugador de inmediato al entrar en preparación
	var player = _get_player()
	if player and is_instance_valid(player):
		var to_player = (player.global_position - global_position).normalized()
		if to_player != Vector2.ZERO:
			_charge_dir = to_player
			if _charge_dir.x > 0.05:
				_target_flip_x = -1.0
			elif _charge_dir.x < -0.05:
				_target_flip_x = 1.0
	
	queue_redraw() # Actualiza de inmediato la línea de puntería y limpia estrellas de aturdimiento
	
	if SoundManager:
		SoundManager.play_robot_reload(true)
	
	# Al prepararse para correr: da un salto agitándose
	if sprite:
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
		
		var prep_tw := create_tween()
		# Salto hacia arriba con anticipación (-22px)
		prep_tw.parallel().tween_property(sprite, "position:y", -22.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		prep_tw.parallel().tween_property(sprite, "scale", Vector2(_base_scale.x * 0.82 * _current_flip_x, _base_scale.y * 1.25), 0.22)
		
		# Agitarse enérgicamente en el aire (temblor / agitación)
		prep_tw.parallel().tween_property(sprite, "rotation", deg_to_rad(15.0), 0.08)
		prep_tw.tween_property(sprite, "rotation", deg_to_rad(-15.0), 0.08)
		prep_tw.tween_property(sprite, "rotation", deg_to_rad(10.0), 0.08)
		prep_tw.tween_property(sprite, "rotation", deg_to_rad(-10.0), 0.08)
		prep_tw.tween_property(sprite, "rotation", 0.0, 0.06)
		
		# Caída firme y aplaste preparatorio para salir disparado
		prep_tw.parallel().tween_property(sprite, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		prep_tw.parallel().tween_property(sprite, "scale", Vector2(_base_scale.x * 1.3 * _current_flip_x, _base_scale.y * 0.7), 0.16)
		prep_tw.tween_property(sprite, "scale", Vector2(_base_scale.x * _current_flip_x, _base_scale.y), 0.08)

func _enter_charging() -> void:
	_current_state = State.CHARGING
	_hit_player_during_charge = false
	_charge_run_time = 0.0
	_trail_timer = 0.0
	if SoundManager:
		SoundManager.play_enemy_attack()
	if sprite:
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2(_base_scale.x * _current_flip_x, _base_scale.y)
	queue_redraw()

func _enter_stunned() -> void:
	_current_state = State.STUNNED
	_state_timer = stun_duration # Se queda aturdido 2 segundos
	_coin_spin_angle = 0.0
	_trail_timer = 0.0
	queue_redraw()
	
	if sprite:
		sprite.modulate = Color(3.0, 2.0, 1.2, 1.0) # Flash de impacto
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.2)

func _spawn_charge_trail() -> void:
	if not sprite or not sprite.texture:
		return
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.texture_filter = sprite.texture_filter
	ghost.scale = sprite.scale
	ghost.rotation = sprite.rotation
	ghost.flip_h = sprite.flip_h
	ghost.global_position = sprite.global_position
	var trail_col = Color(1.0, 0.22, 0.1, 0.45) if not is_miniboss else Color(1.0, 0.4, 0.05, 0.55)
	ghost.modulate = trail_col
	ghost.z_index = 1
	ghost.z_as_relative = false
	var parent_node := get_parent()
	if parent_node:
		parent_node.add_child(ghost)
		var tw := ghost.create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ghost, "scale", ghost.scale * 0.88, 0.22)
		tw.tween_callback(ghost.queue_free)

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)

	if _current_state == State.PREPARE:
		# Línea de aviso de trayectoria de embestida apuntando exactamente al jugador
		var max_dist: float = 460.0 if is_miniboss else 380.0
		var line_start: Vector2 = _charge_dir * 18.0
		var line_end: Vector2 = _charge_dir * max_dist
		
		var prep_prog: float = clampf(1.0 - (_state_timer / maxf(0.01, prepare_time)), 0.0, 1.0)
		var alpha: float = lerpf(0.40, 0.90, prep_prog)
		
		# Halo / resplandor exterior suave de la línea de puntería
		draw_line(line_start, line_end, Color(1.0, 0.15, 0.15, alpha * 0.40), 6.0 if is_miniboss else 5.0)
		# Línea principal brillante
		draw_line(line_start, line_end, Color(1.0, 0.25, 0.20, alpha), 3.0 if is_miniboss else 2.2)
		# Círculo de impacto / puntería en el extremo
		var circle_rad: float = (12.0 if is_miniboss else 9.0) * (0.85 + prep_prog * 0.25)
		draw_circle(line_end, circle_rad, Color(1.0, 0.20, 0.15, alpha * 0.75))
	elif _current_state == State.CHARGING and _charge_dir != Vector2.ZERO:
		# Trail / cola aerodinámica de fuego y velocidad detrás del toro
		var back_dir: Vector2 = -_charge_dir.normalized()
		var perp: Vector2 = Vector2(-back_dir.y, back_dir.x)
		
		var hw: float = 22.0 if not is_miniboss else 32.0
		var base_dist: float = 8.0 if not is_miniboss else 12.0
		var tip_dist: float = 68.0 if not is_miniboss else 92.0
		var flutter: float = sin(_charge_run_time * 28.0) * 4.0
		var cur_tip_dist: float = tip_dist + flutter
		
		# 1. Resplandor exterior suave de la cola
		var glow_pts := PackedVector2Array([
			back_dir * (base_dist - 2.0) + perp * (hw * 1.35),
			back_dir * (cur_tip_dist + 16.0),
			back_dir * (base_dist - 2.0) - perp * (hw * 1.35)
		])
		draw_colored_polygon(glow_pts, Color(1.0, 0.25, 0.05, 0.25))
		
		# 2. Cola cónica geométrica principal (fuego carmesí)
		var main_pts := PackedVector2Array([
			back_dir * base_dist + perp * hw,
			back_dir * cur_tip_dist,
			back_dir * base_dist - perp * hw
		])
		draw_colored_polygon(main_pts, Color(0.85, 0.12, 0.12, 0.88))
		
		# 3. Núcleo interior ardiente (ámbar / dorado)
		var core_pts := PackedVector2Array([
			back_dir * (base_dist + 2.0) + perp * (hw * 0.55),
			back_dir * (cur_tip_dist * 0.65),
			back_dir * (base_dist + 2.0) - perp * (hw * 0.55)
		])
		draw_colored_polygon(core_pts, Color(1.0, 0.65, 0.15, 0.92))
		
		# 4. Espina de calor central (blanco/amarillo cálido)
		var heat_pts := PackedVector2Array([
			back_dir * (base_dist + 4.0) + perp * (hw * 0.22),
			back_dir * (cur_tip_dist * 0.35),
			back_dir * (base_dist + 4.0) - perp * (hw * 0.22)
		])
		draw_colored_polygon(heat_pts, Color(1.0, 0.96, 0.80, 0.98))
		
		# 5. Líneas aerodinámicas de velocidad laterales
		var line_col := Color(1.0, 0.45, 0.15, 0.45)
		draw_line(back_dir * (base_dist + 6.0) + perp * (hw * 1.15), back_dir * (cur_tip_dist * 0.75) + perp * (hw * 0.4), line_col, 2.5)
		draw_line(back_dir * (base_dist + 6.0) - perp * (hw * 1.15), back_dir * (cur_tip_dist * 0.75) - perp * (hw * 0.4), line_col, 2.5)
	elif _current_state == State.STUNNED:
		# Estrellitas de mareo flotantes sobre la cabeza durante el aturdimiento
		var head_offset_y: float = -42.0 if not is_miniboss else -64.0
		var orbit_rx: float = 28.0 if not is_miniboss else 42.0
		var orbit_ry: float = 8.0 if not is_miniboss else 12.0
		var star_base_size: float = 16.0 if not is_miniboss else 24.0
		for i in range(3):
			var a = _dizzy_angle + (i * (TAU / 3.0))
			var star_pos = Vector2(cos(a) * orbit_rx, head_offset_y + sin(a) * orbit_ry)
			var depth_scale: float = 1.0 + sin(a) * 0.25 # Efecto 3D de profundidad al orbitar
			var sz: float = star_base_size * depth_scale
			var star_rect := Rect2(star_pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz))
			draw_texture_rect(STAR_PARTICLE_TEX, star_rect, false, Color(1.0, 0.88, 0.25, 0.95))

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
