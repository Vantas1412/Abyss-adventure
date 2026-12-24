extends EnemyBase
class_name TopoEnemy

## TOPO: se entierra, persigue al jugador bajo el suelo (no se le puede golpear) y sale
## con el taladro donde estaba el jugador, tras un aviso marcado en el piso.

enum State { SURFACE, DIG, BURIED, WARNING, EMERGE }

const LIME: Color = Color(0.86, 1.0, 0.25)
const DIRT: Color = Color(0.40, 0.31, 0.25)
const DIG_TIME: float = 0.45
const MAX_BURIED_TIME: float = 2.4

@export var burrow_speed: float = 270.0
@export var surface_time: float = 2.3
@export var warning_time: float = 0.75

var state: State = State.SURFACE
var _state_timer: float = 1.2
var _dig: float = 0.0 # 0 = fuera, 1 = enterrado
var _trail: Array[Dictionary] = []
var _trail_step: float = 0.0
var _hidden_nodes: Array[CanvasItem] = []

@onready var mound: Sprite2D = $Mound
@onready var ground: Node2D = $Ground

func _on_ready() -> void:
	ground.draw.connect(_draw_ground)
	mound.visible = false
	for n in ["HPBar", "MinibossCrown", "MinibossAura", "EliteTrait"]:
		var node := get_node_or_null(n) as CanvasItem
		if node:
			_hidden_nodes.append(node)
	_state_timer = randf_range(0.9, 1.7)

func _on_difficulty_set() -> void:
	move_speed = 48.0 if is_normal_mode else 62.0
	burrow_speed = 230.0 if is_normal_mode else 285.0
	surface_time = 2.9 if is_normal_mode else 2.1
	warning_time = 0.95 if is_normal_mode else 0.72

func get_emerge_radius() -> float:
	return 112.0 if is_miniboss else 80.0

func is_buried() -> bool:
	return state == State.BURIED or state == State.WARNING

## Lo consultan las mascotas para soltar el objetivo mientras está bajo tierra
func can_take_damage() -> bool:
	return not is_buried()

func _set_buried(buried: bool) -> void:
	# Fuera del grupo "enemies" nadie le apunta ni le daña mientras está bajo tierra
	if buried:
		remove_from_group("enemies")
	else:
		add_to_group("enemies")
	collision_layer = 0 if buried else 2
	collision_mask = 1 if buried else 3
	sprite.visible = not buried
	mound.visible = buried
	for n in _hidden_nodes:
		if is_instance_valid(n):
			n.visible = not buried

func _physics_process(delta: float) -> void:
	if is_buried():
		# Al no estar en el grupo, respeta aquí el bufo de detener el tiempo
		var room := _get_room()
		if room and room.get("_time_stop_active") == true:
			return
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_move_towards(Vector2.ZERO, 0.0, delta)
		_update_sprite(delta)
		return
	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	_state_timer -= delta

	match state:
		State.SURFACE:
			_face(dir.x)
			var desired: Vector2 = (dir + _get_separation_vector() * 0.6 + _get_wall_avoidance_vector() * 0.8).normalized()
			_move_towards(desired, move_speed, delta)
			_try_contact_damage(player, delta)
			if _state_timer <= 0.0:
				state = State.DIG
				_state_timer = DIG_TIME
				_dirt_burst(1.0)
				if SoundManager:
					SoundManager.play_robot_action(true, 2)
		State.DIG:
			_move_towards(Vector2.ZERO, 0.0, delta, 1200.0)
			_dig = 1.0 - clampf(_state_timer / DIG_TIME, 0.0, 1.0)
			if _state_timer <= 0.0:
				_dig = 1.0
				_set_buried(true)
				state = State.BURIED
				_state_timer = MAX_BURIED_TIME
		State.BURIED:
			var desired: Vector2 = (dir + _get_wall_avoidance_vector() * 0.35).normalized()
			_move_towards(desired, burrow_speed, delta, 900.0)
			_add_trail(delta)
			if to_player.length() < 26.0 or _state_timer <= 0.0:
				state = State.WARNING
				_state_timer = warning_time
				velocity = Vector2.ZERO
				if SoundManager:
					SoundManager.play_fuse_beep(1)
		State.WARNING:
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_emerge(player)
		State.EMERGE:
			_move_towards(Vector2.ZERO, 0.0, delta)
			_dig = clampf(_state_timer / 0.22, 0.0, 1.0)
			if _state_timer <= 0.0:
				_dig = 0.0
				state = State.SURFACE
				_state_timer = surface_time

	for p in _trail:
		p.life -= delta
	while not _trail.is_empty() and _trail[0].life <= 0.0:
		_trail.pop_front()
	_update_sprite(delta, 5.0, 3.0)
	# Se hunde girando el taladro hacia el suelo
	sprite.rotation = -_dig * 0.5 * _current_flip_x
	sprite.position.y += _dig * 20.0
	sprite.scale *= Vector2(1.0 - _dig * 0.35, 1.0 - _dig * 0.75)
	var size: float = _base_scale.y / 0.375
	mound.scale = Vector2(0.5, 0.5 + 0.06 * sin(_bob_time * 5.0)) * size
	mound.position = Vector2(sin(_bob_time * 9.0) * (2.5 if state == State.WARNING else 0.8), 16.0 * size)
	ground.queue_redraw()

