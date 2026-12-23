extends Area2D
class_name DungeonPlatform

enum PlatformType {
	TUBO_PAD = 0,
	MINA = 1,
	TESORO = 2,
	SLIME_PAD = 3
}

const PLATFORM_SIZE: float = 80.0
const HALF_SIZE: float = 40.0
const SLIME_SLOW_FACTOR: float = 0.50 # Reduce 50% la velocidad

@export var platform_type: PlatformType = PlatformType.TUBO_PAD
@export var room_number: int = 1

# Configuración de Tubo Pad / Turbo Pad (impulso de 4 tiles = 160px)
const TURBO_PUSH_DISTANCE: float = 160.0 # 4 tiles de recorrido exactos (4 * 40px)
var push_direction: Vector2 = Vector2.UP
var push_speed: float = 800.0 # Impulso con fuerza
var _active_boosts: Dictionary = {} # body -> remaining_distance: float
var _boost_cooldowns: Dictionary = {} # body -> timer: float

# Configuración de Mina
const RANGO_EXP_TEX: Texture2D = preload("res://sprites/particles/rango exp.png")
var _mine_aura_sprite: Sprite2D = null
var _mine_triggered: bool = false
var _mine_fuse_timer: float = 3.0
var _mine_pulse_timer: float = 0.0
var _mine_last_beep: int = -1
var _mine_blast_radius: float = 210.0

# Configuración de Tesoro
var _treasure_hold_timer: float = 0.0
const TREASURE_REQUIRED_TIME: float = 4.0 # 4 segundos para reclamar
const TREASURE_DECAY_RATE: float = 1.0 # Velocidad de vaciado progresivo al salir del pad
var _treasure_claimed: bool = false
var _treasure_coins_reward: int = 20

# Cuerpos superpuestos
var _overlapping_bodies: Array[Node2D] = []
var _is_player_on_pad: bool = false

# Tiempo de animación para efectos visuales procedurales
var _anim_time: float = 0.0
var _collision_shape: CollisionShape2D = null

# Hundimiento mecánico 2.5D (placa interna que baja al pisarla)
var _press_depth: float = 0.0
const MAX_PRESS_DEPTH: float = 3.5

# Sistema de micro-partículas procedurales (juice visual ultra optimizado)
var _particles: Array[Dictionary] = []
var _particle_spawn_timer: float = 0.0
const MAX_PARTICLES: int = 6

# Estilos cacheados para el halo cuadrado suavizado bajo la plataforma
var _glow_style_outer: StyleBoxFlat = null
var _glow_style_inner: StyleBoxFlat = null

const REDRAW_INTERVAL: float = 1.0 / 30.0
var _screen_notifier: VisibleOnScreenNotifier2D = null
var _redraw_accum: float = 0.0

func _ready() -> void:
	z_index = 0
	z_as_relative = true
	collision_layer = 0
	collision_mask = 34 # Detecta capa 2 (enemigos) y capa 32 (jugador)
	monitoring = true
	monitorable = false
	
	# Crear forma física de colisión si no existe
	_collision_shape = get_node_or_null("CollisionShape2D")
	if not _collision_shape:
		_collision_shape = CollisionShape2D.new()
		var rect_shape := RectangleShape2D.new()
		rect_shape.size = Vector2(PLATFORM_SIZE, PLATFORM_SIZE)
		_collision_shape.shape = rect_shape
		add_child(_collision_shape)
		
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	_screen_notifier = VisibleOnScreenNotifier2D.new()
	_screen_notifier.rect = Rect2(-90, -90, 180, 180)
	add_child(_screen_notifier)
	
	_calculate_treasure_reward()
	queue_redraw()

func setup_platform(type: PlatformType, p_room_number: int, p_push_dir: Vector2 = Vector2.UP) -> void:
	platform_type = type
	room_number = p_room_number
	push_direction = p_push_dir.normalized()
	_calculate_treasure_reward()
	queue_redraw()

func _calculate_treasure_reward() -> void:
	var bonus_steps: int = int(max(0, room_number - 1) / 6)
	_treasure_coins_reward = int(round(20.0 * (1.0 + float(bonus_steps) * 0.20)))

func _on_body_entered(body: Node2D) -> void:
	if not _overlapping_bodies.has(body):
		_overlapping_bodies.append(body)
	if body is Player:
		_is_player_on_pad = true
		# Sonido táctil mecánico de switch / losa de presión
		var sm = get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_sound"):
			sm.play_sound("click", randf_range(0.85, 0.95), -7.0)
		
	if platform_type == PlatformType.MINA and not _mine_triggered:
		# La mina solo se activa cuando la pisa el jugador
		if body is Player:
			_trigger_mine()
	elif platform_type == PlatformType.TUBO_PAD:
		if body is CharacterBody2D:
			_start_boost(body)

func _on_body_exited(body: Node2D) -> void:
	_overlapping_bodies.erase(body)
	if body is Player:
		_is_player_on_pad = false
	if _boost_cooldowns.has(body):
		_boost_cooldowns.erase(body)

