extends EnemyBase
class_name ReyAbismoBoss

## REY DEL ABISMO: jefe de las salas 12, 24, 36... Tres fases (66% y 33% de vida) que añaden
## ataques y aceleran el ritmo. Todos los golpes se avisan antes.

signal phase_changed(phase: int)

enum State { INTRO, MOVE, FAN, NOVA, SLAM_RISE, SLAM_FALL, SUMMON, RAIN, SPIRAL, TRANSITION, DYING }

const RED: Color = Color(1.0, 0.22, 0.4)
const PHASE_COLORS: Array[Color] = [Color(1.0, 0.25, 0.42), Color(1.0, 0.5, 0.15), Color(0.8, 0.25, 1.0)]
const ESBIRRO: PackedScene = preload("res://scenes/enemies/esbirro_enemy.tscn")
const SLAM_RADIUS: float = 138.0

var is_boss: bool = true
var phase: int = 1
var state: State = State.INTRO

var _timer: float = 1.5
var _next_attack: float = 1.4
var _last_attack: State = State.MOVE
var _step: int = 0
var _step_timer: float = 0.0
var _airborne: bool = true
var _height: float = 620.0 # altura del salto (el sprite sube, la sombra queda en el piso)
var _spiral_angle: float = 0.0
var _spin: float = 0.0
var _slam_target: Vector2 = Vector2.ZERO
var _spots: Array[Vector2] = []
var _minions: Array[Node2D] = []
var _strafe_sign: float = 1.0
var _bullet_speed: float = 200.0

func _init() -> void:
	is_miniboss = true # cuenta como minijefe para el HUD, el botín y las estadísticas
	aura_color = Color(1.0, 0.25, 0.42, 0.95)
	_base_scale = Vector2(0.6, 0.6)

func setup_boss(room_number: int, p_normal_mode: bool) -> void:
	is_normal_mode = p_normal_mode
	var tier: int = maxi(0, int(floor(float(room_number) / 12.0)) - 1)
	max_health = int((140.0 + 90.0 * float(tier)) * (1.0 if is_normal_mode else 1.35))
	current_health = max_health
	move_speed = 78.0 if is_normal_mode else 96.0
	_bullet_speed = 195.0 if is_normal_mode else 235.0

func set_miniboss(_v: bool = true) -> void:
	pass

func _apply_miniboss_visuals() -> void:
	var aura := VFXGlow.apply_miniboss_aura(self, aura_color)
	aura.setup(aura_color, 170.0, 40.0)

func _on_ready() -> void:
	hp_bar.visible = false # su vida se muestra en la barra grande de la interfaz
	sprite.position.y = -_height

func get_health_ratio() -> float:
	return clampf(float(current_health) / float(max_health), 0.0, 1.0)

func _is_touching_player(player: Node2D) -> bool:
	return not _airborne and global_position.distance_to(player.global_position) <= 88.0

func _is_invulnerable() -> bool:
	return _airborne or state in [State.INTRO, State.TRANSITION, State.DYING]

func can_take_damage() -> bool:
	return not _is_dying and state != State.DYING

func take_damage(amount: int) -> void:
	if _is_dying or state == State.DYING:
		return
	if _is_invulnerable() and amount < 9999:
		return
	# Los efectos por porcentaje (minas, bufo de explosión) no pueden fundirlo de un golpe
	if amount < 9999:
		amount = mini(amount, maxi(1, int(ceil(float(max_health) * 0.08))))
	current_health = maxi(0, current_health - amount)
	if SoundManager:
		SoundManager.play_enemy_hit()
	sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.1)
	if current_health <= 0:
		_start_death()
	elif (phase == 1 and get_health_ratio() <= 0.66) or (phase == 2 and get_health_ratio() <= 0.33):
		_start_transition()

## ------------------------------------------------------------------
## Fases
## ------------------------------------------------------------------
func _start_transition() -> void:
	phase += 1
	state = State.TRANSITION
	_timer = 1.5
	_spots.clear()
	_clear_projectiles()
	aura_color = Color(PHASE_COLORS[phase - 1], 0.95)
	_apply_miniboss_visuals()
	phase_changed.emit(phase)
	_punch(Vector2(1.35, 1.35), 0.7)
	_shake(7.0, 0.5)
	ExplosionEffect.create_explosion(get_parent(), global_position, 2.0, true)
	if SoundManager:
		SoundManager.play_hazard_warning()

