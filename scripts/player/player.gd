extends CharacterBody2D
class_name Player

signal health_changed(current: int, max_val: int)
signal shields_changed(current: int)
signal gold_changed(total_gold: int)
signal chips_changed(total_chips: int)
signal tickets_changed(total_tickets: int)
signal black_chips_changed(total_black_chips: int)
signal player_died(killer: Node2D, killer_pos: Vector2)
signal streak_changed(kills: int)
signal streak_broken(kills: int)
signal combo_unlocked(combo_id: String)

const MAX_HEALTH_LIMIT: int = 10
const MAX_SHIELDS_LIMIT: int = 10
const COIN_TEXTURE: Texture2D = preload("res://sprites/ui/Coin.png")
const GLITTER_PARTICLE_TEX: Texture2D = preload("res://sprites/particles/glitter.png")

@export var max_health: int = 3
var current_health: int = 3
var shields: int = 0
var gold: int = 0
var chips: int = 0
var tickets: int = 0
var black_chips: int = 0
var invulnerable_timer: float = 0.0
var is_dead: bool = false
var interaction_cooldown: float = 0.0
var is_room_transitioning: bool = false
var controls_enabled: bool = true
var is_in_safe_zone: bool = false

var is_pact_active: bool = false
var pact_kills_count: int = 0
var _unpacted_max_health: int = 3

# Dash: impulso corto con invulnerabilidad breve
const DASH_SPEED: float = 1180.0
const DASH_TIME: float = 0.16
const DASH_INVULNERABLE: float = 0.28
const DASH_COOLDOWN: float = 1.6
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var _dash_invuln_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.ZERO
var _dash_ghost_timer: float = 0.0
var _dash_hits: Array[Node2D] = []

# Racha de bajas y combos de cartas
var streak: int = 0
var active_combos: Array[String] = []
var _streak_aura: StreakAura = null
var _burst_shots: int = 0
var _blood_kills: int = 0

func set_pact_active(active: bool) -> void:
	if is_pact_active == active:
		return
	is_pact_active = active
	if is_pact_active:
		_unpacted_max_health = max(3, max_health)
		max_health = 1
		current_health = 1
		health_changed.emit(current_health, max_health)
	else:
		max_health = max(3, _unpacted_max_health)
		current_health = max_health
		health_changed.emit(current_health, max_health)

func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO
		external_input_vector = Vector2.ZERO
	else:
		var cam: Camera2D = get_node_or_null("Camera2D")
		if cam and not cam.top_level:
			_cam_aim_offset = cam.position

func can_interact() -> bool:
	return not is_dead and controls_enabled and interaction_cooldown <= 0.0 and not is_room_transitioning

func can_take_damage() -> bool:
	if is_in_safe_zone:
		return false
	return not is_dead and invulnerable_timer <= 0.0 and _dash_invuln_timer <= 0.0 and not is_room_transitioning and is_physics_processing()

func set_room_transition_grace_period(duration: float = 1.5) -> void:
	invulnerable_timer = max(invulnerable_timer, duration)
	interaction_cooldown = max(interaction_cooldown, duration)
	is_room_transitioning = true
	velocity = Vector2.ZERO
	external_input_vector = Vector2.ZERO
	if has_method("reset_physics_interpolation"):
		reset_physics_interpolation()
	if _footstep_dust and is_instance_valid(_footstep_dust):
		_footstep_dust.emitting = false
		_footstep_dust.restart()
		if _footstep_dust.has_method("reset_physics_interpolation"):
			_footstep_dust.reset_physics_interpolation()
	if _buff_glitter_particles and is_instance_valid(_buff_glitter_particles):
		_buff_glitter_particles.restart()
		if _buff_glitter_particles.has_method("reset_physics_interpolation"):
			_buff_glitter_particles.reset_physics_interpolation()
	if is_instance_valid(drone_instance):
		drone_instance.global_position = global_position + Vector2(-52.0 * _target_flip_x, -32.0)
	if is_instance_valid(_stela_trail):
		_stela_trail_points.clear()
		_stela_trail.clear_points()

# Modificadores de Cartas Comodín
var attack_damage: int = 1
var bonus_projectiles: int = 0
var perforadora_stacks: int = 0
var rebote_stacks: int = 0
var ligera_stacks: int = 0
var base_attack_cooldown: float = 0.75
var attack_speed_multiplier: float = 1.0
var evasiva_chance: float = 0.0
var vampiresa_chance: float = 0.0
var vampiresa_cooldown_timer: float = 0.0
var codiciosa_stacks: int = 0
var codiciosa_kills: int = 0
var codiciosa_chance: float = 0.0
var codiciosa_gold_earned_in_room: int = 0
var suertuda_chance: float = 0.0
var cuidadosa_stacks: int = 0
var sabia_stacks: int = 0
var asustadiza_stacks: int = 0
var impoluta_stacks: int = 0
var impoluta_timer: float = 0.0
var impoluta_wave_radius: float = 0.0
var impoluta_wave_alpha: float = 0.0
var radioactiva_stacks: int = 0
var radioactiva_timer: float = 0.0
var radioactiva_pulse_anim: float = 0.0
var caotica_stacks: int = 0
var caotica_respawn_timer: float = 0.0
var defensiva_stacks: int = 0
var magnetica_stacks: int = 0

var active_orbs: Array[OrbitingOrb] = []
var orb_scene = preload("res://scenes/combat/orbiting_orb.tscn")
var projectile_scene = preload("res://scenes/combat/player_projectile.tscn")
var last_facing_dir: Vector2 = Vector2.UP

@export_group("Física de Movimiento")
@export var base_move_speed: float = 340.0
@export var move_speed: float = 340.0
@export var move_acceleration: float = 15.0 # Suavizado al acelerar o cambiar de dirección
@export var move_friction: float = 10.5     # Inercia de frenado sutil estilo patinaje

var slow_timer: float = 0.0
var slow_factor: float = 1.0

# Bufos Recogibles
var midas_buff_timer: float = 0.0
var aceleron_buff_timer: float = 0.0
var time_stop_buff_timer: float = 0.0
var vida_buff_timer: float = 0.0
var escudo_buff_timer: float = 0.0
var _trail_timer: float = 0.0
var _base_hitbox_radius: float = 24.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var external_input_vector: Vector2 = Vector2.ZERO
var attack_timer: float = 0.0
@export var attack_range: float = 620.0
@export var attack_cooldown: float = 0.75

# Captura directa por eventos del teclado para latencia cero
var _key_up: bool = false
var _key_down: bool = false
var _key_left: bool = false
var _key_right: bool = false

# Animación procedural basada en Transform (flotación muñeco + volteo papel)
var _walk_anim_timer: float = 0.0
var _idle_anim_timer: float = 0.0
var _current_bob_y: float = 0.0
var _target_flip_x: float = 1.0
var _current_flip_x: float = 1.0
var _recoil_scale: Vector2 = Vector2.ONE
var _base_sprite_scale: float = 0.1066667
var current_skin_id: String = "spr_player_00"
var equipped_drone: String = "drone_none"
var equipped_stela: String = "stela_none"
var equipped_projectile: String = "proj_default"
var drone_instance: Node2D = null
var _stela_trail: Line2D = null
var _stela_trail_points: Array[Vector2] = []
var _stela_sparkle_timer: float = 0.0

# Cámara dinámica según apuntado
var _cam_aim_offset: Vector2 = Vector2.ZERO
const MAX_CAM_AIM_OFFSET: float = 55.0
const CAM_AIM_LERP_SPEED: float = 12.0

# Partículas de polvo al caminar
var _footstep_dust: CPUParticles2D = null

# Partículas de brillos al estar bajo efectos de potenciadores recogibles
var _buff_glitter_particles: CPUParticles2D = null

# Estado de resplandor exterior según bufos activos
var _current_glow_buff: String = ""

func apply_slow(factor: float = 0.5, duration: float = 0.25) -> void:
	slow_factor = min(slow_factor, factor)
	slow_timer = max(slow_timer, duration)

func _ready() -> void:
	Input.use_accumulated_input = false
	var cam: Camera2D = get_node_or_null("Camera2D")
	if cam:
		cam.position_smoothing_enabled = false
		cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	z_index = 2
	z_as_relative = false
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("player")
	if sprite:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if sprite.texture:
			var tex_width: float = float(sprite.texture.get_width())
			if tex_width > 0.0:
				# Tamaño visual agrandado a 96px de alto (hitbox de radio 24px se mantiene intacta)
				_base_sprite_scale = 96.0 / tex_width
				sprite.scale = Vector2(-_base_sprite_scale, _base_sprite_scale)
				
	_setup_footstep_dust()
	_setup_buff_glitter_particles()
	_streak_aura = StreakAura.new()
	_streak_aura.name = "StreakAura"
	add_child(_streak_aura)
	streak_changed.connect(_streak_aura.set_streak)
	current_health = max_health
	shields = 0
	gold = 0
	chips = 0
	health_changed.emit(current_health, max_health)
	shields_changed.emit(shields)
	gold_changed.emit(gold)
	chips_changed.emit(chips)