func _physics_process(delta: float) -> void:
	_anim_time += delta
	
	# Limpieza de referencias inválidas
	var idx: int = _overlapping_bodies.size() - 1
	_is_player_on_pad = false
	while idx >= 0:
		var b = _overlapping_bodies[idx]
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			_overlapping_bodies.remove_at(idx)
		else:
			if b is Player:
				_is_player_on_pad = true
		idx -= 1
		
	# Actualización del hundimiento mecánico 2.5D
	var has_stepper: bool = _is_player_on_pad or (_overlapping_bodies.size() > 0)
	var target_depth: float = MAX_PRESS_DEPTH if has_stepper else 0.0
	_press_depth = move_toward(_press_depth, target_depth, delta * 24.0)

	# Partículas y dibujo: solo si la plataforma está en pantalla, y a 30 fps
	if _screen_notifier.is_on_screen():
		_redraw_accum += delta
		if _redraw_accum >= REDRAW_INTERVAL:
			_update_particles(_redraw_accum)
			_redraw_accum = 0.0
			queue_redraw()
		
	match platform_type:
		PlatformType.TUBO_PAD:
			_process_tubo_pad(delta)
		PlatformType.MINA:
			_process_mina(delta)
		PlatformType.TESORO:
			_process_tesoro(delta)
		PlatformType.SLIME_PAD:
			_process_slime_pad(delta)

# -------------------------------------------------------------
# 1. TUBO PAD / TURBO PAD (Empuje con fuerza recorriendo 4 tiles)
# -------------------------------------------------------------
func _start_boost(body: CharacterBody2D) -> void:
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return
	if _active_boosts.has(body):
		return
	if _boost_cooldowns.get(body, 0.0) > 0.0:
		return
		
	_active_boosts[body] = TURBO_PUSH_DISTANCE
	_boost_cooldowns[body] = 0.45
	
	# Efecto visual: ráfaga de aire/humo estilizada
	var smoke_burst_scene = load("res://scripts/effects/smoke_burst.gd")
	if smoke_burst_scene and smoke_burst_scene.has_method("create_burst"):
		smoke_burst_scene.create_burst(get_parent(), body.global_position, Color(0.2, 0.95, 0.75, 0.85), 0.65, 4)
		
	# Efecto de audio: zumbido de impulso de aire
	var sm = get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sound"):
		sm.play_sound("projectile_hit", 1.45, -3.0)
		
	# Sacudida leve si es el jugador
	if body is Player and body.has_method("apply_screen_shake"):
		body.apply_screen_shake(2.2, 0.12)

func _process_tubo_pad(delta: float) -> void:
	# Decrementar cooldowns de cuerpos
	var cd_keys = _boost_cooldowns.keys()
	for k in cd_keys:
		if not is_instance_valid(k) or k.is_queued_for_deletion():
			_boost_cooldowns.erase(k)
		else:
			_boost_cooldowns[k] -= delta
			if _boost_cooldowns[k] <= 0.0:
				_boost_cooldowns.erase(k)
				
	# Si un cuerpo en la plataforma aún no ha sido impulsado, iniciarlo
	for body in _overlapping_bodies:
		if is_instance_valid(body) and (body is CharacterBody2D):
			if not _active_boosts.has(body) and not _boost_cooldowns.has(body):
				_start_boost(body)
				
	# Desplazar a los cuerpos impulsados hasta completar los 4 tiles (160px)
	var boost_keys = _active_boosts.keys()
	for body in boost_keys:
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			_active_boosts.erase(body)
			continue
			
		var remaining_dist: float = float(_active_boosts[body])
		var step_dist: float = minf(push_speed * delta, remaining_dist)
		var motion: Vector2 = push_direction * step_dist
		var col = body.move_and_collide(motion)
		remaining_dist -= step_dist
		
		# Transferir velocidad inercial en la dirección del turbo pad
		if "velocity" in body:
			body.velocity = push_direction * (push_speed * 0.35)
			
		if col != null or remaining_dist <= 0.01:
			_active_boosts.erase(body)
		else:
			_active_boosts[body] = remaining_dist

# -------------------------------------------------------------
# 2. MINA (Cuenta regresiva de 3s y detonación)
# -------------------------------------------------------------
func _setup_mine_aura() -> void:
	if not _mine_aura_sprite:
		_mine_aura_sprite = Sprite2D.new()
		_mine_aura_sprite.name = "MineAuraSprite"
		_mine_aura_sprite.texture = RANGO_EXP_TEX
		_mine_aura_sprite.visible = false
		_mine_aura_sprite.z_index = -1
		var target_scale: float = _mine_blast_radius / 75.0
		_mine_aura_sprite.scale = Vector2(target_scale, target_scale)
		add_child(_mine_aura_sprite)
		move_child(_mine_aura_sprite, 0)

func _trigger_mine() -> void:
	_mine_triggered = true
	_mine_fuse_timer = 3.0
	_mine_pulse_timer = 0.0
	_mine_last_beep = 3
	_setup_mine_aura()
	if _mine_aura_sprite:
		_mine_aura_sprite.visible = true
	_play_beep_sfx(0)

