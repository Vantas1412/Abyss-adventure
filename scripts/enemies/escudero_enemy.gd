extends EnemyBase
class_name EscuderoEnemy

## ESCUDERO: los disparos que dan en su escudo le hacen la mitad de daño y vuelven hacia
## quien disparó. Gira despacio, así que se le puede rodear, y tras cada embestida baja la
## guardia un momento. Explosiones, orbes, auras y golpes por detrás le hacen daño completo.

enum State { ADVANCE, PREPARE, BASH, RECOVER }

const VIOLET: Color = Color(0.66, 0.48, 1.0, 1.0)
const BASH_RANGE: float = 190.0
const PREPARE_TIME: float = 0.6
const BASH_TIME: float = 0.42
const SHIELD_DAMAGE_FACTOR: float = 0.5

@export var turn_speed: float = 1.25 # rad/s con los que el escudo sigue al jugador
@export var bash_speed: float = 470.0
@export var recover_time: float = 1.4

var state: State = State.ADVANCE
var shield_angle: float = PI * 0.5
var _state_timer: float = 0.0
var _bash_cooldown: float = 1.0
var _bash_hit: bool = false
var _shield_damage: float = 0.0 # fracción de daño acumulada en el escudo
var _return_cooldown: float = 0.0
var _guard: float = 1.0 # 1 = escudo arriba, 0 = guardia baja

@onready var shield: Sprite2D = $Shield

func _on_ready() -> void:
	var player := _get_player()
	if player:
		shield_angle = (player.global_position - global_position).angle()
	_update_shield()

func _on_difficulty_set() -> void:
	move_speed = 92.0 if is_normal_mode else 112.0
	turn_speed = 0.8 if is_normal_mode else 1.2
	recover_time = 1.9 if is_normal_mode else 1.4
	bash_speed = 400.0 if is_normal_mode else 470.0

func _on_miniboss_set() -> void:
	turn_speed += 0.2

func is_guard_up() -> bool:
	return state != State.RECOVER

func _get_half_arc() -> float:
	return deg_to_rad(72.0 if is_miniboss else 62.0)

func is_blocking_from(from_pos: Vector2) -> bool:
	return is_guard_up() and absf(angle_difference(shield_angle, (from_pos - global_position).angle())) <= _get_half_arc()

## Lo llama player_projectile.gd con la posición del impacto
func take_damage_from(amount: int, from_pos: Vector2) -> void:
	if _is_dying:
		return
	if is_blocking_from(from_pos):
		_block(amount, from_pos)
	else:
		take_damage(amount)

func _block(amount: int, from_pos: Vector2) -> void:
	var dir: Vector2 = (from_pos - global_position).normalized()
	StarBurst.create_burst(get_parent(), global_position + dir * (58.0 if is_miniboss else 42.0), VIOLET, 0.75, 4)
	if SoundManager:
		SoundManager.play_sound("projectile_hit", randf_range(1.7, 1.9), -2.0)
	if shield:
		shield.modulate = Color(2.4, 2.4, 2.4, shield.modulate.a)
		create_tween().tween_property(shield, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)
	velocity -= dir * 60.0
	# Devuelve el disparo, más lento; con ráfagas o cadencia alta solo vuelve una parte
	if _return_cooldown <= 0.0:
		_return_cooldown = 0.3 if is_normal_mode else 0.18
		_fire_at.call_deferred(dir, 215.0 if is_normal_mode else 270.0)
	_shield_damage += float(amount) * SHIELD_DAMAGE_FACTOR
	if _shield_damage >= 1.0:
		var hit: int = int(_shield_damage)
		_shield_damage -= float(hit)
		take_damage(hit)