func _clear_projectiles() -> void:
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(p):
			p.queue_free()

func _shake(amount: float, time: float) -> void:
	var player := _get_player() as Player
	if player:
		player.apply_screen_shake(amount, time)

## ------------------------------------------------------------------
## Elección de ataques
## ------------------------------------------------------------------
func _choose_attack() -> void:
	var options: Array = [State.FAN, State.NOVA, State.SLAM_RISE]
	if phase >= 2:
		options.append(State.RAIN)
		if _living_minions() < 2:
			options.append(State.SUMMON)
	if phase >= 3:
		options.append(State.SPIRAL)
	options.erase(_last_attack)
	begin_attack(options.pick_random())

func begin_attack(attack: State) -> void:
	_last_attack = attack
	state = attack
	_step = 0
	_step_timer = 0.0
	match attack:
		State.FAN:
			_timer = 0.45
		State.NOVA:
			_timer = 0.8
			if SoundManager:
				SoundManager.play_robot_reload(true)
		State.SLAM_RISE:
			_timer = 0.4
			_punch(Vector2(1.25, 0.7), 0.3)
		State.SUMMON:
			_timer = 1.0
			_spots.clear()
			var room := _get_room()
			var count: int = 3 if phase >= 3 else 2
			for i in range(count):
				var spot: Vector2 = global_position + Vector2.from_angle(TAU * (float(i) + 0.25) / float(count)) * 135.0
				if room and not room._is_point_safe_from_walls(room.to_local(spot), 34.0):
					spot = global_position + Vector2(0, 60)
				_spots.append(spot)
			if SoundManager:
				SoundManager.play_robot_reload(true)
		State.RAIN:
			_timer = 0.35
		State.SPIRAL:
			_timer = 0.7
			_spiral_angle = randf() * TAU
			if SoundManager:
				SoundManager.play_hazard_warning()

func _end_attack() -> void:
	state = State.MOVE
	_next_attack = [1.35, 1.05, 0.75][phase - 1] * (1.15 if is_normal_mode else 1.0)

func _living_minions() -> int:
	_minions = _minions.filter(func(m): return is_instance_valid(m) and not m._is_dying)
	return _minions.size()

func _ring(count: int, offset: float, speed: float) -> void:
	for i in range(count):
		_fire_at(Vector2.from_angle(offset + TAU * float(i) / float(count)), speed, 1.2)
	if SoundManager:
		SoundManager.play_enemy_attack()

func _fire_at(dir: Vector2, speed: float, p_scale: float = 1.0) -> void:
	var proj: EnemyProjectile = ENEMY_PROJECTILE.instantiate()
	proj.source_enemy = self
	proj.global_position = global_position + Vector2(0, 14) + dir * 62.0
	proj.scale = Vector2(p_scale, p_scale)
	proj.speed = speed
	proj.set_target_direction(dir)
	get_parent().add_child(proj)