## Cambia y aplica el aspecto visual del personaje
func set_skin(skin_id: String) -> void:
	current_skin_id = skin_id
	var tex = SkinManager.get_skin_texture(skin_id)
	if tex and sprite:
		sprite.texture = tex
		var tex_width: float = float(tex.get_width())
		if tex_width > 0.0:
			_base_sprite_scale = 96.0 / tex_width
			sprite.scale = Vector2(-_current_flip_x * _base_sprite_scale * _recoil_scale.x, _base_sprite_scale * _recoil_scale.y)

func set_drone(drone_id: String) -> void:
	equipped_drone = drone_id
	if is_instance_valid(drone_instance):
		drone_instance.queue_free()
		drone_instance = null
		
	if drone_id == "drone_mini_shooter":
		drone_instance = DroneCompanion.new()
		drone_instance.name = "DroneCompanion"
		if get_parent():
			get_parent().add_child(drone_instance)
		else:
			add_child(drone_instance)
		drone_instance.set_player(self)
	elif drone_id == "drone_mini_bull":
		drone_instance = BullCompanion.new()
		drone_instance.name = "BullCompanion"
		if get_parent():
			get_parent().add_child(drone_instance)
		else:
			add_child(drone_instance)
		drone_instance.set_player(self)
	elif drone_id == "drone_mini_mage":
		drone_instance = MageCompanion.new()
		drone_instance.name = "MageCompanion"
		if get_parent():
			get_parent().add_child(drone_instance)
		else:
			add_child(drone_instance)
		drone_instance.set_player(self)
	elif drone_id == "drone_mini_gunner":
		drone_instance = GunnerCompanion.new()
		drone_instance.name = "GunnerCompanion"
		if get_parent():
			get_parent().add_child(drone_instance)
		else:
			add_child(drone_instance)
		drone_instance.set_player(self)
	elif drone_id == "drone_mini_freezer":
		drone_instance = FreezerCompanion.new()
		drone_instance.name = "FreezerCompanion"
		if get_parent():
			get_parent().add_child(drone_instance)
		else:
			add_child(drone_instance)
		drone_instance.set_player(self)
	elif drone_id == "drone_mini_explosive":
		drone_instance = ExplosiveCompanion.new()
		drone_instance.name = "ExplosiveCompanion"
		if get_parent():
			get_parent().add_child(drone_instance)
		else:
			add_child(drone_instance)
		drone_instance.set_player(self)

func set_stela(stela_id: String) -> void:
	equipped_stela = stela_id
	if stela_id != "stela_none":
		_setup_stela_trail()
		_apply_stela_style()
	elif is_instance_valid(_stela_trail):
		_stela_trail.clear_points()
		_stela_trail_points.clear()
		_stela_trail.visible = false

func set_projectile_variant(proj_id: String) -> void:
	equipped_projectile = proj_id

func _setup_stela_trail() -> void:
	if is_instance_valid(_stela_trail) or (GameSettings and GameSettings.is_performance_mode()):
		return
	_stela_trail = Line2D.new()
	_stela_trail.name = "StelaTrail"
	_stela_trail.top_level = true
	_stela_trail.z_index = 1
	_stela_trail.z_as_relative = false
	_stela_trail.width = 14.0
	_stela_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_stela_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_stela_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	_stela_trail.width_curve = curve
	
	_apply_stela_style()
	add_child(_stela_trail)

func _apply_stela_style() -> void:
	if not is_instance_valid(_stela_trail):
		return
	var s_def: Dictionary = StelaManager.get_stela_def(equipped_stela)
	var grad := Gradient.new()
	grad.set_color(0, s_def.get("color_primary", Color(1.0, 0.88, 0.35, 0.85)))
	grad.set_color(1, s_def.get("color_secondary", Color(1.0, 0.45, 0.1, 0.0)))
	_stela_trail.gradient = grad
	_stela_trail.visible = (equipped_stela != "stela_none")

func _update_stela_trail(delta: float) -> void:
	if equipped_stela == "stela_none" or not is_instance_valid(_stela_trail):
		return
		
	var cur_pos: Vector2 = global_position + Vector2(0, 10)
	var is_moving: bool = velocity.length() > 25.0
	
	if is_moving and not is_dead and not is_room_transitioning:
		if _stela_trail_points.is_empty() or _stela_trail_points[0].distance_to(cur_pos) > 7.0:
			_stela_trail_points.push_front(cur_pos)
			if _stela_trail_points.size() > 14:
				_stela_trail_points.pop_back()
				
		_stela_sparkle_timer += delta
		if _stela_sparkle_timer >= 0.13:
			_stela_sparkle_timer = 0.0
			var s_def: Dictionary = StelaManager.get_stela_def(equipped_stela)
			var s_color: Color = s_def.get("color_particle", Color(1.0, 0.9, 0.35, 0.8))
			var s_tex: Texture2D = StelaManager.get_stela_texture(equipped_stela)
			_spawn_player_stela_particle(cur_pos + Vector2(randf_range(-6, 6), randf_range(-4, 4)), s_tex, s_color, s_def.get("particle_scale", 0.11))
	else:
		if not _stela_trail_points.is_empty():
			_stela_trail_points.pop_back()
			
	_stela_trail.clear_points()
	for pt in _stela_trail_points:
		_stela_trail.add_point(pt)

