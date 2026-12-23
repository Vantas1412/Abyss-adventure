extends Node2D
class_name ExplosiveCompanion

## ExplosiveCompanion (Mini Explosivo)
## Mascota acompañante que sigue al jugador.
## Al detectar enemigos, inicia una cuenta regresiva con pitidos ("fuse beep"),
## se lanza en picada explosiva como cohete kamikaze contra los enemigos,
## detona infligiendo 200% del daño del héroe en un área considerable con efectos y textos cómic,
## y regresa aturdido/mareado con estrellitas giratorias a recargar junto al jugador.

const EXPLOSIVE_TEX: Texture2D = preload("res://sprites/characters/explosivo.png")
const SHADOW_TEX: Texture2D = preload("res://sprites/particles/shadow.svg")
const SMOKE_TEX: Texture2D = preload("res://sprites/particles/part_smoke.png")
const STAR_TEX: Texture2D = preload("res://sprites/particles/star.png")
const ExplosionEffect = preload("res://scripts/effects/explosion_effect.gd")
const StarBurst = preload("res://scripts/effects/star_burst.gd")

@export var follow_lerp_speed: float = 5.8
@export var detection_range: float = 750.0
@export var dive_speed: float = 620.0
@export var return_speed: float = 330.0
@export var blast_radius: float = 85.0
@export var attack_damage_multiplier: float = 2.0
@export var recharge_cooldown: float = 4.5

enum State {
	FOLLOWING,
	ARMING_COUNTDOWN,
	DIVING,
	RETURNING_RECHARGE
}

var _state: State = State.FOLLOWING
var _state_timer: float = 0.0
var _cooldown_timer: float = 0.6 # Primer ataque rápido tras spawnear
var _pulse_count: int = 0
var _last_pulse_idx: int = -1

var player_ref: Player = null
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null

var _base_scale: float = 0.22
var _current_flip_x: float = -1.0
var _target_flip_x: float = -1.0
var _float_timer: float = 0.0

var _target_pos: Vector2 = Vector2.ZERO
var _target_enemy: Node2D = null
var _dive_dir: Vector2 = Vector2.RIGHT
var _dive_elapsed: float = 0.0
var _smoke_timer: float = 0.0

var _dizzy_spin_angle: float = 0.0
var _stun_wobble_time: float = 0.0
var _squish_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	z_index = 1
	z_as_relative = false
	top_level = true
	_setup_visuals()

func _setup_visuals() -> void:
	# 1. Sombra suave en el suelo
	_shadow = Sprite2D.new()
	_shadow.name = "MiniShadow"
	_shadow.texture = SHADOW_TEX
	_shadow.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_shadow.scale = Vector2(0.11, 0.11)
	_shadow.top_level = true
	_shadow.z_index = 0
	_shadow.z_as_relative = false
	add_child(_shadow)

	# 2. Sprite del mini explosivo
	_sprite = Sprite2D.new()
	_sprite.name = "ExplosiveSprite"
	_sprite.texture = EXPLOSIVE_TEX
	_sprite.scale = Vector2(-_base_scale, _base_scale)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.z_index = 1
	_sprite.z_as_relative = false
	add_child(_sprite)

func set_player(player: Player) -> void:
	player_ref = player
	if is_instance_valid(player_ref):
		global_position = player_ref.global_position + Vector2(-52.0, -30.0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player_ref):
		return

	if player_ref.is_dead:
		visible = false
		if _shadow:
			_shadow.visible = false
		return
	else:
		visible = true

	_float_timer += delta

	match _state:
		State.FOLLOWING:
			_process_following(delta)
		State.ARMING_COUNTDOWN:
			_process_arming_countdown(delta)
		State.DIVING:
			_process_diving(delta)
		State.RETURNING_RECHARGE:
			_process_returning_recharge(delta)

	# Sombra anclada en el suelo
	if _shadow:
		var shadow_y: float = player_ref.global_position.y + 36.0 if _state == State.FOLLOWING else global_position.y + 18.0
		_shadow.global_position = Vector2(global_position.x, shadow_y)
		_shadow.visible = visible and not player_ref.is_dead

	if _state == State.RETURNING_RECHARGE:
		queue_redraw()