## ------------------------------------------------------------------
## Bucle principal
## ------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_update_sprite(delta, 2.4, 6.0)
		return
	_timer -= delta
	_spin += delta
	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	if state != State.DYING:
		_face(dir.x)

	match state:
		State.INTRO:
			# Cae desde arriba y ruge
			_height = 620.0 * pow(clampf((_timer - 0.7) / 0.8, 0.0, 1.0), 1.6)
			if _airborne and _height <= 0.0:
				_airborne = false
				_shake(9.0, 0.5)
				_punch(Vector2(1.35, 0.65), 0.5)
				ExplosionEffect.create_explosion(get_parent(), global_position + Vector2(0, 60), 2.0, true)
			if _timer <= 0.0:
				_end_attack()
		State.MOVE:
			_next_attack -= delta
			var desired: Vector2 = dir if to_player.length() > 290.0 else (-dir * 0.5 if to_player.length() < 190.0 else dir.orthogonal() * _strafe_sign)
			if is_on_wall():
				_strafe_sign *= -1.0
			desired = (desired + _get_wall_avoidance_vector() * 1.2).normalized()
			_move_towards(desired, move_speed * (1.0 + 0.18 * float(phase - 1)), delta, 420.0)
			if _next_attack <= 0.0:
				_choose_attack()
		State.FAN:
			_move_towards(Vector2.ZERO, 0.0, delta)
			if _timer <= 0.0:
				var bullets: int = 5 if phase < 3 else 7
				for i in range(bullets):
					_fire_at(dir.rotated(deg_to_rad(15.0) * (float(i) - float(bullets - 1) * 0.5)), _bullet_speed * 1.15, 1.1)
				_punch(Vector2(1.12, 0.92), 0.2)
				if SoundManager:
					SoundManager.play_enemy_attack()
				_step += 1
				_timer = 0.42
				if _step >= phase + 1:
					_end_attack()
		State.NOVA:
			_move_towards(Vector2.ZERO, 0.0, delta)
			if _timer <= 0.0:
				var count: int = 12 if is_normal_mode else 15
				_ring(count, float(_step) * PI / float(count), _bullet_speed)
				_punch(Vector2(1.22, 1.22), 0.3)
				_shake(3.0, 0.15)
				_step += 1
				_timer = 0.48
				if _step >= phase:
					_end_attack()
		State.SLAM_RISE:
			velocity = Vector2.ZERO
			_height = 620.0 * pow(1.0 - clampf(_timer / 0.4, 0.0, 1.0), 1.8)
			if _timer <= 0.0 and not _airborne:
				_airborne = true
				collision_layer = 0
				_slam_target = _clamp_inside(player.global_position)
				global_position = _slam_target
				reset_physics_interpolation()
				state = State.SLAM_FALL
				_timer = 1.05 if is_normal_mode else 0.88
				var zone := DangerZone.create(_get_room(), _slam_target + Vector2(0, 20), SLAM_RADIUS, _timer, PHASE_COLORS[phase - 1], self)
				if zone:
					zone.exploded.connect(_land)
				else:
					_land()
		State.SLAM_FALL:
			velocity = Vector2.ZERO
			_height = 620.0 * pow(clampf(_timer / 0.3, 0.0, 1.0), 1.4)
		State.SUMMON:
			_move_towards(Vector2.ZERO, 0.0, delta)
			if _timer <= 0.0:
				for spot in _spots:
					var m: EsbirroEnemy = ESBIRRO.instantiate()
					m.setup(self, 2 + int(float(max_health) * 0.03), is_normal_mode)
					m.set_room_shape(_room_bounds, _room_polygon)
					get_parent().add_child(m)
					m.global_position = spot
					m.reset_physics_interpolation()
					_minions.append(m)
					StarBurst.create_burst(get_parent(), spot, RED, 0.9, 5)
				_spots.clear()
				_end_attack()
		State.RAIN:
			_move_towards(Vector2.ZERO, 0.0, delta)
			if _timer <= 0.0:
				var lead: Vector2 = player.velocity * 0.45 if _step % 2 == 0 else Vector2.from_angle(randf() * TAU) * randf_range(60.0, 170.0)
				DangerZone.create(_get_room(), _clamp_inside(player.global_position + lead), 74.0, 1.0 if is_normal_mode else 0.85, PHASE_COLORS[phase - 1], self)
				_step += 1
				_timer = 0.26
				if _step >= 5 + phase * 2:
					_end_attack()
		State.SPIRAL:
			_move_towards(Vector2.ZERO, 0.0, delta)
			if _timer <= 0.0:
				for arm in range(2 if is_normal_mode else 3):
					_fire_at(Vector2.from_angle(_spiral_angle + TAU * float(arm) / (2.0 if is_normal_mode else 3.0)), _bullet_speed * 0.9, 1.05)
				_spiral_angle += 0.34
				_step += 1
				_timer = 0.12
				if _step % 4 == 0 and SoundManager:
					SoundManager.play_enemy_attack()
				if _step >= 20:
					_end_attack()
		State.TRANSITION:
			_move_towards(Vector2.ZERO, 0.0, delta)
			if _timer <= 0.0:
				begin_attack(State.SUMMON if phase == 2 else State.SPIRAL)
		State.DYING:
			_process_death(delta)

	if state != State.DYING:
		_try_contact_damage(player, delta)
	_update_sprite(delta, 2.4 + 0.6 * float(phase), 6.0)
	sprite.position.y -= _height
	sprite.modulate.a = 1.0