func _spawn_player_stela_particle(pos: Vector2, tex: Texture2D, col: Color, p_scale: float) -> void:
	if not tex:
		return
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return
	var part := Sprite2D.new()
	part.texture = tex
	part.scale = Vector2(p_scale, p_scale)
	part.modulate = col
	part.global_position = pos
	part.z_index = 1
	parent_node.add_child(part)
	
	var tw := create_tween()
	var offset := Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))
	tw.parallel().tween_property(part, "global_position", pos + offset, 0.45)
	tw.parallel().tween_property(part, "scale", Vector2.ZERO, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(part, "modulate:a", 0.0, 0.45)
	tw.parallel().tween_property(part, "rotation", randf_range(-2.5, 2.5), 0.45)
	tw.tween_callback(part.queue_free)

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		invulnerable_timer = 0.0
		if sprite:
			sprite.visible = true
		return
		
	if invulnerable_timer > 0.0:
		invulnerable_timer -= delta
		if is_room_transitioning:
			if sprite:
				sprite.visible = true
				sprite.modulate.a = 0.85 + 0.15 * sin(invulnerable_timer * 10.0)
		elif sprite:
			sprite.visible = fmod(invulnerable_timer * 12.0, 1.0) > 0.4
	elif sprite:
		sprite.visible = true
		if not is_dead:
			sprite.modulate.a = 1.0

	if interaction_cooldown > 0.0:
		interaction_cooldown -= delta
	else:
		is_room_transitioning = false

	if vampiresa_cooldown_timer > 0.0:
		vampiresa_cooldown_timer -= delta

	if midas_buff_timer > 0.0:
		midas_buff_timer -= delta

	if time_stop_buff_timer > 0.0:
		time_stop_buff_timer -= delta

	if vida_buff_timer > 0.0:
		vida_buff_timer -= delta

	if escudo_buff_timer > 0.0:
		escudo_buff_timer -= delta

	var current_move_speed = move_speed
	if slow_timer > 0.0:
		slow_timer -= delta
		current_move_speed *= slow_factor
		if slow_timer <= 0.0:
			slow_factor = 1.0

	# Bufo Acelerón: +20% de velocidad y trail visual (hitbox 50% menor)
	if aceleron_buff_timer > 0.0:
		aceleron_buff_timer -= delta
		current_move_speed *= 1.20
		if aceleron_buff_timer <= 0.0:
			_update_hitbox_size()
		elif velocity.length() > 30.0:
			_trail_timer -= delta
			if _trail_timer <= 0.0:
				_trail_timer = 0.045
				_spawn_trail_ghost()

	_update_buff_glow()
	_update_buff_glitter()

	var input_dir: Vector2 = _get_movement_input()
	var target_velocity: Vector2 = input_dir * current_move_speed
	
	if input_dir != Vector2.ZERO:
		last_facing_dir = input_dir.normalized()
		# Aceleración suave y reactiva
		var accel_weight: float = 1.0 - exp(-move_acceleration * delta)
		velocity = velocity.lerp(target_velocity, accel_weight)
	else:
		# Desaceleración sutil estilo patinaje (deslizamiento controlado y orgánico)
		var decel_weight: float = 1.0 - exp(-move_friction * delta)
		velocity = velocity.lerp(Vector2.ZERO, decel_weight)
		if velocity.length_squared() < 6.0:
			velocity = Vector2.ZERO
		
	_update_dash(delta)
	move_and_slide()
	
	# Repulsión suave de enemigos cercanos para evitar que queden montados sobre el personaje
	_repel_nearby_enemies(delta)
	
	# Animación procedimental de caminar y deslizar
	_update_walk_transform_animation(delta, input_dir)
	
	# Partículas de polvo/humo en los pies al caminar o deslizarse
	if _footstep_dust:
		var is_moving: bool = velocity.length() > 30.0
		_footstep_dust.emitting = is_moving and not is_dead
		if is_moving:
			var back_dir: Vector2 = (-velocity.normalized() + Vector2.UP * 0.35).normalized()
			_footstep_dust.direction = back_dir
	
	# Actualizar posición orbital de los orbes arcanos (Carta Caótica)
	_update_active_orbs(delta)
	
	# Manejo de ataques
	if controls_enabled:
		attack_timer -= delta
		if attack_timer <= 0.0:
			_check_and_attack()
		
	# Manejo de Impoluta (reflejo de proyectiles cada 10s hasta 5s)
	if impoluta_stacks > 0:
		impoluta_timer -= delta
		if impoluta_timer <= 0.0:
			var cd = max(5.0, 10.0 - float(impoluta_stacks - 1))
			impoluta_timer = cd
			_trigger_impoluta_reflection()

	# Manejo de Radioactiva (área tóxica daña enemigos cada 1.5s)
	if radioactiva_stacks > 0:
		radioactiva_timer -= delta
		if radioactiva_timer <= 0.0:
			radioactiva_timer = 1.5
			_trigger_radioactiva_pulse()

	# Movimiento suave de la cámara hacia donde apunta el jugador
	_update_camera_lookahead(delta)

	if not is_dead:
		queue_redraw()

func _update_walk_transform_animation(delta: float, input_dir: Vector2) -> void:
	if not sprite or is_dead:
		return
		
	var speed: float = velocity.length()
	var speed_ratio: float = clampf(speed / max(move_speed, 1.0), 0.0, 1.0)
	
	# 1. Flotación vertical armónica continua a 60 FPS (sin saltos de fase ni cuantización)
	# Frecuencia progresiva: 3.0 rad/s en reposo hasta 11.0 rad/s en carrera máxima
	var bob_rate: float = lerpf(3.0, 11.0, speed_ratio)
	_walk_anim_timer += delta * bob_rate
	
	# Amplitud orgánica: 3.5px en reposo (respiración visible y fluida) hasta 2.6px en carrera
	var current_amplitude: float = lerpf(3.5, 2.6, speed_ratio)
	_current_bob_y = sin(_walk_anim_timer) * current_amplitude
	sprite.position.y = _current_bob_y
	
	# 2. Inclinación direccional suave y balanceo en reposo
	var target_lean: float = 0.0
	if speed_ratio > 0.08 and abs(velocity.x) > 15.0:
		# Se inclina proporcionalmente a la inercia horizontal (máx ~0.09 rad = ~5 grados)
		var vx_ratio: float = clampf(velocity.x / max(move_speed, 1.0), -1.0, 1.0)
		target_lean = vx_ratio * 0.09
	elif abs(input_dir.x) > 0.15:
		target_lean = signf(input_dir.x) * 0.07
	else:
		# Balanceo sutil orgánico en reposo sincrónico con la respiración
		target_lean = sin(_walk_anim_timer * 0.75) * 0.016
		
	sprite.rotation = lerp_angle(sprite.rotation, target_lean, 1.0 - exp(-10.0 * delta))
	
	# 3. Giro horizontal suave tipo papel al cambiar de dirección
	if input_dir.x > 0.15:
		_target_flip_x = 1.0
	elif input_dir.x < -0.15:
		_target_flip_x = -1.0
		
	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 14.0)
		
	# Aplicar escala combinando el volteo tipo papel y el retroceso de disparo
	# Invertimos con -_current_flip_x ya que el sprite original en spr_player.png mira hacia la izquierda
	sprite.flip_h = false
	sprite.scale.x = -_current_flip_x * _base_sprite_scale * _recoil_scale.x
	sprite.scale.y = _base_sprite_scale * _recoil_scale.y
	_update_stela_trail(delta)

func _setup_footstep_dust() -> void:
	_footstep_dust = CPUParticles2D.new()
	_footstep_dust.name = "FootstepDust"
	_footstep_dust.texture = preload("res://sprites/particles/part_smoke.png")
	_footstep_dust.position = Vector2(0, 44.0)
	_footstep_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_footstep_dust.emission_rect_extents = Vector2(8.0, 2.0)
	_footstep_dust.emitting = false
	_footstep_dust.amount = 2
	_footstep_dust.lifetime = 0.40
	_footstep_dust.local_coords = false # Las partículas se quedan en el suelo donde pisó
	_footstep_dust.gravity = Vector2(0, -6.0)
	_footstep_dust.spread = 35.0
	_footstep_dust.initial_velocity_min = 10.0
	_footstep_dust.initial_velocity_max = 24.0
	_footstep_dust.scale_amount_min = 0.22
	_footstep_dust.scale_amount_max = 0.45
	
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.4))
	scale_curve.add_point(Vector2(0.35, 1.0))
	scale_curve.add_point(Vector2(1.0, 0.2))
	_footstep_dust.scale_amount_curve = scale_curve
	
	var grad := Gradient.new()
	grad.set_color(0, Color(0.9, 0.9, 0.95, 0.45))
	grad.set_color(1, Color(0.9, 0.9, 0.95, 0.0))
	_footstep_dust.color_ramp = grad
	
	add_child(_footstep_dust)
	move_child(_footstep_dust, 0) # Dibujar por detrás del sprite

func _setup_buff_glitter_particles() -> void:
	if _buff_glitter_particles and is_instance_valid(_buff_glitter_particles):
		return
	_buff_glitter_particles = CPUParticles2D.new()
	_buff_glitter_particles.name = "BuffGlitterParticles"
	_buff_glitter_particles.texture = GLITTER_PARTICLE_TEX
	_buff_glitter_particles.amount = 3
	_buff_glitter_particles.lifetime = 0.85
	_buff_glitter_particles.preprocess = 0.0
	_buff_glitter_particles.speed_scale = 1.0
	_buff_glitter_particles.explosiveness = 0.0
	_buff_glitter_particles.randomness = 0.5
	_buff_glitter_particles.local_coords = true
	
	_buff_glitter_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_buff_glitter_particles.emission_rect_extents = Vector2(22.0, 28.0)
	_buff_glitter_particles.direction = Vector2(0, -1)
	_buff_glitter_particles.spread = 50.0
	_buff_glitter_particles.gravity = Vector2(0, -22.0)
	_buff_glitter_particles.initial_velocity_min = 14.0
	_buff_glitter_particles.initial_velocity_max = 34.0
	_buff_glitter_particles.angular_velocity_min = -75.0
	_buff_glitter_particles.angular_velocity_max = 75.0
	
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.0))
	scale_curve.add_point(Vector2(0.3, 1.0))
	scale_curve.add_point(Vector2(0.7, 0.85))
	scale_curve.add_point(Vector2(1.0, 0.0))
	_buff_glitter_particles.scale_amount_curve = scale_curve
	
	_buff_glitter_particles.scale_amount_min = 0.09
	_buff_glitter_particles.scale_amount_max = 0.17
	
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.2, Color(1, 1, 1, 0.95))
	grad.add_point(0.75, Color(1, 1, 1, 0.9))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	_buff_glitter_particles.color_ramp = grad
	
	_buff_glitter_particles.z_index = 3
	_buff_glitter_particles.z_as_relative = true
	_buff_glitter_particles.emitting = false
	add_child(_buff_glitter_particles)