func _process_following(delta: float) -> void:
	var facing_dir: float = player_ref._current_flip_x
	if facing_dir == 0.0:
		facing_dir = 1.0

	var target_offset := Vector2(-52.0 * facing_dir, -30.0)
	target_offset.y += sin(_float_timer * 3.8) * 4.0
	var target_pos: Vector2 = player_ref.global_position + target_offset

	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_lerp_speed * delta))

	_update_flip_direction(Vector2(facing_dir, 0.0), delta)

	# Enfriamiento para buscar objetivo y detonar
	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		if not player_ref.is_in_safe_zone and not player_ref.is_room_transitioning:
			var target = _select_target_enemy()
			if is_instance_valid(target):
				_start_arming_countdown(target)

func _start_arming_countdown(target: Node2D) -> void:
	_target_enemy = target
	_target_pos = target.global_position
	_state = State.ARMING_COUNTDOWN
	_state_timer = 0.90 # 3 pulsaciones de 0.30s
	_pulse_count = 3
	_last_pulse_idx = -1

	# Orientar hacia el objetivo
	var to_target: Vector2 = (_target_pos - global_position).normalized()
	_update_flip_direction(to_target, 1.0)

func _process_arming_countdown(delta: float) -> void:
	_state_timer -= delta

	# Actualizar posición objetivo si el enemigo sigue vivo
	if is_instance_valid(_target_enemy) and not _target_enemy.is_queued_for_deletion():
		_target_pos = _target_enemy.global_position

	var elapsed: float = 0.90 - _state_timer
	var pulse_idx: int = int(elapsed / 0.30)

	if pulse_idx != _last_pulse_idx and pulse_idx < _pulse_count:
		_last_pulse_idx = pulse_idx
		if SoundManager:
			SoundManager.play_fuse_beep(pulse_idx)

		# Rebote elástico e iluminación al ritmo de la mecha
		if _sprite:
			var tw := create_tween()
			tw.tween_property(_sprite, "scale", Vector2(_base_scale * 1.35 * _current_flip_x, _base_scale * 1.35), 0.08)
			tw.parallel().tween_property(_sprite, "modulate", Color(1.8, 0.45, 0.35, 1.0), 0.08)
			tw.tween_property(_sprite, "scale", Vector2(_base_scale * _current_flip_x, _base_scale), 0.14)
			tw.parallel().tween_property(_sprite, "modulate", Color.WHITE, 0.14)

	if _state_timer <= 0.0:
		_start_diving()

func _start_diving() -> void:
	_state = State.DIVING
	_dive_elapsed = 0.0
	_smoke_timer = 0.0

	if is_instance_valid(_target_enemy) and not _target_enemy.is_queued_for_deletion():
		_target_pos = _target_enemy.global_position

	_dive_dir = (_target_pos - global_position).normalized()
	if _dive_dir == Vector2.ZERO:
		_dive_dir = Vector2.RIGHT * -_current_flip_x

	if _sprite:
		_sprite.rotation = _dive_dir.angle() if _current_flip_x < 0.0 else _dive_dir.angle() + PI

func _process_diving(delta: float) -> void:
	_dive_elapsed += delta
	_smoke_timer += delta

	# Guiado suave hacia la posición objetivo
	if is_instance_valid(_target_enemy) and not _target_enemy.is_queued_for_deletion():
		_target_pos = _target_enemy.global_position
		_dive_dir = _dive_dir.lerp((_target_pos - global_position).normalized(), delta * 8.0).normalized()

	global_position += _dive_dir * dive_speed * delta

	if _sprite:
		_sprite.rotation = _dive_dir.angle() if _current_flip_x < 0.0 else _dive_dir.angle() + PI

	# Estela de humo de cohete
	if _smoke_timer >= 0.04:
		_smoke_timer = 0.0
		_spawn_smoke_trail(global_position)

	# Impacto por proximidad o límite de tiempo
	var dist: float = global_position.distance_to(_target_pos)
	if dist <= 30.0 or _dive_elapsed >= 1.25:
		_explode()
		return

	# Chequeo de colisión cercana con cualquier enemigo en la trayectoria
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node2D and not enemy.is_queued_for_deletion():
			if "is_dead" in enemy and enemy.is_dead:
				continue
			if global_position.distance_to(enemy.global_position) <= 24.0:
				_explode()
				return