func _process_mina(delta: float) -> void:
	if not _mine_triggered:
		return
		
	_mine_fuse_timer -= delta
	_mine_pulse_timer += delta
	
	if _mine_aura_sprite and is_instance_valid(_mine_aura_sprite):
		_mine_aura_sprite.visible = true
		var target_scale: float = _mine_blast_radius / 75.0
		_mine_aura_sprite.scale = Vector2(target_scale, target_scale)
		var pulse: float = (sin(_mine_pulse_timer * 16.0) + 1.0) * 0.5
		var brightness: float = lerpf(0.9, 1.55, pulse)
		var alpha: float = lerpf(0.45, 0.85, pulse)
		_mine_aura_sprite.modulate = Color(brightness * 1.15, brightness * 0.95, brightness * 0.20, alpha)
		
	# Pitidos y pulsos rítmicos cada segundo que pasa
	var current_sec: int = int(ceil(_mine_fuse_timer))
	if current_sec != _mine_last_beep and current_sec > 0:
		_mine_last_beep = current_sec
		_play_beep_sfx(3 - current_sec)
		
	if _mine_fuse_timer <= 0.0:
		_detonate_mine()

func _play_beep_sfx(pulse_idx: int) -> void:
	var sm = get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_fuse_beep"):
		sm.play_fuse_beep(pulse_idx)

func _detonate_mine() -> void:
	var explosion_effect_scene = load("res://scripts/effects/explosion_effect.gd")
	if explosion_effect_scene and explosion_effect_scene.has_method("create_explosion"):
		explosion_effect_scene.create_explosion(get_parent(), global_position, _mine_blast_radius / 75.0, true)
		
	# 1. Dañar al jugador si está en rango (1 de daño)
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		var p_dist = global_position.distance_to(player.global_position)
		if p_dist <= _mine_blast_radius:
			if player.has_method("take_damage"):
				player.take_damage(1, self)
		if player.has_method("apply_screen_shake") and p_dist <= 400.0:
			player.apply_screen_shake(3.8, 0.2)
			
	# 2. Dañar a todos los enemigos en rango (35% de vida máxima)
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node2D and not enemy.is_queued_for_deletion():
			if global_position.distance_to(enemy.global_position) <= _mine_blast_radius:
				var max_hp = enemy.get("max_health") if "max_health" in enemy else 10
				var dmg = max(1, int(ceil(float(max_hp) * 0.35)))
				if enemy.has_method("take_damage"):
					enemy.take_damage(dmg)
					
	queue_free()

# -------------------------------------------------------------
# 3. TESORO (Carga continua dentro de la plataforma)
# -------------------------------------------------------------
func _process_tesoro(delta: float) -> void:
	if _treasure_claimed:
		return
		
	if _is_player_on_pad:
		_treasure_hold_timer += delta
		if _treasure_hold_timer >= TREASURE_REQUIRED_TIME:
			_claim_treasure()
	else:
		if _treasure_hold_timer > 0.0:
			# Si sale de la plataforma, la barra se vacía progresivamente en lugar de reiniciarse instantáneamente
			_treasure_hold_timer = maxf(0.0, _treasure_hold_timer - delta * TREASURE_DECAY_RATE)

func _claim_treasure() -> void:
	_treasure_claimed = true
	var player = get_tree().get_first_node_in_group("player") as Player
	if player and is_instance_valid(player):
		var main_scene = get_tree().current_scene
		var is_hard: bool = (main_scene != null and main_scene.get("current_is_hard_mode") == true)
		var extra_gold = int(_treasure_coins_reward * 0.5) if is_hard else 0
		player.gold += (_treasure_coins_reward + extra_gold)
		player.gold_changed.emit(player.gold)
		
		# En Modo Difícil: otorga +2 Fichas de Poker adicionales al reclamar el tesoro
		if is_hard:
			player.add_chips(2)
			
		var sm = get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("play_pickup"):
			sm.play_pickup()
		elif sm and sm.has_method("play_coin_pickup"):
			sm.play_coin_pickup()
			
		var smoke_burst_scene = load("res://scripts/effects/smoke_burst.gd")
		if smoke_burst_scene and smoke_burst_scene.has_method("create_burst"):
			smoke_burst_scene.create_burst(get_parent(), global_position, Color(1.0, 0.85, 0.25, 0.95), 1.1, 5)
			
		var star_burst_scene = load("res://scripts/effects/star_burst.gd")
		if star_burst_scene and star_burst_scene.has_method("create_burst"):
			star_burst_scene.create_burst(get_parent(), global_position, Color("ffd43b"), 1.15, 5)
			
	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

# -------------------------------------------------------------
# 4. SLIME PAD (Reduce 20% de velocidad a jugador y enemigos)
# -------------------------------------------------------------
func _process_slime_pad(delta: float) -> void:
	for body in _overlapping_bodies:
		if is_instance_valid(body):
			if body is Player:
				body.apply_slow(SLIME_SLOW_FACTOR, 0.25)
			elif body is CharacterBody2D:
				if body.has_method("apply_slow"):
					body.apply_slow(SLIME_SLOW_FACTOR, 0.25)
				elif "move_speed" in body:
					body.move_and_collide(-body.velocity * (1.0 - SLIME_SLOW_FACTOR) * delta)
				else:
					body.velocity *= SLIME_SLOW_FACTOR