func _update_buff_glitter() -> void:
	if not _buff_glitter_particles or not is_instance_valid(_buff_glitter_particles):
		return
		
	if is_dead:
		_buff_glitter_particles.emitting = false
		return
		
	var is_active: bool = (
		midas_buff_timer > 0.0 or
		aceleron_buff_timer > 0.0 or
		time_stop_buff_timer > 0.0 or
		vida_buff_timer > 0.0 or
		escudo_buff_timer > 0.0
	)
	
	if not is_active:
		if _buff_glitter_particles.emitting:
			_buff_glitter_particles.emitting = false
		return
		
	var active_colors: Array[Color] = []
	if midas_buff_timer > 0.0:
		active_colors.append(Color(1.0, 0.88, 0.20, 0.95)) # Oro radiante Midas
	if aceleron_buff_timer > 0.0:
		active_colors.append(Color(0.20, 0.95, 1.0, 0.95)) # Cian / relámpago Acelerón
	if time_stop_buff_timer > 0.0:
		active_colors.append(Color(0.78, 0.40, 1.0, 0.95)) # Púrpura Time Stop
	if escudo_buff_timer > 0.0:
		active_colors.append(Color(0.35, 0.82, 1.0, 0.95)) # Celeste Escudo
	if vida_buff_timer > 0.0:
		active_colors.append(Color(1.0, 0.35, 0.52, 0.95)) # Rosa/rubí Vida
		
	if active_colors.size() == 1:
		_buff_glitter_particles.color_initial_ramp = null
		_buff_glitter_particles.color = active_colors[0]
	elif active_colors.size() > 1:
		var grad := Gradient.new()
		var offsets: PackedFloat32Array = []
		var colors: PackedColorArray = []
		var n = active_colors.size()
		for i in range(n):
			offsets.append(float(i) / float(n - 1) if n > 1 else 0.0)
			colors.append(active_colors[i])
		grad.offsets = offsets
		grad.colors = colors
		_buff_glitter_particles.color_initial_ramp = grad
		_buff_glitter_particles.color = Color.WHITE
		
	if not _buff_glitter_particles.emitting:
		_buff_glitter_particles.restart()
		_buff_glitter_particles.emitting = true

var _repel_cache_timer: float = 0.0
var _cached_repel_enemies: Array[Node] = []

func _repel_nearby_enemies(delta: float) -> void:
	if is_dead:
		return
	_repel_cache_timer -= delta
	if _repel_cache_timer <= 0.0:
		_repel_cache_timer = 0.15 # 6-7 consultas por segundo en vez de 60 consultas por segundo
		_cached_repel_enemies = get_tree().get_nodes_in_group("enemies")
		
	for enemy in _cached_repel_enemies:
		if is_instance_valid(enemy) and enemy is CharacterBody2D:
			var to_enemy: Vector2 = enemy.global_position - global_position
			var dist: float = to_enemy.length()
			var repel_radius: float = 52.0
			if "is_miniboss" in enemy and enemy.is_miniboss:
				repel_radius = 68.0
				
			if dist < repel_radius and dist > 0.001:
				var push_dir: Vector2 = to_enemy / dist
				var overlap: float = repel_radius - dist
				# Fuerza de empuje suave: mayor cuanto más cerca esté del centro del jugador
				var push_speed: float = lerp(80.0, 220.0, overlap / repel_radius)
				var push_step: Vector2 = push_dir * push_speed * delta
				var col = enemy.move_and_collide(push_step)
				if col:
					var slide_step = push_step.slide(col.get_normal())
					enemy.move_and_collide(slide_step)
			elif dist <= 0.001:
				var rand_dir = Vector2.RIGHT.rotated(randf() * TAU)
				enemy.move_and_collide(rand_dir * 120.0 * delta)

var last_damage_source: Node2D = null
var last_damage_pos: Vector2 = Vector2.ZERO

func _update_buff_glow() -> void:
	if not sprite or is_dead:
		if sprite and sprite.material:
			sprite.material = null
		_current_glow_buff = ""
		return
		
	var target_buff: String = ""
	var glow_col: Color = Color.WHITE
	var radius: float = 10.0
	var intensity: float = 2.2
	var pulse_speed: float = 3.5
	var inner_illum: float = 0.0
	
	if midas_buff_timer > 0.0:
		target_buff = "midas"
		glow_col = Color(1.0, 0.85, 0.15, 1.0) # Dorado radiante
		intensity = 2.6
		radius = 12.0
	elif aceleron_buff_timer > 0.0:
		target_buff = "aceleron"
		glow_col = Color(0.15, 0.9, 1.0, 1.0) # Cian eléctrico
		intensity = 2.4
		radius = 11.0
		pulse_speed = 5.0
	elif time_stop_buff_timer > 0.0:
		target_buff = "time_stop"
		glow_col = Color(0.70, 0.35, 1.0, 1.0) # Púrpura temporal
		intensity = 2.4
		radius = 11.0
		pulse_speed = 4.0
	elif impoluta_stacks > 0 and impoluta_timer <= 0.0:
		target_buff = "impoluta"
		glow_col = Color(0.35, 0.88, 1.0, 0.95) # Azul cristalino protector
		intensity = 2.0
		radius = 9.0
		pulse_speed = 2.8
	elif radioactiva_stacks > 0:
		target_buff = "radioactiva"
		glow_col = Color(0.35, 1.0, 0.25, 0.90) # Verde tóxico
		intensity = 2.0
		radius = 9.0
		pulse_speed = 2.6
		inner_illum = 0.25 # Iluminación verde suave sin perder claridad
		
	if target_buff != _current_glow_buff:
		_current_glow_buff = target_buff
		if target_buff == "":
			sprite.material = null
		else:
			VFXGlow.apply_glow(sprite, glow_col, radius, intensity, pulse_speed, 0.25, 16.0, false, 1.6, inner_illum)

func apply_screen_shake(intensity: float = 3.0, duration: float = 0.16) -> void:
	var cam: Camera2D = get_node_or_null("Camera2D")
	if not cam:
		return
	var tw := create_tween()
	var steps := 4
	var step_dur := duration / float(steps)
	for i in range(steps):
		var decay := 1.0 - (float(i) / float(steps))
		var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * intensity * decay
		tw.tween_property(cam, "offset", offset, step_dur)
	tw.tween_property(cam, "offset", Vector2.ZERO, step_dur)

func take_damage(amount: int, source: Variant = null) -> void:
	if is_in_safe_zone or not can_take_damage():
		return
		
	var valid_source: Node2D = null
	if source is Node2D and is_instance_valid(source):
		valid_source = source
		last_damage_source = valid_source
		last_damage_pos = valid_source.global_position
		
	# Carta Asustadiza: aumenta la invulnerabilidad tras daño en +1s por acumulación
	var invuln_duration: float = 0.65 + float(asustadiza_stacks) * 1.0
	
	# Carta Evasiva: probabilidad de anular el daño e inmunidad por 1s (+ asustadiza)
	if evasiva_chance > 0.0 and randf() < evasiva_chance:
		invulnerable_timer = 1.0 + float(asustadiza_stacks) * 1.0
		var sm = get_node_or_null("/root/SoundManager")
		if sm and sm.has_method("vibrate_click"):
			sm.vibrate_click()
		if sprite:
			sprite.modulate = Color(0.3, 0.9, 1.5, 1.0)
			var tween := create_tween()
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)
		return
		
	_break_streak()
	
	# Carta Escudo: absorbe el daño antes que los corazones
	if shields > 0:
		if has_combo("contragolpe"):
			_trigger_impoluta_reflection.call_deferred()
		shields = max(0, shields - amount)
		invulnerable_timer = invuln_duration
		shields_changed.emit(shields)
		apply_screen_shake(2.5, 0.14)
		if equipped_stela != "stela_none":
			var s_def: Dictionary = StelaManager.get_stela_def(equipped_stela)
			var s_color: Color = s_def.get("color_particle", Color(1.0, 0.88, 0.3))
			var s_tex: Texture2D = StelaManager.get_stela_texture(equipped_stela)
			for b in range(8):
				_spawn_player_stela_particle(global_position + Vector2(randf_range(-12, 12), randf_range(-12, 12)), s_tex, s_color, s_def.get("particle_scale", 0.11) * 1.5)
		if SoundManager:
			SoundManager.vibrate_light()
			SoundManager.play_hit()
		if sprite:
			sprite.modulate = Color(0.4, 0.8, 2.0, 1.0)
			var tween := create_tween()
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)
		return
		
	current_health = max(0, current_health - amount)
	invulnerable_timer = invuln_duration
	health_changed.emit(current_health, max_health)
	apply_screen_shake(3.5, 0.18)
	if equipped_stela != "stela_none":
		var s_def: Dictionary = StelaManager.get_stela_def(equipped_stela)
		var s_color: Color = s_def.get("color_particle", Color(1.0, 0.88, 0.3))
		var s_tex: Texture2D = StelaManager.get_stela_texture(equipped_stela)
		for b in range(8):
			_spawn_player_stela_particle(global_position + Vector2(randf_range(-12, 12), randf_range(-12, 12)), s_tex, s_color, s_def.get("particle_scale", 0.11) * 1.5)
	if SoundManager:
		SoundManager.vibrate_medium()
		SoundManager.play_hit()
	
	if sprite:
		sprite.modulate = Color(3.0, 0.4, 0.4, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)
		
	if current_health <= 0:
		var killer = valid_source if is_instance_valid(valid_source) else (last_damage_source if is_instance_valid(last_damage_source) else null)
		var killer_pos = killer.global_position if is_instance_valid(killer) else last_damage_pos
		if not is_instance_valid(killer) and killer_pos == Vector2.ZERO:
			# Fallback: buscar el enemigo más cercano
			var enemies = get_tree().get_nodes_in_group("enemies")
			var min_d = 999999.0
			for e in enemies:
				if is_instance_valid(e) and e is Node2D:
					var d = global_position.distance_to(e.global_position)
					if d < min_d:
						min_d = d
						killer = e
						killer_pos = e.global_position
		_die(killer, killer_pos)