func _clamp_inside(point: Vector2) -> Vector2:
	var room := _get_room()
	var p: Vector2 = point
	for i in range(12):
		if not room or room._is_point_safe_from_walls(room.to_local(p), 72.0):
			return p
		p = p.move_toward(_room_bounds.get_center(), 40.0)
	return p

func _land() -> void:
	if state != State.SLAM_FALL:
		return
	_height = 0.0
	_airborne = false
	collision_layer = 2
	_shake(8.0, 0.35)
	_punch(Vector2(1.35, 0.65), 0.45)
	_ring(8 if phase == 1 else 12, randf() * TAU, _bullet_speed * 0.95)
	_end_attack()
	_next_attack += 0.35 # ventana para castigarlo

## ------------------------------------------------------------------
## Muerte: explosiones en cadena antes de soltar el botín
## ------------------------------------------------------------------
func _start_death() -> void:
	state = State.DYING
	_timer = 1.7
	_step = 0
	_step_timer = 0.0
	_height = 0.0
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemies")
	_clear_projectiles()
	for z in _get_room().get_children():
		if z is DangerZone:
			z.queue_free()
	for m in _minions:
		if is_instance_valid(m):
			m.vanish()
	_shake(10.0, 0.6)
	Engine.time_scale = 0.35
	get_tree().create_timer(0.55, true, false, true).timeout.connect(func():
		if Engine.time_scale < 0.9 and is_instance_valid(_cached_player) and not _cached_player.is_dead:
			Engine.time_scale = 1.0)

func _process_death(delta: float) -> void:
	_step_timer -= delta
	sprite.rotation = sin(_spin * 40.0) * 0.05
	if _step_timer <= 0.0 and _timer > 0.25:
		_step_timer = 0.17
		ExplosionEffect.create_explosion(get_parent(), global_position + Vector2(randf_range(-75, 75), randf_range(-85, 70)), randf_range(0.8, 1.4), _step % 2 == 0)
		sprite.modulate = Color(3.0, 1.6, 1.6, 1.0)
		create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.12)
		_step += 1
	if _timer <= 0.0:
		ExplosionEffect.create_explosion(get_parent(), global_position, 3.2, true)
		_shake(12.0, 0.6)
		_die()

func _draw() -> void:
	var lift: float = clampf(_height / 620.0, 0.0, 1.0)
	VFXGlow.draw_paper_shadow(self, _base_scale.y * lerpf(1.15, 0.6, lift), 0.0, 56.0, 40.0, 14.0)
	if state == State.NOVA and _step == 0:
		var k: float = 1.0 - clampf(_timer / 0.8, 0.0, 1.0)
		draw_arc(Vector2(0, 14), lerpf(150.0, 62.0, k), 0.0, TAU, 40, Color(PHASE_COLORS[phase - 1], k), 5.0)
	elif state == State.SPIRAL and _step == 0:
		var k: float = 1.0 - clampf(_timer / 0.7, 0.0, 1.0)
		for i in range(3):
			draw_arc(Vector2(0, 14), 90.0, _spin * 7.0 + float(i) * TAU / 3.0, _spin * 7.0 + float(i) * TAU / 3.0 + 1.2, 12, Color(PHASE_COLORS[2], k), 6.0)
	elif state == State.TRANSITION:
		var k: float = 1.0 - clampf(_timer / 1.5, 0.0, 1.0)
		draw_arc(Vector2(0, 14), 60.0 + 300.0 * k, 0.0, TAU, 48, Color(PHASE_COLORS[phase - 1], 1.0 - k), 9.0 * (1.0 - k) + 1.0)
	for spot in _spots:
		InvocadorEnemy.draw_rune(self, to_local(spot) + Vector2(0, 14), 36.0, _spin * 3.0, RED, 1.0 - clampf(_timer, 0.0, 1.0) * 0.6)