# -------------------------------------------------------------
# RENDERIZADO VISUAL PROCEDURAL (Estilo Papel / Abyss Adventure)
# -------------------------------------------------------------
func _draw() -> void:
	# 1. Halo / Resplandor de suelo (Underglow suave que baña las baldosas)
	_draw_underglow()
	
	var base_rect := Rect2(-HALF_SIZE, -HALF_SIZE, PLATFORM_SIZE, PLATFORM_SIZE)
	
	# 2. Plataforma con hundimiento físico 2.5D y detalles temáticos
	match platform_type:
		PlatformType.TUBO_PAD:
			_draw_tubo_pad(base_rect)
		PlatformType.MINA:
			_draw_mina(base_rect)
		PlatformType.TESORO:
			_draw_tesoro(base_rect)
		PlatformType.SLIME_PAD:
			_draw_slime_pad(base_rect)
			
	# 3. Micro-partículas procedimentales en vuelo libre
	_draw_particles()

## Dibuja un halo difuso cuadrado y suavizado bajo la plataforma que se ajusta a su forma
func _draw_underglow() -> void:
	var glow_col: Color
	var intensity: float = 1.0
	var glow_radius_mult: float = 1.0
	
	match platform_type:
		PlatformType.TUBO_PAD:
			glow_col = Color("20c997")
			intensity = 0.52 + sin(_anim_time * 4.0) * 0.14
			if _active_boosts.size() > 0 or _is_player_on_pad:
				intensity = 0.85
				glow_radius_mult = 1.25
		PlatformType.MINA:
			if _mine_triggered:
				glow_col = Color("ff3333")
				var pulse: float = (sin(_mine_pulse_timer * 16.0) + 1.0) * 0.5
				intensity = 0.65 + pulse * 0.35
				glow_radius_mult = 1.1 + pulse * 0.25
			else:
				glow_col = Color("fca311")
				intensity = 0.26 + sin(_anim_time * 2.5) * 0.08
				glow_radius_mult = 0.95
		PlatformType.TESORO:
			glow_col = Color("ffd43b")
			var progress: float = clampf(_treasure_hold_timer / TREASURE_REQUIRED_TIME, 0.0, 1.0)
			intensity = 0.30 + progress * 0.62
			glow_radius_mult = 0.90 + progress * 0.55
		PlatformType.SLIME_PAD:
			glow_col = Color(0.35, 0.85, 0.2)
			intensity = 0.35 + sin(_anim_time * 2.0) * 0.10
			glow_radius_mult = 1.0
			
	if not _glow_style_outer:
		_glow_style_outer = StyleBoxFlat.new()
		_glow_style_outer.draw_center = false
		_glow_style_outer.corner_detail = 8
		_glow_style_outer.corner_radius_top_left = 6
		_glow_style_outer.corner_radius_top_right = 6
		_glow_style_outer.corner_radius_bottom_left = 6
		_glow_style_outer.corner_radius_bottom_right = 6
		_glow_style_outer.shadow_offset = Vector2.ZERO
		
	if not _glow_style_inner:
		_glow_style_inner = StyleBoxFlat.new()
		_glow_style_inner.draw_center = false
		_glow_style_inner.corner_detail = 8
		_glow_style_inner.corner_radius_top_left = 4
		_glow_style_inner.corner_radius_top_right = 4
		_glow_style_inner.corner_radius_bottom_left = 4
		_glow_style_inner.corner_radius_bottom_right = 4
		_glow_style_inner.shadow_offset = Vector2.ZERO

	# Caja de referencia del pad cuadrado (80x80 px)
	var base_box := Rect2(-HALF_SIZE + 2.0, -HALF_SIZE + 2.0, PLATFORM_SIZE - 4.0, PLATFORM_SIZE - 4.0)

	# Capa 1: Halo exterior amplio, cuadrangular y con suave dispersión
	var outer_alpha: float = clampf(intensity * 0.32, 0.0, 1.0)
	_glow_style_outer.shadow_color = Color(glow_col.r, glow_col.g, glow_col.b, outer_alpha)
	_glow_style_outer.shadow_size = int(round(26.0 * glow_radius_mult))
	draw_style_box(_glow_style_outer, base_box)
	
	# Capa 2: Halo interior más concentrado y cercano a los bordes rectos del pad
	var inner_alpha: float = clampf(intensity * 0.55, 0.0, 1.0)
	_glow_style_inner.shadow_color = Color(glow_col.r, glow_col.g, glow_col.b, inner_alpha)
	_glow_style_inner.shadow_size = int(round(12.0 * glow_radius_mult))
	draw_style_box(_glow_style_inner, base_box)