func _die(killer: Node2D = null, killer_pos: Vector2 = Vector2.ZERO) -> void:
	is_dead = true
	if SoundManager:
		SoundManager.vibrate_death()
	invulnerable_timer = 0.0
	velocity = Vector2.ZERO
	if _footstep_dust:
		_footstep_dust.emitting = false
	if _buff_glitter_particles:
		_buff_glitter_particles.emitting = false
	if sprite:
		sprite.material = null
	_current_glow_buff = ""
	player_died.emit(killer, killer_pos)
	if sprite:
		sprite.visible = true
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(sprite, "rotation", PI / 2.0, 0.25)
		tween.tween_property(sprite, "modulate", Color(0.55, 0.55, 0.6, 1.0), 0.3)

func revive() -> void:
	controls_enabled = true
	is_dead = false
	current_health = max_health
	invulnerable_timer = 5.0
	vampiresa_cooldown_timer = 0.0
	midas_buff_timer = 0.0
	aceleron_buff_timer = 0.0
	time_stop_buff_timer = 0.0
	vida_buff_timer = 0.0
	escudo_buff_timer = 0.0
	if _buff_glitter_particles:
		_buff_glitter_particles.emitting = false
	_trail_timer = 0.0
	_update_hitbox_size()
	velocity = Vector2.ZERO
	
	last_damage_source = null
	last_damage_pos = Vector2.ZERO
	reset_camera_lookahead()
	
	if sprite:
		_walk_anim_timer = 0.0
		_idle_anim_timer = 0.0
		_current_bob_y = 0.0
		_target_flip_x = 1.0
		_current_flip_x = 1.0
		_recoil_scale = Vector2.ONE
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2(-_base_sprite_scale, _base_sprite_scale)
		sprite.modulate = Color(3.0, 3.0, 3.0, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.45)
		
	# Limpiar TODOS los proyectiles enemigos de la sala para evitar daño instantáneo al revivir
	var projectiles = get_tree().get_nodes_in_group("enemy_projectiles")
	for proj in projectiles:
		if is_instance_valid(proj):
			proj.queue_free()
				
	# Empujar enemigos alejándolos ampliamente y cancelar ataques o embestidas activas
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is CharacterBody2D:
			var dist = global_position.distance_to(enemy.global_position)
			var push_dir = (enemy.global_position - global_position).normalized()
			if push_dir == Vector2.ZERO:
				push_dir = Vector2.UP
			if dist < 360.0:
				enemy.global_position = global_position + push_dir * 360.0
			if "velocity" in enemy:
				enemy.velocity = push_dir * 350.0
			# Pausar daño por contacto y cancelar estados de carga/mecha
			if "_contact_damage_cooldown" in enemy:
				enemy.set("_contact_damage_cooldown", 3.0)
			if "_is_charging" in enemy:
				enemy.set("_is_charging", false)
				if enemy.has_method("_enter_stunned"):
					enemy._enter_stunned()
			if "_is_fusing" in enemy:
				enemy.set("_is_fusing", false)
				enemy.set("_cooldown_timer", 3.0)
					
	health_changed.emit(current_health, max_health)