func _physics_process(delta: float) -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_move_towards(Vector2.ZERO, 0.0, delta)
		_update_sprite(delta)
		return

	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	_state_timer -= delta
	_return_cooldown -= delta

	match state:
		State.ADVANCE:
			_bash_cooldown -= delta
			shield_angle = rotate_toward(shield_angle, dir.angle(), turn_speed * delta)
			_face(dir.x)
			var desired: Vector2 = (dir + _get_separation_vector() * 0.5 + _get_wall_avoidance_vector() * 0.6).normalized()
			_move_towards(desired, move_speed, delta)
			var facing: bool = absf(angle_difference(shield_angle, dir.angle())) < 0.5
			if _bash_cooldown <= 0.0 and facing and to_player.length() <= BASH_RANGE:
				state = State.PREPARE
				_state_timer = PREPARE_TIME
				if SoundManager:
					SoundManager.play_robot_reload(true)
		State.PREPARE:
			# Retrocede un poco mientras carga: aviso claro antes de embestir
			shield_angle = rotate_toward(shield_angle, dir.angle(), turn_speed * 0.6 * delta)
			_move_towards(-Vector2.from_angle(shield_angle), 45.0, delta)
			if _state_timer <= 0.0:
				state = State.BASH
				_state_timer = BASH_TIME
				_bash_hit = false
				_punch(Vector2(1.25, 0.82), 0.3)
				if SoundManager:
					SoundManager.play_enemy_attack()
		State.BASH:
			velocity = Vector2.from_angle(shield_angle) * bash_speed
			move_and_slide()
			if not _bash_hit and to_player.length() <= (74.0 if is_miniboss else 60.0):
				_bash_hit = true
				if player.has_method("take_damage"):
					player.take_damage(1, self)
			if _state_timer <= 0.0 or is_on_wall() or _bash_hit:
				state = State.RECOVER
				_state_timer = recover_time
		State.RECOVER:
			_move_towards(Vector2.ZERO, 0.0, delta, 1100.0)
			if _state_timer <= 0.0:
				state = State.ADVANCE
				_bash_cooldown = 1.6 if is_normal_mode else 1.1
				shield_angle = dir.angle()

	_guard = move_toward(_guard, 1.0 if is_guard_up() else 0.0, delta * 6.0)
	_update_shield()
	_update_sprite(delta, 9.0 if state == State.RECOVER else 4.0, 2.0 if state == State.RECOVER else 4.0)

func _update_shield() -> void:
	if not shield:
		return
	var size: float = 1.45 if is_miniboss else 1.0
	var dir := Vector2.from_angle(shield_angle)
	var reach: float = lerpf(20.0, 38.0, _guard)
	if state == State.PREPARE:
		reach -= 7.0 * (1.0 - _state_timer / PREPARE_TIME)
	elif state == State.BASH:
		reach += 8.0
	shield.position = Vector2(dir.x * reach, dir.y * reach * 0.9 + 4.0 + (1.0 - _guard) * 14.0) * size
	shield.rotation = shield_angle + (1.0 - _guard) * 0.55
	shield.scale = Vector2(0.44, 0.44) * size * lerpf(0.72, 1.0, _guard)
	shield.self_modulate.a = lerpf(0.4, 1.0, _guard)
	# Detrás del cuerpo cuando mira hacia arriba
	shield.z_index = 0 if dir.y > -0.35 else -1

func _draw() -> void:
	super._draw()
	if state == State.PREPARE:
		var t: float = clampf(1.0 - _state_timer / PREPARE_TIME, 0.04, 1.0)
		var dir := Vector2.from_angle(shield_angle)
		var side: Vector2 = dir.orthogonal() * (30.0 if is_miniboss else 22.0)
		var tip: Vector2 = dir * bash_speed * BASH_TIME
		draw_colored_polygon(PackedVector2Array([side, side * 0.8 + tip * t, -side * 0.8 + tip * t, -side]), Color(VIOLET, 0.10 + 0.16 * t))
		draw_line(side, side * 0.8 + tip * t, Color(VIOLET, 0.55), 2.0)
		draw_line(-side, -side * 0.8 + tip * t, Color(VIOLET, 0.55), 2.0)
	elif state == State.RECOVER:
		# Marcas de cansancio: indican que ahora se le puede golpear de frente
		for i in range(3):
			var a: float = _bob_time * 0.45 + float(i) * TAU / 3.0
			var p := Vector2(cos(a) * 24.0, sin(a) * 7.0 - 40.0) * (1.5 if is_miniboss else 1.0)
			draw_circle(p, 3.2, Color(1.0, 0.92, 0.45, 0.95))
