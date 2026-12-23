extends EnemyBase
class_name InvocadorEnemy

## INVOCADOR: se mantiene lejos y llama esbirros en un círculo de invocación. Al eliminarlo,
## todos sus esbirros desaparecen con él.

const CORAL: Color = Color(1.0, 0.55, 0.36)
const ESBIRRO: PackedScene = preload("res://scenes/enemies/esbirro_enemy.tscn")
const CAST_TIME: float = 1.1

@export var summon_cooldown: float = 5.0

var _summon_timer: float = 1.6
var _cast_timer: float = 0.0
var _spots: Array[Vector2] = []
var _minions: Array[Node2D] = []
var _strafe_sign: float = 1.0
var _strafe_timer: float = 2.0
var _spin: float = 0.0

func _on_difficulty_set() -> void:
	move_speed = 84.0 if is_normal_mode else 104.0
	summon_cooldown = 6.0 if is_normal_mode else 4.6

func is_casting() -> bool:
	return _cast_timer > 0.0

func _get_max_minions() -> int:
	return (5 if is_miniboss else 3) + (0 if is_normal_mode else 1)

func get_living_minions() -> int:
	_minions = _minions.filter(func(m): return is_instance_valid(m) and not m._is_dying)
	return _minions.size()

func _start_cast() -> void:
	var count: int = mini(3 if is_miniboss else 2, _get_max_minions() - get_living_minions())
	if count <= 0:
		_summon_timer = 1.0
		return
	_spots.clear()
	var room := _get_room()
	var base: float = randf() * TAU
	for i in range(count):
		var spot: Vector2 = global_position + Vector2.from_angle(base + TAU * float(i) / float(count)) * 78.0
		if room and not room._is_point_safe_from_walls(room.to_local(spot), 34.0):
			spot = global_position
		_spots.append(spot)
	_cast_timer = CAST_TIME
	if SoundManager:
		SoundManager.play_robot_reload(true)

func _finish_cast() -> void:
	for spot in _spots:
		var m: EsbirroEnemy = ESBIRRO.instantiate()
		m.setup(self, 1 + int(float(max_health) * 0.18), is_normal_mode)
		m.set_room_shape(_room_bounds, _room_polygon)
		get_parent().add_child(m)
		m.global_position = spot
		m.reset_physics_interpolation()
		_minions.append(m)
		StarBurst.create_burst(get_parent(), spot, CORAL, 0.8, 4)
	_spots.clear()
	_summon_timer = summon_cooldown
	_punch(Vector2(1.2, 1.2), 0.3)
	if SoundManager:
		SoundManager.play_enemy_attack()

func _physics_process(delta: float) -> void:
	var player := _get_player()
	_spin += delta
	if not player or not is_instance_valid(player):
		_move_towards(Vector2.ZERO, 0.0, delta)
		_update_sprite(delta)
		return
	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	_face(dir.x)
	if is_casting():
		_move_towards(Vector2.ZERO, 0.0, delta)
		_cast_timer -= delta
		if _cast_timer <= 0.0:
			_finish_cast()
		_update_sprite(delta, 11.0, 4.0)
		return
	_strafe_timer -= delta
	if _strafe_timer <= 0.0 or is_on_wall():
		_strafe_timer = randf_range(1.6, 3.0)
		_strafe_sign *= -1.0
	var lateral: Vector2 = dir.orthogonal() * _strafe_sign
	var desired: Vector2 = lateral
	if to_player.length() < 300.0:
		desired = -dir * 0.9 + lateral * 0.45
	elif to_player.length() > 480.0:
		desired = dir * 0.7 + lateral * 0.5
	desired = (desired.normalized() + _get_wall_avoidance_vector() * 1.1 + _get_separation_vector() * 0.45).normalized()
	_move_towards(desired, move_speed, delta, 700.0)
	_summon_timer -= delta
	if _summon_timer <= 0.0:
		_start_cast()
	_update_sprite(delta, 3.2, 7.0)

func _draw() -> void:
	super._draw()
	if not is_casting():
		return
	var k: float = 1.0 - _cast_timer / CAST_TIME
	for spot in _spots:
		draw_rune(self, to_local(spot) + Vector2(0, 14), 34.0 * lerpf(0.4, 1.0, k), _spin * 3.0, CORAL, 0.35 + 0.65 * k)

## Círculo de invocación (también lo usa el jefe)
static func draw_rune(canvas: CanvasItem, pos: Vector2, r: float, spin: float, color: Color, alpha: float) -> void:
	canvas.draw_set_transform(pos, 0.0, Vector2(1.0, 0.62))
	canvas.draw_circle(Vector2.ZERO, r, Color(color, 0.20 * alpha))
	canvas.draw_arc(Vector2.ZERO, r, 0.0, TAU, 30, Color(color, alpha), 3.0)
	for t in range(2):
		var pts := PackedVector2Array()
		for i in range(4):
			pts.append(Vector2.from_angle(spin * (1.0 if t == 0 else -1.0) + float(i) * TAU / 3.0) * r * 0.86)
		canvas.draw_polyline(pts, Color(color.lightened(0.4), alpha), 2.2)
	canvas.draw_set_transform(Vector2.ZERO)