func heal(amount: int) -> void:
	if is_dead:
		return
	if is_pact_active:
		current_health = 1
		health_changed.emit(current_health, max_health)
		return
	current_health = min(max_health, current_health + amount)
	health_changed.emit(current_health, max_health)
	
	if sprite:
		sprite.modulate = Color(0.4, 2.8, 0.5, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func increase_max_health(amount: int) -> void:
	_unpacted_max_health = mini(MAX_HEALTH_LIMIT, _unpacted_max_health + amount)
	if is_pact_active:
		max_health = 1
		current_health = 1
		health_changed.emit(current_health, max_health)
		if sprite:
			sprite.modulate = Color(2.5, 0.8, 1.2, 1.0)
			var tween := create_tween()
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)
		return
	var old_max := max_health
	max_health = mini(MAX_HEALTH_LIMIT, max_health + amount)
	var gained := max_health - old_max
	if gained > 0:
		current_health = mini(max_health, current_health + gained)
	health_changed.emit(current_health, max_health)
	if sprite:
		sprite.modulate = Color(2.5, 0.8, 1.2, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func add_shields(amount: int) -> void:
	shields = mini(MAX_SHIELDS_LIMIT, shields + amount)
	shields_changed.emit(shields)
	if sprite:
		sprite.modulate = Color(0.5, 1.2, 2.5, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)
	if SoundManager:
		SoundManager.play_coin()
	if sprite:
		sprite.modulate = Color(2.8, 2.4, 0.4, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func spend_gold(amount: int) -> bool:
	if gold >= amount:
		gold -= amount
		gold_changed.emit(gold)
		return true
	return false

func set_gold(amount: int) -> void:
	gold = maxi(0, amount)
	gold_changed.emit(gold)

func add_chips(amount: int) -> void:
	chips += amount
	chips_changed.emit(chips)
	if SoundManager:
		SoundManager.play_coin()
	if sprite:
		sprite.modulate = Color(1.8, 0.6, 2.8, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func spend_chips(amount: int) -> bool:
	if chips >= amount:
		chips -= amount
		chips_changed.emit(chips)
		return true
	return false

func set_chips(amount: int) -> void:
	chips = maxi(0, amount)
	chips_changed.emit(chips)

func add_tickets(amount: int) -> void:
	tickets += amount
	tickets_changed.emit(tickets)
	if SoundManager:
		SoundManager.play_coin()

func spend_tickets(amount: int) -> bool:
	if tickets >= amount:
		tickets -= amount
		tickets_changed.emit(tickets)
		return true
	return false

func set_tickets(amount: int) -> void:
	tickets = maxi(0, amount)
	tickets_changed.emit(tickets)

func add_black_chips(amount: int) -> void:
	black_chips += amount
	black_chips_changed.emit(black_chips)
	if SoundManager:
		SoundManager.play_coin()
	if sprite:
		sprite.modulate = Color(1.8, 1.8, 2.2, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func spend_black_chips(amount: int) -> bool:
	if black_chips >= amount:
		black_chips -= amount
		black_chips_changed.emit(black_chips)
		return true
	return false

func set_black_chips(amount: int) -> void:
	black_chips = maxi(0, amount)
	black_chips_changed.emit(black_chips)

func activate_midas(duration: float = 15.0) -> void:
	midas_buff_timer = max(midas_buff_timer, duration)
	_update_buff_glitter()
	if sprite:
		sprite.modulate = Color(2.5, 2.0, 0.3, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.3)

func activate_aceleron(duration: float = 7.0) -> void:
	aceleron_buff_timer = max(aceleron_buff_timer, duration)
	_update_hitbox_size.call_deferred() # se recoge en pleno choque: hay que esperar al final del cuadro
	_update_buff_glitter()
	if sprite:
		sprite.modulate = Color(0.3, 1.8, 2.5, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.3)

func activate_time_stop(duration: float = 4.0) -> void:
	time_stop_buff_timer = max(time_stop_buff_timer, duration)
	_update_buff_glitter()
	if sprite:
		sprite.modulate = Color(1.8, 1.2, 2.5, 1.0)
		var tween := create_tween()
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.3)

func activate_vida_buff(duration: float = 3.5) -> void:
	vida_buff_timer = max(vida_buff_timer, duration)
	_update_buff_glitter()

func activate_escudo_buff(duration: float = 5.0) -> void:
	escudo_buff_timer = max(escudo_buff_timer, duration)
	_update_buff_glitter()

func _update_hitbox_size() -> void:
	if not collision_shape or not collision_shape.shape:
		return
	if not (collision_shape.shape is CircleShape2D):
		return
	if not collision_shape.shape.resource_local_to_scene:
		collision_shape.shape = collision_shape.shape.duplicate()
	var circle := collision_shape.shape as CircleShape2D
	if aceleron_buff_timer > 0.0:
		# Hitbox 50% más pequeña pero sin cambio visual alguno
		circle.radius = _base_hitbox_radius * 0.5
	else:
		circle.radius = _base_hitbox_radius

func _spawn_trail_ghost() -> void:
	if not sprite or not sprite.texture:
		return
	var ghost := Sprite2D.new()
	ghost.texture = sprite.texture
	ghost.texture_filter = sprite.texture_filter
	ghost.scale = sprite.scale
	ghost.rotation = sprite.rotation
	ghost.flip_h = sprite.flip_h
	ghost.global_position = sprite.global_position
	ghost.modulate = Color(0.25, 0.85, 1.0, 0.45)
	ghost.z_index = z_index - 1
	var parent_node := get_parent()
	if parent_node:
		parent_node.add_child(ghost)
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "modulate:a", 0.0, 0.22)
		tween.tween_callback(ghost.queue_free)

func increase_attack_speed(pct: float) -> void:
	attack_speed_multiplier += pct
	attack_cooldown = base_attack_cooldown / attack_speed_multiplier

func add_impoluta_stack() -> void:
	impoluta_stacks = min(6, impoluta_stacks + 1)
	if impoluta_timer <= 0.0:
		impoluta_timer = max(5.0, 10.0 - float(impoluta_stacks - 1))

func add_radioactiva_stack() -> void:
	radioactiva_stacks = min(5, radioactiva_stacks + 1)
	if radioactiva_timer <= 0.0:
		radioactiva_timer = 1.5
	queue_redraw()

func _trigger_impoluta_reflection() -> void:
	var reflect_radius: float = 160.0
	impoluta_wave_radius = 20.0
	impoluta_wave_alpha = 1.0
	var wave_tween := create_tween()
	wave_tween.parallel().tween_property(self, "impoluta_wave_radius", reflect_radius, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wave_tween.parallel().tween_property(self, "impoluta_wave_alpha", 0.0, 0.35)
	
	if sprite:
		var spr_tween := create_tween()
		spr_tween.tween_property(sprite, "modulate", Color(0.2, 2.0, 3.0, 1.0), 0.08)
		spr_tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)
		
	var projs = get_tree().get_nodes_in_group("enemy_projectiles")
	var enemies = get_tree().get_nodes_in_group("enemies")
	
	# 1. Reflejar proyectiles enemigos hacia el enemigo más cercano
	for p in projs:
		if is_instance_valid(p) and p is EnemyProjectile:
			if global_position.distance_to(p.global_position) <= reflect_radius:
				var target_dir: Vector2 = Vector2.ZERO
				var min_dist: float = 9999.0
				for enemy in enemies:
					if is_instance_valid(enemy) and enemy is Node2D:
						var d = p.global_position.distance_to(enemy.global_position)
						if d < min_dist:
							min_dist = d
							target_dir = (enemy.global_position - p.global_position).normalized()
				if target_dir == Vector2.ZERO:
					target_dir = -p.direction
				p.reflect(target_dir)

	# 2. Repeler enemigos dentro del radio y causar el mismo daño que un proyectil del jugador
	var hit_any_enemy: bool = false
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node2D:
			var to_enemy: Vector2 = enemy.global_position - global_position
			var dist: float = to_enemy.length()
			if dist <= reflect_radius:
				hit_any_enemy = true
				var push_dir: Vector2 = to_enemy.normalized() if dist > 0.01 else Vector2.UP
				
				# Repeler enemigo hacia afuera respetando colisiones con muros
				var is_mini: bool = "is_miniboss" in enemy and enemy.is_miniboss
				var base_push: float = clampf((reflect_radius - dist) + 85.0, 80.0, 180.0)
				var push_dist: float = base_push * (0.65 if is_mini else 1.0)
				var push_step: Vector2 = push_dir * push_dist
				
				if enemy is CharacterBody2D:
					var col = enemy.move_and_collide(push_step)
					if col:
						var slide = push_step.slide(col.get_normal())
						enemy.move_and_collide(slide)
					if "velocity" in enemy:
						enemy.velocity = push_dir * (220.0 if is_mini else 340.0)
					if "_contact_damage_cooldown" in enemy:
						enemy.set("_contact_damage_cooldown", maxf(enemy.get("_contact_damage_cooldown"), 0.5))
				else:
					enemy.global_position += push_step
					
				# Causar el mismo daño que un proyectil del jugador (attack_damage)
				if enemy.has_method("take_damage"):
					enemy.take_damage(attack_damage)
				if has_combo("onda_toxica"):
					PoisonEffect.apply(enemy, 1 + int(float(attack_damage) * 0.34))
					
				# Efecto visual de chispas en el impacto
				SmokeBurst.create_burst(get_parent(), enemy.global_position, Color(0.35, 0.9, 1.0, 0.8), 0.5, 3)

	if SoundManager:
		if hit_any_enemy:
			SoundManager.play_projectile_hit()
		SoundManager.play_sound("explosion", randf_range(1.2, 1.35), -5.0)

func get_radioactiva_radius() -> float:
	return 130.0 + float(radioactiva_stacks) * 40.0

func _trigger_radioactiva_pulse() -> void:
	var rad = get_radioactiva_radius()
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node2D:
			if global_position.distance_to(enemy.global_position) <= rad:
				if enemy.has_method("take_damage"):
					enemy.take_damage(1)
					
	radioactiva_pulse_anim = 1.0
	var pulse_tween := create_tween()
	pulse_tween.tween_property(self, "radioactiva_pulse_anim", 0.0, 0.35)
	queue_redraw()

func _draw() -> void:
	# 0. Sombra de papel ovalada proyectada en el suelo usando shadow.svg ajustada al tamaño del personaje
	VFXGlow.draw_paper_shadow(self, 0.125, -abs(_current_bob_y) * 2.5, 38.0, 14.0, 6.5)

	# Área visible de la carta Radioactiva
	if radioactiva_stacks > 0:
		var rad = get_radioactiva_radius()
		var alpha_base = 0.07 + (float(radioactiva_stacks) * 0.02)
		draw_circle(Vector2.ZERO, rad, Color(0.3, 0.95, 0.2, alpha_base))
		var border_alpha = 0.25 + (radioactiva_pulse_anim * 0.5)
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 48, Color(0.4, 1.0, 0.3, border_alpha), 2.0 + radioactiva_pulse_anim * 3.0)
		
	# Onda de reflejo de la carta Impoluta
	if impoluta_wave_alpha > 0.01:
		draw_circle(Vector2.ZERO, impoluta_wave_radius, Color(0.2, 0.85, 1.0, impoluta_wave_alpha * 0.2))
		draw_arc(Vector2.ZERO, impoluta_wave_radius, 0.0, TAU, 36, Color(0.4, 0.95, 1.0, impoluta_wave_alpha), 3.0)

	# Indicador radial de recarga de la carta Impoluta
	if impoluta_stacks > 0 and not is_dead:
		var max_cd = max(5.0, 10.0 - float(impoluta_stacks - 1))
		var progress = 1.0 - clamp(impoluta_timer / max_cd, 0.0, 1.0)
		var ring_radius = 34.0
		
		# Anillo de fondo sutil
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 32, Color(0.15, 0.45, 0.65, 0.35), 2.5)
		
		# Arco de progreso circular horario desde arriba (-PI/2)
		if progress > 0.01:
			var start_ang = -PI * 0.5
			var end_ang = start_ang + progress * TAU
			var arc_color = Color(0.3, 0.9, 1.0, 0.9)
			if progress >= 0.95:
				arc_color = Color(0.7, 1.0, 1.0, 1.0)
			var segs = int(max(4, 32 * progress))
			draw_arc(Vector2.ZERO, ring_radius, start_ang, end_ang, segs, arc_color, 3.2)
			
			# Cabezal brillante en la punta del arco
			var tip = Vector2(cos(end_ang), sin(end_ang)) * ring_radius
			draw_circle(tip, 3.0, Color.WHITE)

	# Triángulo indicador alrededor del jugador que apunta al enemigo al que se apunta
	if not is_dead:
		var nearest_enemy: Node2D = get_aim_target()
		if nearest_enemy:
			var to_enemy = nearest_enemy.global_position - global_position
			if to_enemy.length_squared() > 1.0:
				var dir = to_enemy.normalized()
				var perp = Vector2(-dir.y, dir.x)
				var base_dist = 48.0
				var apex = dir * (base_dist + 14.0)
				var corner1 = dir * base_dist + perp * 8.0
				var corner2 = dir * base_dist - perp * 8.0
				
				var poly: PackedVector2Array = [apex, corner1, corner2]
				draw_colored_polygon(poly, Color(1.0, 0.25, 0.2, 0.9))
				var outline: PackedVector2Array = [apex, corner1, corner2, apex]
				draw_polyline(outline, Color(1.0, 0.88, 0.35, 1.0), 1.8, true)

