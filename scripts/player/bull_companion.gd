extends Node2D
class_name BullCompanion

## BullCompanion (Mini Toro)
## Mascota acompañante que sigue al jugador.
## Carga contra un enemigo al azar (distinto al que ataca el jugador), impacta
## causando daño en un mini radio (200% del daño de ataque del jugador)
## y regresa aturdido hacia el jugador.

const BULL_TEX: Texture2D = preload("res://sprites/characters/toro.png")
const SHADOW_TEX: Texture2D = preload("res://sprites/particles/shadow.svg")
const SMOKE_TEX: Texture2D = preload("res://sprites/particles/part_smoke.png")
const STAR_TEX: Texture2D = preload("res://sprites/particles/star.png")
const ExplosionEffect = preload("res://scripts/effects/explosion_effect.gd")
const StarBurst = preload("res://scripts/effects/star_burst.gd")

@export var follow_lerp_speed: float = 6.0
@export var detection_range: float = 850.0
@export var charge_speed: float = 580.0
@export var return_speed: float = 340.0
@export var impact_blast_radius: float = 70.0

enum State {
	FOLLOWING,
	PREPARING,
	CHARGING,
	RETURNING_STUNNED
}

var _state: State = State.FOLLOWING
var _state_timer: float = 0.0
var _charge_cooldown: float = 0.5 # Primer ataque rápido tras spawn

var player_ref: Player = null
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null

var _base_scale: float = 0.22
var _current_flip_x: float = -1.0
var _target_flip_x: float = -1.0

var _charge_dir: Vector2 = Vector2.RIGHT
var _target_enemy: Node2D = null
var _float_timer: float = 0.0
var _dizzy_spin_angle: float = 0.0
var _stun_wobble_time: float = 0.0
var _dust_timer: float = 0.0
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

	# 2. Sprite del mini toro (escala reducida y volteo suave)
	_sprite = Sprite2D.new()
	_sprite.name = "BullSprite"
	_sprite.texture = BULL_TEX
	_sprite.scale = Vector2(-_base_scale, _base_scale)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.z_index = 1
	_sprite.z_as_relative = false
	add_child(_sprite)

func set_player(player: Player) -> void:
	player_ref = player
	if is_instance_valid(player_ref):
		global_position = player_ref.global_position + Vector2(-48.0, -28.0)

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
		State.PREPARING:
			_process_preparing(delta)
		State.CHARGING:
			_process_charging(delta)
		State.RETURNING_STUNNED:
			_process_returning_stunned(delta)

	# Sombra anclada en el suelo
	if _shadow:
		var shadow_y: float = player_ref.global_position.y + 36.0 if _state == State.FOLLOWING else global_position.y + 18.0
		_shadow.global_position = Vector2(global_position.x, shadow_y)
		_shadow.visible = visible and not player_ref.is_dead

	if _state == State.RETURNING_STUNNED:
		queue_redraw()

func _process_following(delta: float) -> void:
	var facing_dir: float = player_ref._current_flip_x
	if facing_dir == 0.0:
		facing_dir = 1.0

	var target_offset := Vector2(-48.0 * facing_dir, -28.0)
	target_offset.y += sin(_float_timer * 3.8) * 4.0
	var target_pos: Vector2 = player_ref.global_position + target_offset

	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_lerp_speed * delta))

	# Orientación: mira hacia donde mira el jugador
	_update_flip_direction(Vector2(facing_dir, 0.0), delta)

	# Cooldown para buscar objetivo y embestir
	_charge_cooldown -= delta
	if _charge_cooldown <= 0.0:
		if not player_ref.is_in_safe_zone and not player_ref.is_room_transitioning:
			var target = _select_target_enemy()
			if is_instance_valid(target):
				_start_preparing(target)

func _start_preparing(target: Node2D) -> void:
	_target_enemy = target
	_charge_dir = (target.global_position - global_position).normalized()
	_state = State.PREPARING
	_state_timer = 0.22 # Anticipación rápida y ágil de raspado de suelo

	# Sonido robótico de preparación para embestir
	if SoundManager:
		SoundManager.play_robot_action(false, 1)

func _process_preparing(delta: float) -> void:
	_state_timer -= delta

	# Apunta firmemente en la dirección de embestida
	if is_instance_valid(_target_enemy):
		_charge_dir = (_target_enemy.global_position - global_position).normalized()
	_update_flip_direction(_charge_dir, delta * 3.0)

	# Temblor y raspado de cascos hacia atrás
	if _sprite:
		_sprite.position = Vector2(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0))
		_sprite.rotation = deg_to_rad(sin(_float_timer * 35.0) * 8.0)

	_dust_timer += delta
	if _dust_timer >= 0.08:
		_dust_timer = 0.0
		_spawn_dust(global_position + Vector2(0, 14))

	if _state_timer <= 0.0:
		_start_charging()

