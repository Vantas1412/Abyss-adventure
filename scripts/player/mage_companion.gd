extends Node2D
class_name MageCompanion

## MageCompanion (Mini Mago)
## Mascota acompañante que sigue al jugador flotando a su lado.
## Canaliza un rayo láser mágico rotatorio que barre el área tratando de
## impactar a uno o más enemigos, infligiendo el 80% del daño del jugador
## (teniendo en cuenta las acumulaciones de la carta "Dañina").

const MAGE_TEX: Texture2D = preload("res://sprites/characters/mago.png")
const SHADOW_TEX: Texture2D = preload("res://sprites/particles/shadow.svg")
const StarBurst = preload("res://scripts/effects/star_burst.gd")

@export var follow_lerp_speed: float = 5.6
@export var detection_range: float = 850.0
@export var warning_duration: float = 0.35
@export var channel_duration: float = 1.2
@export var cooldown_duration: float = 2.4
@export var sweep_speed: float = 1.15 # ~75-80 grados de barrido en 1.2s
@export var max_beam_range: float = 1000.0

enum State {
	FOLLOWING,
	WARNING,
	CHANNELING
}

var _state: State = State.FOLLOWING
var _state_timer: float = 0.0
var _cooldown_timer: float = 0.6 # Primer ataque rápido tras spawnear
var _beam_angle: float = 0.0
var _sweep_dir: float = 1.0 # 1.0 horario, -1.0 antihorario
var _current_beam_endpoint: Vector2 = Vector2.ZERO
var _hit_cooldowns: Dictionary = {} # enemy (Node2D) -> float timer

var player_ref: Player = null
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null

var _base_scale: float = 0.23
var _current_flip_x: float = -1.0
var _target_flip_x: float = -1.0
var _float_timer: float = 0.0
var _pulse_timer: float = 0.0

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

	# 2. Sprite del mini mago
	_sprite = Sprite2D.new()
	_sprite.name = "MageSprite"
	_sprite.texture = MAGE_TEX
	_sprite.scale = Vector2(-_base_scale, _base_scale)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.z_index = 1
	_sprite.z_as_relative = false
	add_child(_sprite)

func set_player(player: Player) -> void:
	player_ref = player
	if is_instance_valid(player_ref):
		global_position = player_ref.global_position + Vector2(-50.0, -30.0)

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
	_pulse_timer += delta

	# Actualizar cooldowns individuales de impacto
	var keys_to_remove: Array = []
	for enemy in _hit_cooldowns.keys():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			keys_to_remove.append(enemy)
		else:
			_hit_cooldowns[enemy] -= delta
			if _hit_cooldowns[enemy] <= 0.0:
				keys_to_remove.append(enemy)
	for k in keys_to_remove:
		_hit_cooldowns.erase(k)

	match _state:
		State.FOLLOWING:
			_process_following(delta)
		State.WARNING:
			_process_warning(delta)
		State.CHANNELING:
			_process_channeling(delta)

	# Posición de la sombra en el suelo
	if _shadow:
		var shadow_y: float = player_ref.global_position.y + 36.0 if _state == State.FOLLOWING else global_position.y + 22.0
		_shadow.global_position = Vector2(global_position.x, shadow_y)
		_shadow.visible = visible and not player_ref.is_dead

	if _state == State.WARNING or _state == State.CHANNELING:
		queue_redraw()

func _process_following(delta: float) -> void:
	var facing_dir: float = player_ref._current_flip_x
	if facing_dir == 0.0:
		facing_dir = 1.0

	var target_offset := Vector2(-50.0 * facing_dir, -30.0)
	target_offset.y += sin(_float_timer * 3.6) * 4.5
	var target_pos: Vector2 = player_ref.global_position + target_offset

	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_lerp_speed * delta))
	_update_flip_direction(Vector2(facing_dir, 0.0), delta)

	if _sprite:
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		if not player_ref.is_in_safe_zone and not player_ref.is_room_transitioning:
			var candidates = _get_enemies_in_range()
			if not candidates.is_empty():
				_start_warning(candidates)