func _explode() -> void:
	var impact_pos: Vector2 = global_position
	var parent_node := get_parent()
	if not parent_node:
		parent_node = self

	# 1. Efecto visual de explosión con onda expansiva
	ExplosionEffect.create_explosion(parent_node, impact_pos, blast_radius / 65.0, false)
	StarBurst.create_burst(parent_node, impact_pos, Color(1.0, 0.82, 0.22, 1.0), 1.25, 14)

	# 2. Sonido e impacto acústico / vibración
	if SoundManager:
		SoundManager.play_explosion()
		SoundManager.vibrate_heavy()

	if is_instance_valid(player_ref) and player_ref.has_method("apply_screen_shake"):
		player_ref.apply_screen_shake(2.8, 0.16)

	# 3. Texto cómic ("¡BOOM!", "¡BAM!", "¡KABOOM!")
	_spawn_comic_boom_text(impact_pos)

	# 4. Daño de área (200% del daño del héroe) y retroceso expansivo
	if is_instance_valid(player_ref):
		var blast_damage: int = maxi(1, int(round(float(player_ref.attack_damage) * attack_damage_multiplier)))
		var enemies = get_tree().get_nodes_in_group("enemies")

		for enemy in enemies:
			if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
				continue
			if "is_dead" in enemy and enemy.is_dead:
				continue
			if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
				continue

			var d: float = impact_pos.distance_to(enemy.global_position)
			if d <= blast_radius:
				if enemy.has_method("take_damage"):
					enemy.take_damage(blast_damage)

				if enemy is CharacterBody2D:
					var push_dir: Vector2 = (enemy.global_position - impact_pos).normalized()
					if push_dir == Vector2.ZERO:
						push_dir = _dive_dir
					enemy.velocity += push_dir * 220.0

	# 5. Pasar a estado de recarga aturdido
	_state = State.RETURNING_RECHARGE
	_state_timer = 1.1 # Tiempo máximo aturdido
	_dizzy_spin_angle = 0.0
	_stun_wobble_time = 0.0

	if _sprite:
		_sprite.rotation = 0.0
		_sprite.modulate = Color.WHITE

	# Rebote elástico
	_squish_scale = Vector2(0.65, 1.35)
	var tw := create_tween()
	tw.tween_property(self, "_squish_scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process_returning_recharge(delta: float) -> void:
	_state_timer -= delta
	_dizzy_spin_angle += delta * 18.0
	_stun_wobble_time += delta * 12.0

	var to_player := (player_ref.global_position - global_position).normalized()
	var dist_to_player: float = global_position.distance_to(player_ref.global_position)

	# Movimiento en zigzag de regreso hacia el jugador
	var perp := Vector2(-to_player.y, to_player.x) * sin(_stun_wobble_time) * 16.0
	global_position += (to_player * return_speed + perp) * delta

	# Animación de aturdimiento tipo moneda giratoria
	if _sprite:
		var spin_x: float = cos(_dizzy_spin_angle)
		var wobble_tilt: float = sin(_dizzy_spin_angle * 0.5) * deg_to_rad(16.0)
		_sprite.scale.x = _base_scale * spin_x * _squish_scale.x
		_sprite.scale.y = _base_scale * (1.0 + 0.12 * abs(sin(_dizzy_spin_angle))) * _squish_scale.y
		_sprite.rotation = wobble_tilt

	# Al acercarse al jugador o vencer el temporizador, se recupera
	if dist_to_player <= 42.0 or _state_timer <= 0.0:
		_state = State.FOLLOWING
		_cooldown_timer = recharge_cooldown
		if SoundManager:
			SoundManager.play_robot_reload(false)
		if _sprite:
			_sprite.rotation = 0.0
			_sprite.position = Vector2.ZERO
			_sprite.scale = Vector2(_base_scale * _current_flip_x, _base_scale)

func _update_flip_direction(dir: Vector2, delta: float) -> void:
	if dir.x > 0.05:
		_target_flip_x = -1.0
	elif dir.x < -0.05:
		_target_flip_x = 1.0

	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)

	if _sprite and _state != State.DIVING and _state != State.RETURNING_RECHARGE:
		_sprite.scale.x = _base_scale * _current_flip_x
		_sprite.scale.y = _base_scale