func _start_charging() -> void:
	_state = State.CHARGING
	_state_timer = 0.75 # Máximo tiempo de embestida antes de impacto o freno
	if is_instance_valid(_target_enemy):
		_charge_dir = (_target_enemy.global_position - global_position).normalized()

	if _sprite:
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0

func _process_charging(delta: float) -> void:
	_state_timer -= delta

	# Movimiento veloz hacia el objetivo
	global_position += _charge_dir * charge_speed * delta

	# Orientación y deformación de carrera alargada
	_update_flip_direction(_charge_dir, delta * 5.0)
	if _sprite:
		_sprite.scale.x = _base_scale * _current_flip_x * 1.25 * _squish_scale.x
		_sprite.scale.y = _base_scale * 0.82 * _squish_scale.y
		_sprite.rotation = sin(_float_timer * 18.0) * 0.08

	# Estela de polvo de carrera
	_dust_timer += delta
	if _dust_timer >= 0.06:
		_dust_timer = 0.0
		_spawn_dust(global_position + Vector2(0, 12))

	# Comprobación de impacto con enemigos
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy is Node2D:
			if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
				continue
			if global_position.distance_to(enemy.global_position) <= 30.0:
				_trigger_impact(enemy.global_position, _charge_dir)
				return

	# Si se agota el tiempo máximo de carrera sin impactar, frena con estallido
	if _state_timer <= 0.0:
		_trigger_impact(global_position, _charge_dir)