## Sombra y bisel 2.5D que simulan el hundimiento de la losa dentro del marco
func _draw_cavity_shadow(inner_rect: Rect2) -> void:
	if _press_depth > 0.4:
		var shadow_h: float = _press_depth + 1.0
		var shadow_rect := Rect2(inner_rect.position.x, inner_rect.position.y - _press_depth, inner_rect.size.x, shadow_h)
		draw_rect(shadow_rect, Color(0.0, 0.0, 0.0, clampf(_press_depth / MAX_PRESS_DEPTH, 0.0, 1.0) * 0.55), true)
		draw_line(
			Vector2(inner_rect.position.x, inner_rect.end.y),
			Vector2(inner_rect.end.x, inner_rect.end.y),
			Color(1.0, 1.0, 1.0, 0.14),
			1.5
		)

func _draw_tubo_pad(base_rect: Rect2) -> void:
	# Marco metálico exterior (fijo en suelo)
	draw_rect(base_rect, Color("22262e"), true)
	draw_rect(base_rect, Color("495057"), false, 3.0)
	
	# Placas interiores con hundimiento 2.5D
	var plate_offset := Vector2(0.0, _press_depth)
	var inner_rect := base_rect.grow(-4.0)
	inner_rect.position += plate_offset
	
	_draw_cavity_shadow(inner_rect)
	draw_rect(inner_rect, Color("16191f"), true)
	
	# Remaches en las 4 esquinas de la placa hundible
	var rivet_color := Color("868e96")
	draw_circle(Vector2(-32, -32) + plate_offset, 2.5, rivet_color)
	draw_circle(Vector2(32, -32) + plate_offset, 2.5, rivet_color)
	draw_circle(Vector2(32, 32) + plate_offset, 2.5, rivet_color)
	draw_circle(Vector2(-32, 32) + plate_offset, 2.5, rivet_color)
	
	# Rieles de guía en los lados laterales al empuje
	var perp_dir := Vector2(-push_direction.y, push_direction.x).abs()
	var rail_col := Color("20c997").lerp(Color.WHITE, 0.25 if _is_player_on_pad else 0.0)
	if perp_dir.x > 0.5:
		draw_line(Vector2(-34, -36) + plate_offset, Vector2(-34, 36) + plate_offset, rail_col, 3.0)
		draw_line(Vector2(34, -36) + plate_offset, Vector2(34, 36) + plate_offset, rail_col, 3.0)
	else:
		draw_line(Vector2(-36, -34) + plate_offset, Vector2(36, -34) + plate_offset, rail_col, 3.0)
		draw_line(Vector2(-36, 34) + plate_offset, Vector2(36, 34) + plate_offset, rail_col, 3.0)
		
	# 3 Flechas / Chevrons animados apuntando en push_direction
	var scroll: float = fmod(_anim_time * 2.5, 1.0)
	var forward_perp := Vector2(-push_direction.y, push_direction.x)
	var arrow_offsets := [-18.0, 0.0, 18.0]
	for idx in range(arrow_offsets.size()):
		var base_dist: float = arrow_offsets[idx] + scroll * 18.0
		if base_dist > 26.0:
			base_dist -= 54.0
		var pt_center := push_direction * base_dist + plate_offset
		var pt_left := pt_center - push_direction * 8.0 + forward_perp * 14.0
		var pt_right := pt_center - push_direction * 8.0 - forward_perp * 14.0
		var alpha: float = clampf(1.0 - (absf(base_dist) / 30.0), 0.25, 1.0)
		var arrow_col := Color(0.2, 0.95, 0.75, alpha)
		if _is_player_on_pad or _active_boosts.size() > 0:
			arrow_col = Color(0.6, 1.0, 0.9, alpha)
		draw_line(pt_left, pt_center, arrow_col, 4.0)
		draw_line(pt_right, pt_center, arrow_col, 4.0)

func _draw_mina(base_rect: Rect2) -> void:
	# Marco metálico pesado de mina (fijo en suelo)
	draw_rect(base_rect, Color("2b2d42"), true)
	draw_rect(base_rect, Color("fca311"), false, 4.0)
	
	var plate_offset := Vector2(0.0, _press_depth)
	var inner_rect := base_rect.grow(-5.0)
	inner_rect.position += plate_offset
	
	_draw_cavity_shadow(inner_rect)
	draw_rect(inner_rect, Color("1b1c24"), true)
	
	# Placa central de presión hundible
	var plate_size := 44.0
	var plate_rect := Rect2(-plate_size * 0.5, -plate_size * 0.5 + _press_depth, plate_size, plate_size)
	draw_rect(plate_rect, Color("343a40"), true)
	draw_rect(plate_rect, Color("495057"), false, 2.0)
	
	# Sensor de detonación en el centro
	var center_pos := Vector2(0.0, _press_depth)
	if _mine_triggered:
		var pulse: float = (sin(_mine_pulse_timer * 16.0) + 1.0) * 0.5
		var flash_col := Color(1.0, 0.2 + pulse * 0.3, 0.15, 0.95)
		draw_circle(center_pos, 15.0 + pulse * 3.0, flash_col)
		draw_circle(center_pos, 8.0, Color.WHITE)
		
		# Texto digital de cuenta regresiva
		var sec_str: String = "%.1f" % maxf(0.0, _mine_fuse_timer)
		draw_string(ThemeDB.fallback_font, Vector2(-16.0, -26.0) + plate_offset, sec_str, HORIZONTAL_ALIGNMENT_CENTER, 32.0, 16, Color(1.0, 0.4, 0.3, 1.0))
	else:
		# Sensor en espera (amarillo/naranja pulsante sutil)
		var t_sec := float(Time.get_ticks_msec()) * 0.003
		var pulse := (sin(t_sec) + 1.0) * 0.5
		draw_circle(center_pos, 13.0, Color(1.0, 0.6 + pulse * 0.2, 0.1, 0.9))
		draw_circle(center_pos, 6.0, Color("fff3bf"))
		draw_arc(center_pos, 18.0, 0.0, TAU, 24, Color(1.0, 0.7, 0.2, 0.6), 2.0)