func _get_enemies_in_range() -> Array[Node2D]:
	var list: Array[Node2D] = []
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue
		if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
			continue
		var d = global_position.distance_to(enemy.global_position)
		if d <= detection_range:
			list.append(enemy)
	return list

func _start_warning(candidates: Array[Node2D]) -> void:
	_state = State.WARNING
	_state_timer = warning_duration

	# Elegir un objetivo inicial
	var primary_target: Node2D = candidates.pick_random()
	var to_primary: Vector2 = (primary_target.global_position - global_position).normalized()
	var base_angle: float = to_primary.angle()

	# Determinar dirección de barrido: si hay otros enemigos, barrer hacia ellos
	_sweep_dir = 1.0 if randf() < 0.5 else -1.0
	if candidates.size() > 1:
		var second_target = candidates.pick_random()
		if second_target != primary_target:
			var to_second: Vector2 = (second_target.global_position - global_position).normalized()
			var angle_diff = wrapf(to_second.angle() - base_angle, -PI, PI)
			if abs(angle_diff) > 0.05:
				_sweep_dir = signf(angle_diff)

	# Empezar con un ligero desfase hacia atrás del barrido para cruzar al enemigo principal
	var start_offset = -_sweep_dir * (sweep_speed * channel_duration * 0.35)
	_beam_angle = base_angle + start_offset

	var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
	_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)

	_update_flip_direction(beam_dir, 1.0)
	if _sprite:
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color(2.4, 1.2, 3.2, 1.0), 0.12)
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.20)

	if SoundManager:
		SoundManager.play_robot_reload(false)

func _process_warning(delta: float) -> void:
	_state_timer -= delta

	var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
	_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)
	_update_flip_direction(beam_dir, delta * 8.0)

	if _sprite:
		var pre_shake = randf_range(-1.2, 1.2) * (1.0 - (_state_timer / warning_duration))
		_sprite.position = Vector2(pre_shake, pre_shake)

	if _state_timer <= 0.0:
		_start_channeling()

func _start_channeling() -> void:
	_state = State.CHANNELING
	_state_timer = channel_duration
	_hit_cooldowns.clear()

	if SoundManager:
		SoundManager.play_laser(false)
		SoundManager.vibrate_light()

func _process_channeling(delta: float) -> void:
	_state_timer -= delta

	# Rotar el láser en la dirección de barrido para golpear a uno o más objetivos
	_beam_angle += _sweep_dir * sweep_speed * delta

	var beam_dir = Vector2(cos(_beam_angle), sin(_beam_angle))
	_current_beam_endpoint = _calculate_beam_endpoint(beam_dir)
	_update_flip_direction(beam_dir, delta * 6.0)

	# Temblor mágico del sprite mientras emite energía
	if _sprite:
		_sprite.position = Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		_sprite.rotation = deg_to_rad(randf_range(-3.5, 3.5))

	# Verificar impactos con enemigos a lo largo del rayo
	_check_beam_hits()

	if _state_timer <= 0.0:
		_finish_channeling()