func add_orbiting_orb() -> void:
	caotica_stacks = min(5, caotica_stacks + 1)
	if active_orbs.size() < caotica_stacks:
		_spawn_single_orb()

func _spawn_single_orb() -> void:
	if not get_parent():
		return
	var orb: OrbitingOrb = orb_scene.instantiate()
	get_parent().add_child(orb)
	active_orbs.append(orb)
	orb.damage = attack_damage
	orb.orb_destroyed.connect(func(o):
		active_orbs.erase(o)
		_realign_orbs()
	)
	_realign_orbs()
	
	# Efecto visual de aparición fluida
	orb.scale = Vector2.ZERO
	var tw := orb.create_tween()
	tw.tween_property(orb, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _realign_orbs() -> void:
	var count = active_orbs.size()
	if count <= 0:
		return
	var base_angle = active_orbs[0].angle if is_instance_valid(active_orbs[0]) else 0.0
	for i in range(count):
		if is_instance_valid(active_orbs[i]):
			active_orbs[i].angle = base_angle + i * (TAU / float(count))

func _update_active_orbs(delta: float) -> void:
	# Limpiar instancias destruidas
	active_orbs = active_orbs.filter(func(o): return is_instance_valid(o))
	for orb in active_orbs:
		orb.damage = attack_damage
		orb.orbit_speed = 5.6 if has_combo("orbita_veloz") else 2.8
		orb.update_orbit(global_position, delta)
		
	# Reaparición continua de orbes cada 1.5s hasta igualar las acumulaciones de Caótica
	if caotica_stacks > 0:
		if active_orbs.size() < caotica_stacks:
			caotica_respawn_timer -= delta
			if caotica_respawn_timer <= 0.0:
				caotica_respawn_timer = 0.75 if has_combo("orbita_veloz") else 1.5
				_spawn_single_orb()
		else:
			caotica_respawn_timer = 0.75 if has_combo("orbita_veloz") else 1.5

func on_enemy_killed() -> void:
	_add_streak_kill()
	if has_combo("sed_de_sangre"):
		_blood_kills += 1
		if _blood_kills >= 15:
			_blood_kills = 0
			if current_health < max_health and not is_dead:
				heal(1)
				HealEffect.create(self, 40.0, CardCombos.COMBOS["sed_de_sangre"]["color"])
	# Carta Codiciosa: gana +1 oro cada 6 bajas (-1 baja por nivel, mín. 2 bajas)
	if codiciosa_stacks > 0:
		codiciosa_kills += 1
		var needed_kills: int = max(2, 7 - codiciosa_stacks)
		if codiciosa_kills >= needed_kills:
			codiciosa_kills = 0
			add_gold(1)
			_spawn_codiciosa_coin_fx()
	# Vampiresa ahora genera corazones de vida recogibles en el suelo a través de combat_room.gd

func _spawn_codiciosa_coin_fx() -> void:
	if SoundManager:
		SoundManager.play_coin()
		
	var parent_node = get_parent()
	if not parent_node:
		return
		
	var container := Node2D.new()
	container.z_index = 50
	container.z_as_relative = false
	container.global_position = global_position + Vector2(0, -38.0)
	parent_node.add_child(container)
	
	# 1. Icono de moneda oficial centrado (sin texto numérico)
	var coin_sprite := Sprite2D.new()
	coin_sprite.texture = COIN_TEXTURE
	var coin_s: float = 0.09
	coin_sprite.scale = Vector2(coin_s, coin_s)
	coin_sprite.position = Vector2.ZERO
	container.add_child(coin_sprite)
	
	# 2. Animación de salto de moneda en el aire y giro de lámina
	container.scale = Vector2(0.4, 0.4)
	var tw := container.create_tween()
	# Elevación parabólica
	tw.parallel().tween_property(container, "position:y", container.position.y - 48.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Entrada de escala con rebote
	tw.parallel().tween_property(container, "scale", Vector2(1.2, 1.2), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(container, "scale", Vector2(1.0, 1.0), 0.10)
	
	# Giro como moneda lanzada al aire (scale.x oscilando en el sprite)
	var spin_tw := coin_sprite.create_tween()
	spin_tw.tween_property(coin_sprite, "scale:x", -coin_s, 0.12)
	spin_tw.tween_property(coin_sprite, "scale:x", coin_s, 0.12)
	spin_tw.tween_property(coin_sprite, "scale:x", -coin_s, 0.12)
	spin_tw.tween_property(coin_sprite, "scale:x", coin_s, 0.12)
	
	# Caída suave final y desvanecimiento
	tw.parallel().tween_property(container, "position:y", container.position.y - 36.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(container, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(container.queue_free)

func increase_move_speed(percent: float) -> void:
	move_speed += base_move_speed * percent

func reset_health() -> void:
	controls_enabled = true
	is_dead = false
	pact_kills_count = 0
	if is_pact_active:
		max_health = 1
		current_health = 1
	else:
		max_health = 3
		current_health = max_health
	shields = 0
	# Las monedas obtenidas durante las partidas se conservan permanentemente
	invulnerable_timer = 0.0
	vampiresa_cooldown_timer = 0.0
	attack_damage = 1
	bonus_projectiles = 0
	perforadora_stacks = 0
	rebote_stacks = 0
	ligera_stacks = 0
	move_speed = base_move_speed
	attack_speed_multiplier = 1.0
	attack_cooldown = base_attack_cooldown
	evasiva_chance = 0.0
	vampiresa_chance = 0.0
	codiciosa_stacks = 0
	codiciosa_kills = 0
	codiciosa_chance = 0.0
	codiciosa_gold_earned_in_room = 0
	suertuda_chance = 0.0
	cuidadosa_stacks = 0
	sabia_stacks = 0
	asustadiza_stacks = 0
	impoluta_stacks = 0
	impoluta_timer = 0.0
	impoluta_wave_radius = 0.0
	impoluta_wave_alpha = 0.0
	radioactiva_stacks = 0
	radioactiva_timer = 0.0
	radioactiva_pulse_anim = 0.0
	slow_timer = 0.0
	slow_factor = 1.0
	dash_timer = 0.0
	dash_cooldown_timer = 0.0
	_dash_invuln_timer = 0.0
	active_combos.clear()
	_burst_shots = 0
	_blood_kills = 0
	streak = 0
	streak_changed.emit(0)
	midas_buff_timer = 0.0
	aceleron_buff_timer = 0.0
	time_stop_buff_timer = 0.0
	vida_buff_timer = 0.0
	escudo_buff_timer = 0.0
	if _buff_glitter_particles:
		_buff_glitter_particles.emitting = false
	_trail_timer = 0.0
	_update_hitbox_size()
	queue_redraw()
	
	# Limpiar orbes activos
	for orb in active_orbs:
		if is_instance_valid(orb):
			orb.queue_free()
	active_orbs.clear()
	caotica_stacks = 0
	caotica_respawn_timer = 0.0
	defensiva_stacks = 0
	magnetica_stacks = 0
	
	last_damage_source = null
	last_damage_pos = Vector2.ZERO
	reset_camera_lookahead()
	
	_walk_anim_timer = 0.0
	_current_bob_y = 0.0
	_target_flip_x = 1.0
	_current_flip_x = 1.0
	_recoil_scale = Vector2.ONE
	if sprite:
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0
		sprite.scale = Vector2(-_base_sprite_scale, _base_sprite_scale)
		sprite.modulate = Color.WHITE
		sprite.visible = true
	health_changed.emit(current_health, max_health)
	shields_changed.emit(shields)
	gold_changed.emit(gold)

var _cached_aim_target: Node2D = null
var _last_aim_target_frame: int = -1

func get_aim_target() -> Node2D:
	if is_dead:
		return null
	var current_frame: int = Engine.get_process_frames()
	if current_frame == _last_aim_target_frame and is_instance_valid(_cached_aim_target) and not _cached_aim_target.is_queued_for_deletion():
		return _cached_aim_target
		
	_last_aim_target_frame = current_frame
	var enemies = get_tree().get_nodes_in_group("enemies")
	var nearest_enemy: Node2D = null
	var min_dist_sq: float = 99999999.0
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node2D and not enemy.is_queued_for_deletion():
			if "is_dead" in enemy and enemy.is_dead:
				continue
			var d_sq: float = global_position.distance_squared_to(enemy.global_position)
			if d_sq < min_dist_sq:
				min_dist_sq = d_sq
				nearest_enemy = enemy
	_cached_aim_target = nearest_enemy
	return nearest_enemy

func _update_camera_lookahead(delta: float) -> void:
	if not controls_enabled:
		return
	var cam: Camera2D = get_node_or_null("Camera2D")
	if not cam or cam.top_level:
		return
		
	var target_offset: Vector2 = Vector2.ZERO
	var target: Node2D = get_aim_target()
	
	if target and is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		var dist: float = to_target.length()
		if dist > 1.0:
			# Desplazamiento leve hacia el enemigo al que apunta el jugador
			var look_dist: float = clampf(dist * 0.15, 0.0, MAX_CAM_AIM_OFFSET)
			target_offset = to_target.normalized() * look_dist
			
	# Transición suave hacia el objetivo, o retorno suave al centro si no apunta a nadie
	_cam_aim_offset = _cam_aim_offset.lerp(target_offset, delta * CAM_AIM_LERP_SPEED)
	if _cam_aim_offset.length_squared() < 1.0 and target_offset == Vector2.ZERO:
		_cam_aim_offset = Vector2.ZERO
		
	cam.position = _cam_aim_offset

func reset_camera_lookahead() -> void:
	_cam_aim_offset = Vector2.ZERO
	var cam: Camera2D = get_node_or_null("Camera2D")
	if cam and not cam.top_level:
		cam.position = Vector2.ZERO

func _check_and_attack() -> void:
	var target = get_aim_target()
	if target and is_instance_valid(target) and global_position.distance_to(target.global_position) <= attack_range:
		attack_timer = attack_cooldown
		_shoot_projectile((target.global_position - global_position).normalized())
	elif Input.is_key_pressed(KEY_SPACE):
		attack_timer = attack_cooldown
		_shoot_projectile(last_facing_dir)

func _shoot_projectile(base_dir: Vector2) -> void:
	if base_dir == Vector2.ZERO:
		base_dir = Vector2.UP
		
	var total_projs = 1 + bonus_projectiles
	var base_angle = base_dir.angle()
	
	# Carta Entrópica: dispersión en arco / cono
	var angle_spread = deg_to_rad(14.0)
	var start_angle = base_angle - ((total_projs - 1) * angle_spread / 2.0)
	
	for i in range(total_projs):
		var cur_angle = start_angle + (i * angle_spread)
		var dir = Vector2(cos(cur_angle), sin(cur_angle))
		
		var proj: PlayerProjectile = projectile_scene.instantiate()
		proj.global_position = global_position + (dir * 28.0)
		proj.damage = attack_damage
		proj.pierce_count = perforadora_stacks
		proj.bounce_count = rebote_stacks
		proj.ramps_damage = has_combo("carambola")
		proj.set_projectile_variant(equipped_projectile)
		proj.set_target_direction(dir)
		get_parent().add_child(proj)
		
	if has_combo("rafaga_estelar"):
		_burst_shots += 1
		if _burst_shots >= 6:
			_burst_shots = 0
			_fire_star_burst()
		
	if SoundManager:
		SoundManager.play_shoot()
		
	if sprite:
		_recoil_scale = Vector2(1.22, 0.8)
		var tween := create_tween()
		tween.tween_property(self, "_recoil_scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_key_up = false
		_key_down = false
		_key_left = false
		_key_right = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		match code:
			KEY_W, KEY_UP:
				_key_up = event.pressed
			KEY_S, KEY_DOWN:
				_key_down = event.pressed
			KEY_A, KEY_LEFT:
				_key_left = event.pressed
			KEY_D, KEY_RIGHT:
				_key_right = event.pressed
			KEY_SPACE, KEY_SHIFT:
				if event.pressed:
					try_dash()

func _get_movement_input() -> Vector2:
	if is_dead or not controls_enabled:
		return Vector2.ZERO

	# 1. Comprobación combinada instantánea (eventos de ventana directos + sondeo por hardware)
	var is_up := _key_up or Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_UP)
	var is_down := _key_down or Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_DOWN)
	var is_left := _key_left or Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_LEFT)
	var is_right := _key_right or Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_RIGHT)

	# Auto-sincronización en caso de que una tecla se liberara fuera de la ventana
	if _key_up and not (Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_UP)):
		_key_up = false
		is_up = false
	if _key_down and not (Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_DOWN)):
		_key_down = false
		is_down = false
	if _key_left and not (Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_LEFT)):
		_key_left = false
		is_left = false
	if _key_right and not (Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_RIGHT)):
		_key_right = false
		is_right = false

	var key_dir := Vector2(
		(1.0 if is_right else 0.0) - (1.0 if is_left else 0.0),
		(1.0 if is_down else 0.0) - (1.0 if is_up else 0.0)
	)

	if key_dir != Vector2.ZERO:
		external_input_vector = Vector2.ZERO
		return key_dir.normalized()

	# 2. Joystick táctil en pantalla (para móvil o ratón cuando no se usa teclado)
	if external_input_vector.length() > 0.05:
		return external_input_vector.normalized()
		
	return Vector2.ZERO

