extends Node2D
class_name GunnerCompanion

## GunnerCompanion (Mini Artillero)
## Mascota acompañante que sigue al jugador flotando a su lado.
## Al detectar enemigos, traza una línea láser táctica de fijación y
## dispara una ráfaga rápida de 3 proyectiles aliados con dispersión ligera.

const GUNNER_TEX: Texture2D = preload("res://sprites/characters/artillero.png")
const SHADOW_TEX: Texture2D = preload("res://sprites/particles/shadow.svg")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/combat/player_projectile.tscn")

@export var follow_lerp_speed: float = 5.4
@export var detection_range: float = 680.0
@export var burst_cooldown: float = 2.8
@export var burst_interval: float = 0.12
@export var aim_duration: float = 0.35
@export var burst_count: int = 3

enum State {
	FOLLOWING,
	AIMING,
	BURSTING
}

var _state: State = State.FOLLOWING
var _cooldown_timer: float = 0.8 # Primer ataque rápido al spawnear
var _aim_timer: float = 0.0
var _burst_shots_left: int = 0
var _burst_timer: float = 0.0

var player_ref: Player = null
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null

var _base_scale: float = 0.23
var _current_flip_x: float = -1.0
var _target_flip_x: float = -1.0
var _recoil_scale: Vector2 = Vector2.ONE
var _float_timer: float = 0.0

var _target_enemy: Node2D = null
var _aim_dir: Vector2 = Vector2.RIGHT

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

	# 2. Sprite del mini artillero
	_sprite = Sprite2D.new()
	_sprite.name = "GunnerSprite"
	_sprite.texture = GUNNER_TEX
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
		State.AIMING:
			_process_aiming(delta)
		State.BURSTING:
			_process_bursting(delta)

	# Sombra en el suelo
	if _shadow:
		var shadow_y: float = player_ref.global_position.y + 36.0 if _state == State.FOLLOWING else global_position.y + 22.0
		_shadow.global_position = Vector2(global_position.x, shadow_y)
		_shadow.visible = visible and not player_ref.is_dead

	if _state == State.AIMING:
		queue_redraw()

func _process_following(delta: float) -> void:
	var facing_dir: float = player_ref._current_flip_x
	if facing_dir == 0.0:
		facing_dir = 1.0

	var target_offset := Vector2(-52.0 * facing_dir, -30.0)
	target_offset.y += sin(_float_timer * 3.6) * 4.5
	var target_pos: Vector2 = player_ref.global_position + target_offset

	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_lerp_speed * delta))
	_update_flip_direction(Vector2(facing_dir, 0.0), delta)

	if _sprite:
		_sprite.scale = Vector2(_base_scale * _current_flip_x * _recoil_scale.x, _base_scale * _recoil_scale.y)

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		if not player_ref.is_in_safe_zone and not player_ref.is_room_transitioning:
			var target = _find_target_enemy()
			if is_instance_valid(target):
				_start_aiming(target)

func _find_target_enemy() -> Node2D:
	var enemies = get_tree().get_nodes_in_group("enemies")
	var closest: Node2D = null
	var min_dist: float = detection_range

	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue
		if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
			continue
		var d = global_position.distance_to(enemy.global_position)
		if d < min_dist:
			min_dist = d
			closest = enemy

	return closest

func _start_aiming(target: Node2D) -> void:
	_target_enemy = target
	_aim_dir = (_target_enemy.global_position - global_position).normalized()
	_state = State.AIMING
	_aim_timer = aim_duration

	_update_flip_direction(_aim_dir, 1.0)
	if SoundManager:
		SoundManager.play_robot_reload(false)

	if _sprite:
		var tw := create_tween()
		tw.tween_property(_sprite, "modulate", Color(2.0, 2.3, 3.0, 1.0), 0.10)
		tw.tween_property(_sprite, "modulate", Color.WHITE, 0.20)

func _process_aiming(delta: float) -> void:
	_aim_timer -= delta

	if is_instance_valid(_target_enemy) and not _target_enemy.is_queued_for_deletion():
		if not ("is_dead" in _target_enemy and _target_enemy.is_dead):
			_aim_dir = (_target_enemy.global_position - global_position).normalized()
	_update_flip_direction(_aim_dir, delta * 8.0)

	if _aim_timer <= 0.0:
		_start_burst()

func _start_burst() -> void:
	_state = State.BURSTING
	_burst_shots_left = burst_count
	_burst_timer = 0.0
	queue_redraw()

func _process_bursting(delta: float) -> void:
	_burst_timer -= delta
	if _burst_timer <= 0.0:
		_burst_timer = burst_interval
		_burst_shots_left -= 1
		_fire_burst_shot()

		if _burst_shots_left <= 0:
			_finish_burst()

func _fire_burst_shot() -> void:
	if not is_instance_valid(player_ref):
		return

	# Re-apuntar al enemigo si sigue vivo
	if is_instance_valid(_target_enemy) and not _target_enemy.is_queued_for_deletion():
		if not ("is_dead" in _target_enemy and _target_enemy.is_dead):
			_aim_dir = (_target_enemy.global_position - global_position).normalized()

	# Ligera dispersión balística en la ráfaga
	var spread = deg_to_rad(randf_range(-5.0, 5.0))
	var shot_dir = _aim_dir.rotated(spread)
	_update_flip_direction(shot_dir, 1.0)

	# Daño por disparo: 40% del daño del jugador (con cartas de daño acumuladas), mín 1
	var bullet_damage: int = maxi(1, int(round(float(player_ref.attack_damage) * 0.40)))

	var proj: PlayerProjectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = global_position + (shot_dir * 18.0)
	proj.damage = bullet_damage
	proj.pierce_count = 0
	proj.bounce_count = 0
	proj.scale = Vector2(0.42, 0.42)
	proj.set_target_direction(shot_dir)

	if proj.has_method("set_projectile_variant") and "equipped_projectile" in player_ref:
		proj.set_projectile_variant(player_ref.equipped_projectile)

	var parent_node: Node = get_parent()
	if parent_node:
		parent_node.add_child(proj)

	if SoundManager:
		SoundManager.play_robot_action(false, 2)

	# Retroceso visual por disparo
	_recoil_scale = Vector2(1.26, 0.76)
	var tw := create_tween()
	tw.tween_property(self, "_recoil_scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _finish_burst() -> void:
	_state = State.FOLLOWING
	_cooldown_timer = burst_cooldown
	_target_enemy = null
	if _sprite:
		_sprite.rotation = 0.0

func _update_flip_direction(dir: Vector2, delta: float) -> void:
	# artillero.png mira a la izquierda nativamente; escala negativa (-1.0) mira a la derecha
	if dir.x > 0.05:
		_target_flip_x = -1.0 # Mirar derecha
	elif dir.x < -0.05:
		_target_flip_x = 1.0  # Mirar izquierda

	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 14.0)

	if _sprite:
		_sprite.scale.x = _base_scale * _current_flip_x * _recoil_scale.x
		_sprite.scale.y = _base_scale * _recoil_scale.y

func _draw() -> void:
	# Láser táctico de fijación azul/cian durante el apuntado
	if _state == State.AIMING:
		var reach = 300.0
		if is_instance_valid(_target_enemy):
			reach = global_position.distance_to(_target_enemy.global_position)
		var local_end = _aim_dir * reach
		var pulse = (sin(Time.get_ticks_msec() * 0.03) + 1.0) * 0.5
		var col = Color(0.2, 0.8, 1.0, 0.45 + pulse * 0.4)
		draw_line(Vector2.ZERO, local_end, col, 1.8)
		draw_circle(local_end, 4.0, col)