func _emerge(player: Node2D) -> void:
	state = State.EMERGE
	_state_timer = 0.22
	_set_buried(false)
	_punch(Vector2(0.78, 1.4), 0.35)
	_dirt_burst(1.7)
	if SoundManager:
		SoundManager.play_explosion()
	_contact_damage_cooldown = 0.7
	if global_position.distance_to(player.global_position) <= get_emerge_radius() and player.has_method("take_damage"):
		player.take_damage(1, self)
	# Al salir lanza piedras en todas direcciones: 4 en cruz el normal, más el minijefe
	var count: int = 4
	if is_miniboss:
		count = 6 if is_normal_mode else 8
	for i in range(count):
		_fire_at(Vector2.from_angle(TAU * float(i) / float(count)), 180.0 if is_normal_mode else 230.0)

func _dirt_burst(p_scale: float) -> void:
	SmokeBurst.create_burst(get_parent(), global_position + Vector2(0, 14), Color(DIRT.lightened(0.25), 0.9), p_scale, 7)

func _add_trail(delta: float) -> void:
	_trail_step += velocity.length() * delta
	if _trail_step < 20.0:
		return
	_trail_step = 0.0
	if _trail.size() > (14 if GameSettings.is_performance_mode() else 22):
		_trail.pop_front()
	_trail.append({"pos": global_position + Vector2(randf_range(-6, 6), 18.0 + randf_range(-4, 4)), "life": 1.5, "r": randf_range(8.0, 13.0) * (1.4 if is_miniboss else 1.0)})

func _draw() -> void:
	if not is_buried():
		super._draw()

func _draw_ground() -> void:
	for p in _trail:
		var a: float = clampf(p.life / 0.9, 0.0, 1.0)
		var c: Vector2 = ground.to_local(p.pos)
		ground.draw_circle(c + Vector2(0, 2), p.r, Color(DIRT.darkened(0.55), 0.75 * a))
		ground.draw_circle(c, p.r * 0.72, Color(DIRT.lightened(0.12), 0.9 * a))
	if state != State.WARNING:
		return
	var k: float = 1.0 - clampf(_state_timer / warning_time, 0.0, 1.0)
	var r: float = get_emerge_radius()
	ground.draw_circle(Vector2.ZERO, r, Color(LIME, 0.10))
	ground.draw_circle(Vector2.ZERO, r * k, Color(LIME, 0.22))
	ground.draw_arc(Vector2.ZERO, r, 0.0, TAU, 44, Color(LIME, 0.6 + 0.4 * absf(sin(_bob_time * 4.0))), 3.0)
	for i in range(7):
		var ang: float = float(i) * TAU / 7.0 + 0.3
		var a := Vector2.from_angle(ang) * r * 0.18
		var b := Vector2.from_angle(ang + 0.22) * r * (0.2 + 0.35 * k)
		var c := Vector2.from_angle(ang - 0.08) * r * (0.22 + 0.7 * k)
		ground.draw_polyline(PackedVector2Array([a, b, c]), Color(0.10, 0.07, 0.05, 0.85), 5.0)
		ground.draw_polyline(PackedVector2Array([a, b, c]), Color(LIME, 0.75), 1.6)