func _draw_tesoro(base_rect: Rect2) -> void:
	# Losa de piedra tallada antigua con oro
	draw_rect(base_rect, Color("2d261e"), true)
	
	var plate_offset := Vector2(0.0, _press_depth)
	var inner_rect := base_rect.grow(-4.0)
	inner_rect.position += plate_offset
	
	_draw_cavity_shadow(inner_rect)
	draw_rect(inner_rect, Color("1a1714"), true)
	
	# Muescas sutiles de nivel de carga (25%, 50%, 75%)
	for tick in [0.25, 0.50, 0.75]:
		var ty: float = inner_rect.position.y + inner_rect.size.y * (1.0 - tick)
		draw_line(Vector2(inner_rect.position.x + 2.0, ty), Vector2(inner_rect.position.x + 8.0, ty), Color(0.35, 0.28, 0.15, 0.45), 1.5)
		draw_line(Vector2(inner_rect.end.x - 8.0, ty), Vector2(inner_rect.end.x - 2.0, ty), Color(0.35, 0.28, 0.15, 0.45), 1.5)
	
	# Sigilo de moneda central tallado en la losa base
	var base_sigil_col := Color(0.35, 0.28, 0.15, 0.5)
	draw_arc(Vector2.ZERO + plate_offset, 15.0, 0.0, TAU, 32, base_sigil_col, 2.0)
	draw_circle(Vector2.ZERO + plate_offset, 5.0, base_sigil_col)
	
	# Barra de carga integrada: oleaje líquido de oro fundido
	var progress: float = clampf(_treasure_hold_timer / TREASURE_REQUIRED_TIME, 0.0, 1.0)
	if progress > 0.001:
		var fill_h: float = inner_rect.size.y * progress
		var fill_y: float = inner_rect.position.y + inner_rect.size.y - fill_h
		
		var wave_amp: float = (2.4 if _is_player_on_pad else 1.2) * sin(progress * PI)
		var wave_steps: int = 16
		var step_w: float = inner_rect.size.x / float(wave_steps)
		
		var poly_pts: PackedVector2Array = []
		var crest_pts: PackedVector2Array = []
		
		# Punto inferior izquierdo
		poly_pts.append(Vector2(inner_rect.position.x, inner_rect.end.y))
		
		# Cresta ondulada de izquierda a derecha
		for s in range(wave_steps + 1):
			var px: float = inner_rect.position.x + float(s) * step_w
			var wave_val: float = sin(px * 0.18 + _anim_time * 6.5) * 0.75 + cos(px * 0.36 - _anim_time * 4.2) * 0.25
			var py: float = clampf(fill_y + wave_val * wave_amp, inner_rect.position.y, inner_rect.end.y)
			var pt := Vector2(px, py)
			poly_pts.append(pt)
			crest_pts.append(pt)
			
		# Punto inferior derecho
		poly_pts.append(Vector2(inner_rect.end.x, inner_rect.end.y))
		
		# Relleno de oro líquido
		var fill_col := Color("ffd43b") if _is_player_on_pad else Color("ff922b")
		draw_colored_polygon(poly_pts, fill_col)
		
		# Línea de cresta luminosa
		if crest_pts.size() >= 2:
			var crest_col := Color("fff9db") if _is_player_on_pad else Color("ffe8cc")
			draw_polyline(crest_pts, crest_col, 2.5)
			
		# Si el nivel amarillo ya cubrió el centro, resaltar el sigilo de la moneda en oro brillante
		if progress >= 0.5:
			var active_sigil_col := Color(0.55, 0.38, 0.05, 0.85)
			draw_arc(Vector2.ZERO + plate_offset, 15.0, 0.0, TAU, 32, active_sigil_col, 2.0)
			draw_circle(Vector2.ZERO + plate_offset, 5.0, active_sigil_col)
	
	# Marco dorado exterior (se ilumina a medida que se llena)
	var border_col := Color("d4af37").lerp(Color("ffe066"), progress * 0.7)
	draw_rect(base_rect, border_col, false, 3.5)
	
	# Gemas de ámbar en las 4 esquinas
	var gem_color := Color("ffd43b").lerp(Color.WHITE, progress * 0.4)
	draw_circle(Vector2(-32, -32) + plate_offset, 3.5, gem_color)
	draw_circle(Vector2(32, -32) + plate_offset, 3.5, gem_color)
	draw_circle(Vector2(32, 32) + plate_offset, 3.5, gem_color)
	draw_circle(Vector2(-32, 32) + plate_offset, 3.5, gem_color)
	
	# Etiqueta de recompensa de oro sobre la plataforma (con sutil flotación)
	var bob: float = sin(_anim_time * 3.0) * 1.5
	var reward_text := "+%d" % _treasure_coins_reward
	draw_string(ThemeDB.fallback_font, Vector2(-20.0, -45.0 + bob), reward_text, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 14, Color("ffe066"))
	if _is_player_on_pad:
		var time_str := "%.1fs" % maxf(0.0, TREASURE_REQUIRED_TIME - _treasure_hold_timer)
		draw_string(ThemeDB.fallback_font, Vector2(-20.0, 46.0), time_str, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 13, Color("51cf66"))
	elif _treasure_hold_timer > 0.05:
		var time_str := "%.1fs" % maxf(0.0, TREASURE_REQUIRED_TIME - _treasure_hold_timer)
		draw_string(ThemeDB.fallback_font, Vector2(-20.0, 46.0), time_str, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 13, Color("ffa94d"))