func _trigger_impact(impact_pos: Vector2, hit_dir: Vector2) -> void:
	# 1. Efectos visuales de explosión compacta y estrellas
	ExplosionEffect.create_explosion(get_parent(), impact_pos, 0.65, true)
	StarBurst.create_burst(get_parent(), impact_pos, Color(1.0, 0.88, 0.25, 1.0), 0.85, 6)

	# 2. Sonido y texto flotante Bonk
	if SoundManager:
		SoundManager.play_robot_action(false, 2)
		SoundManager.play_projectile_hit()
		SoundManager.vibrate_light()
	_spawn_bonk_text(impact_pos)

	# 3. Daño en mini radio (200% del daño del héroe)
	var bull_damage: int = maxi(1, int(round(float(player_ref.attack_damage) * 2.0)))
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy is Node2D:
			if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
				continue
			var d: float = impact_pos.distance_to(enemy.global_position)
			if d <= impact_blast_radius:
				if enemy.has_method("take_damage"):
					enemy.take_damage(bull_damage)
				if enemy is CharacterBody2D:
					var push_dir: Vector2 = (enemy.global_position - impact_pos).normalized()
					if push_dir == Vector2.ZERO:
						push_dir = hit_dir
					enemy.velocity += push_dir * 140.0

	# 4. Pasar a estado de regreso aturdido
	_state = State.RETURNING_STUNNED
	_state_timer = 1.0 # Máximo tiempo mareado (1.0 segundo)
	_dizzy_spin_angle = 0.0
	_stun_wobble_time = 0.0

	# Deformación squash de rebote
	_squish_scale = Vector2(0.65, 1.35)
	var tw := create_tween()
	tw.tween_property(self, "_squish_scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process_returning_stunned(delta: float) -> void:
	_state_timer -= delta
	_dizzy_spin_angle += delta * 18.0
	_stun_wobble_time += delta * 12.0

	var to_player := (player_ref.global_position - global_position).normalized()
	var dist_to_player: float = global_position.distance_to(player_ref.global_position)

	# Movimiento ágil en suave zigzag de regreso
	var perp := Vector2(-to_player.y, to_player.x) * sin(_stun_wobble_time) * 16.0
	global_position += (to_player * return_speed + perp) * delta

	# Animación de aturdimiento tipo moneda giratoria tambaleante
	if _sprite:
		var spin_x: float = cos(_dizzy_spin_angle)
		var wobble_tilt: float = sin(_dizzy_spin_angle * 0.5) * deg_to_rad(16.0)
		_sprite.scale.x = _base_scale * spin_x * _squish_scale.x
		_sprite.scale.y = _base_scale * (1.0 + 0.12 * abs(sin(_dizzy_spin_angle))) * _squish_scale.y
		_sprite.rotation = wobble_tilt

	# Cuando llega de vuelta cerca del héroe o termina el segundo de aturdimiento, se despabila
	if dist_to_player <= 58.0 or _state_timer <= 0.0:
		_recover_from_stun()

func _recover_from_stun() -> void:
	_state = State.FOLLOWING
	_charge_cooldown = 0.9 # Recarga ágil (0.9s) antes de la siguiente embestida
	if SoundManager:
		SoundManager.play_robot_reload(false)
	if _sprite:
		_sprite.rotation = 0.0
		_sprite.position = Vector2.ZERO
		var tw := create_tween()
		tw.tween_property(_sprite, "scale", Vector2(_base_scale * _current_flip_x, _base_scale), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()

func _update_flip_direction(dir: Vector2, delta: float) -> void:
	# toro.png mira a la izquierda de forma nativa; escala negativa (-1.0) mira a la derecha
	if dir.x > 0.05:
		_target_flip_x = -1.0 # Mirar derecha
	elif dir.x < -0.05:
		_target_flip_x = 1.0  # Mirar izquierda

	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)

	if _sprite and _state != State.RETURNING_STUNNED:
		_sprite.scale.x = _base_scale * _current_flip_x * _squish_scale.x
		_sprite.scale.y = _base_scale * _squish_scale.y

func _select_target_enemy() -> Node2D:
	var enemies = get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return null

	var candidates: Array[Node2D] = []
	var fallback_target: Node2D = null
	var fallback_min_dist: float = 999999.0
	var any_valid_enemy: Node2D = null

	var player_target: Node2D = null
	if is_instance_valid(player_ref) and player_ref.has_method("get_aim_target"):
		player_target = player_ref.get_aim_target()

	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue
		if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
			continue

		any_valid_enemy = enemy
		var d: float = global_position.distance_to(enemy.global_position)
		if d <= detection_range:
			# Filtrar para no atacar al mismo enemigo que apunta el jugador
			if enemy != player_target:
				candidates.append(enemy)
			elif d < fallback_min_dist:
				fallback_min_dist = d
				fallback_target = enemy

	# 1. Prioridad: Enemigo al azar diferente al del jugador dentro del rango
	if not candidates.is_empty():
		return candidates.pick_random()

	# 2. Respaldo: El objetivo del jugador si es el único en rango
	if is_instance_valid(fallback_target):
		return fallback_target

	# 3. Respaldo global: Cualquier enemigo vivo si están fuera del rango normal
	return any_valid_enemy

func _spawn_bonk_text(pos: Vector2) -> void:
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return
	var label := Label.new()
	label.text = "¡Bonk!"
	label.top_level = true
	label.global_position = pos + Vector2(-22, -26)
	label.z_index = 10
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.25))
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02, 1.0))
	label.add_theme_constant_override("outline_size", 4)
	parent_node.add_child(label)

	var tw := label.create_tween()
	tw.parallel().tween_property(label, "global_position:y", label.global_position.y - 22.0, 0.5)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.5)
	tw.tween_callback(label.queue_free)

func _spawn_dust(pos: Vector2) -> void:
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return
	var dust := Sprite2D.new()
	dust.texture = SMOKE_TEX
	dust.scale = Vector2(0.20, 0.20)
	dust.modulate = Color(1.0, 0.92, 0.75, 0.6)
	dust.global_position = pos + Vector2(randf_range(-3, 3), randf_range(-2, 2))
	dust.z_index = 0
	parent_node.add_child(dust)

	var tw := dust.create_tween()
	tw.parallel().tween_property(dust, "scale", Vector2(0.04, 0.04), 0.35)
	tw.parallel().tween_property(dust, "modulate:a", 0.0, 0.35)
	tw.tween_callback(dust.queue_free)

func _draw() -> void:
	# Estrellitas orbitales de mareo sobre la cabeza del mini toro
	if _state == State.RETURNING_STUNNED:
		var star_count: int = 3
		var orbit_rad: float = 12.0
		var center := Vector2(0, -14)
		for i in range(star_count):
			var angle: float = _dizzy_spin_angle * 1.5 + float(i) * (TAU / float(star_count))
			var star_pos := center + Vector2(cos(angle) * orbit_rad, sin(angle) * (orbit_rad * 0.38))
			draw_circle(star_pos, 2.5, Color(1.0, 0.92, 0.35, 0.95))
			draw_circle(star_pos, 1.2, Color(1.0, 1.0, 0.85, 1.0))