func _select_target_enemy() -> Node2D:
	var enemies = get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return null

	var candidates: Array[Node2D] = []
	var player_target: Node2D = null
	if is_instance_valid(player_ref) and player_ref.has_method("get_aim_target"):
		player_target = player_ref.get_aim_target()

	var fallback_target: Node2D = null
	var min_dist: float = 999999.0

	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue
		if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
			continue

		var d: float = global_position.distance_to(enemy.global_position)
		if d <= detection_range:
			if enemy != player_target:
				candidates.append(enemy)
			if d < min_dist:
				min_dist = d
				fallback_target = enemy

	# Priorizar objetivos distintos al del jugador
	if not candidates.is_empty():
		return candidates.pick_random()

	return fallback_target

func _spawn_comic_boom_text(pos: Vector2) -> void:
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return

	var words = ["¡BOOM!", "¡BAM!", "¡KABOOM!"]
	var chosen_word: String = words.pick_random()

	var label := Label.new()
	label.text = chosen_word
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.top_level = true
	label.z_index = 10
	label.global_position = pos + Vector2(-36, -38)
	label.add_theme_font_size_override("font_size", 20)
	# Amarillo/naranja explosivo con borde oscuro
	label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.22, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.28, 0.06, 0.02, 1.0))
	label.add_theme_constant_override("outline_size", 6)
	label.pivot_offset = Vector2(36, 16)
	label.scale = Vector2.ZERO

	parent_node.add_child(label)

	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector2(1.3, 1.3), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2.ONE, 0.06)
	tw.parallel().tween_property(label, "global_position:y", label.global_position.y - 30.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "rotation", deg_to_rad(randf_range(-12.0, 12.0)), 0.55)
	tw.tween_interval(0.18)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.25)
	tw.tween_callback(label.queue_free)

func _spawn_smoke_trail(pos: Vector2) -> void:
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return
	var dust := Sprite2D.new()
	dust.texture = SMOKE_TEX
	dust.scale = Vector2(0.18, 0.18)
	dust.modulate = Color(1.0, 0.85, 0.5, 0.7)
	dust.global_position = pos + Vector2(randf_range(-3, 3), randf_range(-3, 3))
	dust.z_index = 0
	dust.top_level = true
	parent_node.add_child(dust)

	var tw := dust.create_tween()
	tw.parallel().tween_property(dust, "scale", Vector2(0.04, 0.04), 0.32)
	tw.parallel().tween_property(dust, "modulate:a", 0.0, 0.32)
	tw.tween_callback(dust.queue_free)

func _draw() -> void:
	# Estrellitas orbitales de mareo sobre la cabeza mientras recarga
	if _state == State.RETURNING_RECHARGE:
		var star_count: int = 3
		var orbit_rad: float = 12.0
		var center := Vector2(0, -14)
		for i in range(star_count):
			var angle: float = _dizzy_spin_angle * 1.5 + float(i) * (TAU / float(star_count))
			var star_pos := center + Vector2(cos(angle) * orbit_rad, sin(angle) * (orbit_rad * 0.38))
			draw_circle(star_pos, 2.5, Color(1.0, 0.92, 0.35, 0.95))
			draw_circle(star_pos, 1.2, Color(1.0, 1.0, 0.85, 1.0))