func _draw_slime_pad(base_rect: Rect2) -> void:
	# Borde de piedra musgosa (fijo en suelo)
	draw_rect(base_rect, Color("1d2b1a"), true)
	draw_rect(base_rect, Color("3b5335"), false, 3.0)
	
	var plate_offset := Vector2(0.0, _press_depth)
	var inner_rect := base_rect.grow(-4.0)
	inner_rect.position += plate_offset
	
	_draw_cavity_shadow(inner_rect)
	draw_rect(inner_rect, Color("121f10"), true)
	
	# Masa de lodo viscoso verde tóxico
	var slime_rect := inner_rect.grow(-2.0)
	draw_rect(slime_rect, Color(0.22, 0.62, 0.16, 0.88), true)
	
	# Mancha interior más clara y brillante
	var core_rect := inner_rect.grow(-10.0)
	draw_rect(core_rect, Color(0.38, 0.82, 0.22, 0.92), true)
	
	# Burbujas flotantes animadas
	var t := _anim_time * 3.5
	var b1_offset := Vector2(sin(t * 0.8) * 2.0, cos(t * 0.8) * 2.0) + plate_offset
	var b2_offset := Vector2(cos(t * 1.1) * 2.5, sin(t * 1.1) * 2.5) + plate_offset
	var b3_offset := Vector2(sin(t * 0.9 + 1.0) * 1.8, -cos(t * 0.9) * 1.8) + plate_offset
	
	draw_circle(Vector2(-18, -14) + b1_offset, 6.0, Color(0.6, 0.95, 0.35, 0.85))
	draw_circle(Vector2(-19, -16) + b1_offset, 2.0, Color.WHITE)
	
	draw_circle(Vector2(16, 12) + b2_offset, 7.5, Color(0.6, 0.95, 0.35, 0.85))
	draw_circle(Vector2(14, 10) + b2_offset, 2.5, Color.WHITE)
	
	draw_circle(Vector2(-8, 16) + b3_offset, 5.0, Color(0.6, 0.95, 0.35, 0.85))
	draw_circle(Vector2(14, -18) + plate_offset, 4.5, Color(0.55, 0.9, 0.3, 0.8))

# -------------------------------------------------------------
# SISTEMA DE MICRO-PARTÍCULAS PROCEDURALES
# -------------------------------------------------------------
func _update_particles(delta: float) -> void:
	_particle_spawn_timer += delta
	
	# 1. Actualizar y depurar partículas vivas
	var idx: int = _particles.size() - 1
	while idx >= 0:
		var p: Dictionary = _particles[idx]
		p["life"] -= delta
		if p["life"] <= 0.0:
			_particles.remove_at(idx)
		else:
			p["pos"] += p["vel"] * delta
			match p.get("type", 0):
				0: # Sparkle dorado (oscilación suave)
					p["pos"].x += sin(_anim_time * 8.0 + float(idx)) * 12.0 * delta
					p["vel"].y *= 0.96
				1: # Chispa de mina (gravedad)
					p["vel"].y += 160.0 * delta
					p["vel"].x *= 0.97
				2: # Estela de viento
					p["vel"] *= 0.95
				3: # Burbuja de slime (flotación leve)
					p["pos"].y -= 5.0 * delta
					p["pos"].x += sin(_anim_time * 4.0 + float(idx)) * 4.0 * delta
		idx -= 1
		
	# 2. Emisión periódica controlada por plataforma
	if _particles.size() >= MAX_PARTICLES:
		return
		
	match platform_type:
		PlatformType.TUBO_PAD:
			_emit_tubo_particles()
		PlatformType.MINA:
			_emit_mina_particles()
		PlatformType.TESORO:
			_emit_tesoro_particles()
		PlatformType.SLIME_PAD:
			_emit_slime_particles()

func _emit_tubo_particles() -> void:
	var interval: float = 0.12 if _active_boosts.size() > 0 else 0.24
	if _particle_spawn_timer >= interval:
		_particle_spawn_timer = 0.0
		var perp_dir := Vector2(-push_direction.y, push_direction.x)
		var spawn_pos := -push_direction * 24.0 + perp_dir * randf_range(-22.0, 22.0)
		_particles.append({
			"pos": spawn_pos,
			"vel": push_direction * randf_range(130.0, 220.0),
			"life": randf_range(0.25, 0.45),
			"max_life": 0.45,
			"color": Color(0.2, 0.95, 0.75, 0.8),
			"size": randf_range(2.0, 3.5),
			"type": 2
		})

