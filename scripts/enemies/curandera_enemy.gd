extends EnemyBase
class_name CuranderaEnemy

## CURANDERA: se mantiene lejos y cura al aliado más herido. Si recibe un golpe
## mientras canaliza, la curación se corta. Sin nadie a quien curar, dispara lento.
## Como minijefe cura a la vez a todos los heridos que tenga cerca.

const MINT: Color = Color(0.35, 1.0, 0.74)
const CHANNEL_TIME: float = 0.9

@export var heal_radius: float = 330.0
@export var heal_cooldown: float = 3.0
@export var shot_cooldown: float = 2.8

var _heal_timer: float = 1.5
var _shot_timer: float = 2.4
var _channel_timer: float = 0.0
var _targets: Array[Node2D] = []
var _strafe_sign: float = 1.0
var _strafe_timer: float = 2.0
var _beam_time: float = 0.0

func _on_ready() -> void:
	_strafe_sign = 1.0 if randf() > 0.5 else -1.0

func _get_base_health() -> int:
	return 1 if is_normal_mode else 2

func _on_difficulty_set() -> void:
	move_speed = 100.0 if is_normal_mode else 122.0
	heal_cooldown = 3.6 if is_normal_mode else 2.6
	shot_cooldown = 3.4 if is_normal_mode else 2.6

func is_channeling() -> bool:
	return _channel_timer > 0.0

func _is_hurt(e: Node) -> bool:
	return e != self and is_instance_valid(e) and e.is_in_group("enemies") and "current_health" in e and "max_health" in e \
		and int(e.current_health) > 0 and int(e.current_health) < int(e.max_health)

func _find_targets() -> Array[Node2D]:
	var hurt: Array[Node2D] = []
	for e in get_parent().get_children():
		if e is Node2D and _is_hurt(e) and global_position.distance_to(e.global_position) <= heal_radius:
			hurt.append(e)
	hurt.sort_custom(func(a, b): return float(a.current_health) / float(a.max_health) < float(b.current_health) / float(b.max_health))
	return hurt if is_miniboss else hurt.slice(0, 1)

func _on_damaged() -> void:
	if is_channeling():
		_channel_timer = 0.0
		_targets.clear()
		_heal_timer = heal_cooldown * 0.7
		StarBurst.create_burst(get_parent(), global_position, MINT, 0.8, 4)

func _finish_heal() -> void:
	for t in _targets:
		if not _is_hurt(t):
			continue
		var amount: int = 1 + int(float(t.max_health) * 0.12)
		if t.has_method("heal"):
			t.heal(amount)
		else:
			t.current_health = mini(int(t.max_health), int(t.current_health) + amount)
			var bar: ProgressBar = t.get_node_or_null("HPBar")
			if bar:
				bar.value = t.current_health
		HealEffect.create(t, 50.0 if t.get("is_miniboss") == true else 34.0)
	if SoundManager:
		SoundManager.play_sound("card", 1.5, -4.0)
	_targets.clear()
	_heal_timer = heal_cooldown
	_punch(Vector2(0.88, 1.18), 0.3)

func _physics_process(delta: float) -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_move_towards(Vector2.ZERO, 0.0, delta)
		_update_sprite(delta)
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist: float = to_player.length()
	var dir: Vector2 = to_player.normalized()
	_beam_time += delta

	if is_channeling():
		# Quieta mientras cura: es el momento de interrumpirla
		_move_towards(Vector2.ZERO, 0.0, delta)
		_targets = _targets.filter(func(t): return _is_hurt(t))
		if _targets.is_empty():
			_channel_timer = 0.0
			_heal_timer = 0.8
		else:
			_face(_targets[0].global_position.x - global_position.x)
			_channel_timer -= delta
			if _channel_timer <= 0.0:
				_finish_heal()
		_update_sprite(delta, 10.0, 3.0)
		return

	_strafe_timer -= delta
	if _strafe_timer <= 0.0 or is_on_wall():
		_strafe_timer = randf_range(1.6, 3.0)
		_strafe_sign *= -1.0
	var lateral: Vector2 = dir.orthogonal() * _strafe_sign
	var desired: Vector2 = lateral
	if dist < 330.0:
		desired = -dir * 0.9 + lateral * 0.45
	elif dist > 500.0:
		desired = dir * 0.7 + lateral * 0.5
	desired = (desired.normalized() + _get_wall_avoidance_vector() * 1.1 + _get_separation_vector() * 0.45).normalized()
	_move_towards(desired, move_speed, delta, 700.0)
	_face(dir.x)

	_heal_timer -= delta
	_shot_timer -= delta
	if _heal_timer <= 0.0:
		_targets = _find_targets()
		if _targets.is_empty():
			_heal_timer = 0.35
			if _shot_timer <= 0.0:
				_shoot(dir)
		else:
			_channel_timer = CHANNEL_TIME
			if SoundManager:
				SoundManager.play_robot_reload(true)
	_update_sprite(delta, 3.5, 7.0)

func _shoot(dir: Vector2) -> void:
	_shot_timer = shot_cooldown
	_punch(Vector2(1.2, 1.2), 0.25)
	_fire_at(dir, 190.0 if is_normal_mode else 230.0, 1.25 if is_miniboss else 1.0)
	if SoundManager:
		SoundManager.play_enemy_attack()

func _draw() -> void:
	super._draw()
	if not is_channeling():
		return
	var k: float = 1.0 - _channel_timer / CHANNEL_TIME
	var from := Vector2(0, -4)
	draw_arc(Vector2(0, 6), 46.0 * (1.5 if is_miniboss else 1.0), -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(MINT, 0.85), 3.0)
	for t in _targets:
		if not is_instance_valid(t):
			continue
		var to: Vector2 = to_local(t.global_position)
		var span: Vector2 = to - from
		var side: Vector2 = span.normalized().orthogonal()
		var pts := PackedVector2Array()
		for i in range(17):
			var f: float = float(i) / 16.0
			pts.append(from + span * f + side * sin(f * 9.0 - _beam_time * 11.0) * 5.0 * sin(f * PI))
		draw_polyline(pts, Color(MINT, 0.22), 11.0)
		draw_polyline(pts, Color(MINT.lightened(0.35), 0.5 + 0.45 * k), 3.0)
		for i in range(3):
			var f: float = fposmod(_beam_time * 0.9 + float(i) / 3.0, 1.0)
			HealEffect.draw_cross(self, from + span * f, 5.5, Color(1.0, 1.0, 1.0, sin(f * PI)))