## ------------------------------------------------------------------
## Dash (Espacio, Shift o el botón en pantalla)
## ------------------------------------------------------------------
func get_dash_cooldown() -> float:
	return DASH_COOLDOWN * (0.6 if has_combo("paso_fantasma") else 1.0)

func try_dash() -> bool:
	if is_dead or not controls_enabled or is_room_transitioning or dash_cooldown_timer > 0.0 or not is_physics_processing():
		return false
	var dir: Vector2 = _get_movement_input()
	_dash_dir = dir if dir != Vector2.ZERO else last_facing_dir
	dash_timer = DASH_TIME
	dash_cooldown_timer = get_dash_cooldown()
	_dash_invuln_timer = DASH_INVULNERABLE
	_dash_ghost_timer = 0.0
	_dash_hits.clear()
	_recoil_scale = Vector2(1.35, 0.72)
	create_tween().tween_property(self, "_recoil_scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	SmokeBurst.create_burst(get_parent(), global_position + Vector2(0, 30), Color(0.75, 0.95, 1.0, 0.8), 0.7, 6)
	if SoundManager:
		SoundManager.play_sound("shoot", 0.62, 3.0)
		SoundManager.vibrate_light()
	return true

func _update_dash(delta: float) -> void:
	dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	_dash_invuln_timer = maxf(0.0, _dash_invuln_timer - delta)
	if dash_timer <= 0.0:
		return
	dash_timer -= delta
	velocity = _dash_dir * (DASH_SPEED if dash_timer > 0.0 else move_speed)
	_dash_ghost_timer -= delta
	if _dash_ghost_timer <= 0.0:
		_dash_ghost_timer = 0.07 if GameSettings.is_performance_mode() else 0.028
		_spawn_trail_ghost()
	if has_combo("paso_fantasma"):
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is Node2D and not _dash_hits.has(enemy) and global_position.distance_to(enemy.global_position) <= (92.0 if enemy.get("is_boss") == true else 56.0):
				_dash_hits.append(enemy)
				enemy.take_damage(attack_damage * 2)
				StarBurst.create_burst(get_parent(), enemy.global_position, CardCombos.COMBOS["paso_fantasma"]["color"], 0.9, 5)

## ------------------------------------------------------------------
## Racha de bajas y combos
## ------------------------------------------------------------------
func _add_streak_kill() -> void:
	streak += 1
	var reward: int = KillStreak.get_reward(streak)
	if reward > 0:
		add_gold(reward)
		apply_screen_shake(2.5, 0.16)
	streak_changed.emit(streak)

func _break_streak() -> void:
	if streak <= 0:
		return
	var lost: int = streak
	streak = 0
	streak_broken.emit(lost)
	streak_changed.emit(0)

func has_combo(combo_id: String) -> bool:
	return active_combos.has(combo_id)

## card_manager.gd lo llama tras cada carta nueva
func refresh_combos(card_stacks: Dictionary) -> void:
	for id in CardCombos.get_active(card_stacks):
		if not active_combos.has(id):
			active_combos.append(id)
			combo_unlocked.emit(id)

func _fire_star_burst() -> void:
	for i in range(8):
		var dir := Vector2.from_angle(TAU * float(i) / 8.0 + 0.2)
		var proj: PlayerProjectile = projectile_scene.instantiate()
		proj.global_position = global_position + dir * 28.0
		proj.damage = attack_damage
		proj.pierce_count = perforadora_stacks
		proj.bounce_count = rebote_stacks
		proj.ramps_damage = has_combo("carambola")
		proj.set_projectile_variant(equipped_projectile)
		proj.set_target_direction(dir)
		get_parent().add_child(proj)
	StarBurst.create_burst(get_parent(), global_position, CardCombos.COMBOS["rafaga_estelar"]["color"], 1.1, 6)

func set_joystick_vector(vec: Vector2) -> void:
	if not controls_enabled:
		external_input_vector = Vector2.ZERO
		return
	external_input_vector = vec