func _emit_mina_particles() -> void:
	if _mine_triggered:
		if _particle_spawn_timer >= 0.10:
			_particle_spawn_timer = 0.0
			var center := Vector2(0.0, _press_depth)
			_particles.append({
				"pos": center + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)),
				"vel": Vector2(randf_range(-60.0, 60.0), randf_range(-90.0, -20.0)),
				"life": randf_range(0.2, 0.4),
				"max_life": 0.4,
				"color": Color("ffd43b") if randf() > 0.4 else Color("ff4949"),
				"size": randf_range(2.0, 3.5),
				"type": 1
			})
	else:
		if _particle_spawn_timer >= 0.9:
			_particle_spawn_timer = 0.0
			_particles.append({
				"pos": Vector2(0.0, _press_depth),
				"vel": Vector2(randf_range(-6.0, 6.0), randf_range(-10.0, -2.0)),
				"life": 0.5,
				"max_life": 0.5,
				"color": Color(1.0, 0.65, 0.2, 0.6),
				"size": 2.5,
				"type": 0
			})

func _emit_tesoro_particles() -> void:
	var progress: float = clampf(_treasure_hold_timer / TREASURE_REQUIRED_TIME, 0.0, 1.0)
	if _is_player_on_pad:
		if _particle_spawn_timer >= 0.18:
			_particle_spawn_timer = 0.0
			var fill_h: float = (PLATFORM_SIZE - 8.0) * progress
			var fill_y: float = (HALF_SIZE - 4.0) - fill_h + _press_depth
			var px: float = randf_range(-26.0, 26.0)
			_particles.append({
				"pos": Vector2(px, fill_y + randf_range(-2.0, 3.0)),
				"vel": Vector2(randf_range(-12.0, 12.0), randf_range(-35.0, -65.0)),
				"life": randf_range(0.4, 0.75),
				"max_life": 0.75,
				"color": Color("ffd43b") if randf() > 0.3 else Color("fff9db"),
				"size": randf_range(2.8, 4.8),
				"type": 0
			})
	elif _treasure_hold_timer > 0.05:
		if _particle_spawn_timer >= 0.30:
			_particle_spawn_timer = 0.0
			var fill_h: float = (PLATFORM_SIZE - 8.0) * progress
			var fill_y: float = (HALF_SIZE - 4.0) - fill_h + _press_depth
			_particles.append({
				"pos": Vector2(randf_range(-24.0, 24.0), fill_y),
				"vel": Vector2(randf_range(-8.0, 8.0), randf_range(-15.0, -30.0)),
				"life": 0.4,
				"max_life": 0.4,
				"color": Color("ff922b"),
				"size": 2.5,
				"type": 0
			})

func _emit_slime_particles() -> void:
	if _particle_spawn_timer >= 0.38:
		_particle_spawn_timer = 0.0
		_particles.append({
			"pos": Vector2(randf_range(-22.0, 22.0), randf_range(-22.0, 22.0)) + Vector2(0.0, _press_depth),
			"vel": Vector2(randf_range(-4.0, 4.0), -6.0),
			"life": randf_range(0.5, 0.85),
			"max_life": 0.85,
			"color": Color(0.6, 0.95, 0.35, 0.75),
			"size": randf_range(3.0, 5.5),
			"type": 3
		})

func _draw_particles() -> void:
	for p in _particles:
		var life_ratio: float = clampf(p["life"] / p["max_life"], 0.0, 1.0)
		var col: Color = p["color"]
		col.a *= life_ratio
		var pos: Vector2 = p["pos"]
		var sz: float = p["size"] * (0.35 + 0.65 * life_ratio)
		
		match p.get("type", 0):
			0: # Sparkle dorado (cruz / estrella de 4 puntas con centro brillante)
				var arm: float = sz * 1.5
				draw_line(pos - Vector2(arm, 0.0), pos + Vector2(arm, 0.0), col, 1.4)
				draw_line(pos - Vector2(0.0, arm), pos + Vector2(0.0, arm), col, 1.4)
				draw_circle(pos, sz * 0.45, Color(1.0, 1.0, 1.0, col.a * 0.95))
			1: # Chispa de mina
				draw_circle(pos, sz * 0.8, col)
				draw_circle(pos, sz * 0.4, Color(1.0, 1.0, 0.8, col.a))
			2: # Ráfaga de viento de turbo pad
				var streak_len: float = 14.0 * (0.6 + 0.4 * life_ratio)
				draw_line(pos - push_direction * streak_len, pos, col, 2.0)
			3: # Burbuja de slime (borde verde + reflejo blanco)
				draw_circle(pos, sz, col)
				draw_circle(pos + Vector2(-sz * 0.3, -sz * 0.3), sz * 0.3, Color(1.0, 1.0, 1.0, col.a * 0.85))