func _finish_channeling() -> void:
	_state = State.FOLLOWING
	_cooldown_timer = cooldown_duration
	_current_beam_endpoint = Vector2.ZERO
	if _sprite:
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0
		var tw := create_tween()
		tw.tween_property(_sprite, "scale", Vector2(_base_scale * _current_flip_x, _base_scale), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()

func _calculate_beam_endpoint(beam_dir: Vector2) -> Vector2:
	var ray_target = global_position + (beam_dir * max_beam_range)
	var closest_pt = ray_target
	var min_dist = max_beam_range

	# Colisión con muros y obstáculos (capa física 1)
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

	return closest_pt

func _check_beam_hits() -> void:
	if not is_instance_valid(player_ref):
		return

	var p1 = global_position
	var p2 = _current_beam_endpoint
	var beam_len = p1.distance_to(p2)
	if beam_len < 5.0:
		return

	var damage_val: int = _get_mage_damage()
	var enemies = get_tree().get_nodes_in_group("enemies")

	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue
		if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
			continue

		# Si ya fue golpeado recientemente durante este barrido, respetar intervalo de tick
		if _hit_cooldowns.has(enemy) and _hit_cooldowns[enemy] > 0.0:
			continue

		var closest_pt = Geometry2D.get_closest_point_to_segment(enemy.global_position, p1, p2)
		var dist_to_beam = enemy.global_position.distance_to(closest_pt)

		# Ancho del rayo de impacto (~28 px de margen de colisión)
		if dist_to_beam <= 28.0:
			_hit_cooldowns[enemy] = 0.38 # Intervalo entre golpes consecutivos si el rayo sigue sobre él

			if enemy.has_method("take_damage"):
				enemy.take_damage(damage_val)

			# Efectos de impacto mágico (estallido de chispas violetas)
			if get_parent():
				StarBurst.create_burst(get_parent(), enemy.global_position, Color(0.85, 0.40, 1.0, 1.0), 0.70, 5)

			if SoundManager:
				SoundManager.play_projectile_hit()
				SoundManager.vibrate_light()

## 80% del daño del héroe (incluyendo todas las acumulaciones de la carta Dañina)
func _get_mage_damage() -> int:
	if not is_instance_valid(player_ref):
		return 1
	return maxi(1, int(round(float(player_ref.attack_damage) * 0.80)))

func _update_flip_direction(dir: Vector2, delta: float) -> void:
	# mago.png mira a la izquierda de forma nativa; escala negativa (-1.0) mira a la derecha
	if dir.x > 0.05:
		_target_flip_x = -1.0 # Mirar derecha
	elif dir.x < -0.05:
		_target_flip_x = 1.0  # Mirar izquierda

	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 14.0)

	if _sprite:
		_sprite.scale.x = _base_scale * _current_flip_x
		_sprite.scale.y = _base_scale

func _draw() -> void:
	if _current_beam_endpoint == Vector2.ZERO:
		return

	var local_end = to_local(_current_beam_endpoint)

	if _state == State.WARNING:
		# Línea de aviso fina y pulsante en tonos magenta
		var pulse = (sin(_pulse_timer * 22.0) + 1.0) * 0.5
		var col = Color(0.95, 0.25, 1.0, 0.30 + (pulse * 0.45))
		draw_line(Vector2.ZERO, local_end, col, 2.0)
		draw_circle(Vector2.ZERO, 7.0 + pulse * 4.0, Color(0.85, 0.35, 1.0, 0.55))
		draw_circle(local_end, 5.0, col)

	elif _state == State.CHANNELING:
		# 1. Resplandor exterior magenta/violeta
		draw_line(Vector2.ZERO, local_end, Color(0.55, 0.1, 0.95, 0.35), 24.0)
		# 2. Haz de energía brillante intermedio
		draw_line(Vector2.ZERO, local_end, Color(0.85, 0.35, 1.0, 0.85), 12.0)
		# 3. Núcleo blanco caliente central
		draw_line(Vector2.ZERO, local_end, Color(1.0, 1.0, 1.0, 0.95), 4.0)

		# Orbes de origen en el mini mago
		draw_circle(Vector2.ZERO, 13.0, Color(0.85, 0.4, 1.0, 0.9))
		draw_circle(Vector2.ZERO, 7.0, Color(1.0, 1.0, 1.0, 1.0))

		# Destello de impacto contra el extremo / muro
		draw_circle(local_end, 15.0, Color(0.95, 0.35, 1.0, 0.8))
		draw_circle(local_end, 8.0, Color(1.0, 1.0, 1.0, 0.95))
