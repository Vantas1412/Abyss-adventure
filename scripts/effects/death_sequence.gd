extends Node2D
class_name DeathSequence

## Muerte del jugador, antes del menú de fin de juego:
##   1. El escenario y los demás enemigos se oscurecen. Si lo mató un enemigo, la cámara lo enfoca.
##   2. La cámara vuelve al jugador (o va directo a él si lo mató el entorno).
##   3. El jugador se vuelve blanco y estalla en 8 proyectiles, que son solo visuales.
## Un toque, clic o Enter salta el resto. Todo corre en tiempo real aunque el juego esté lento o en pausa.

signal finished

const SILHOUETTE: Shader = preload("res://shaders/silhouette.gdshader")
const ORB_BLUE: Texture2D = preload("res://sprites/ui/proyectil azul.png")
const ORB_RED: Texture2D = preload("res://sprites/ui/proyectil rojo.png")
const RING: Texture2D = preload("res://sprites/particles/range exp.png")

const ORB_COUNT: int = 8
const DARK_ALPHA: float = 0.78
const Z_DARK: int = 90 # por encima de toda la sala
const ZOOM_KILLER: Vector2 = Vector2(1.95, 1.95)
const ZOOM_PLAYER: Vector2 = Vector2(1.75, 1.75)
const SKIP_AFTER: float = 0.9

var _player: Player = null
var _camera: Camera2D = null
var _killer: Node2D = null
var _killer_z: int = 0
var _killer_z_relative: bool = true
var _player_z: int = 0
var _dark: float = 0.0
var _slow: float = 0.2
var _elapsed: float = 0.0
var _last_ticks: int = 0
var _main: Tween = null
var _done: bool = false
var _hidden: Array[CanvasItem] = [] # flecha de apuntado, auras… se ocultan al volverse blanco

static func play(parent: Node, player: Player, killer: Node2D) -> DeathSequence:
	var seq := DeathSequence.new()
	seq.name = "DeathSequence"
	seq._player = player
	if is_instance_valid(killer) and killer.is_in_group("enemies") and not killer.is_queued_for_deletion():
		seq._killer = killer
	parent.add_child(seq)
	seq._start()
	return seq

func _start() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = Z_DARK
	z_as_relative = false
	# Con la interpolación física, en cámara lenta el movimiento iría a saltos
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_last_ticks = Time.get_ticks_msec()
	Engine.time_scale = _slow

	_player_z = _player.z_index
	_player.z_index = Z_DARK + 20
	_camera = _player.get_node_or_null("Camera2D")
	if _camera:
		_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_camera.top_level = true
		_camera.global_position = _player.global_position
		_camera.offset = Vector2.ZERO
		_camera.position_smoothing_enabled = false
		# Con el juego en pausa la cámara tiene que seguir moviéndose
		_camera.process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.reset_smoothing()

	_main = _tween()
	_main.tween_property(self, "_dark", DARK_ALPHA, 0.35)
	if _killer:
		_killer_z = _killer.z_index
		_killer_z_relative = _killer.z_as_relative
		_killer.z_as_relative = false
		_killer.z_index = Z_DARK + 5
		_flash_killer()
		_move_camera(_killer.global_position, ZOOM_KILLER, 0.45, true)
		_main.tween_interval(0.6)
		_main.tween_callback(func(): _slow = 0.05)
		_move_camera(_player.global_position, ZOOM_PLAYER, 0.32)
	else:
		_move_camera(_player.global_position, ZOOM_PLAYER, 0.45, true)
	_main.tween_callback(_whiten)
	_main.tween_interval(0.42)
	_main.tween_callback(_burst)
	_main.tween_interval(0.95)
	_main.tween_callback(_finish)

func _tween() -> Tween:
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	return tw

func _move_camera(target: Vector2, zoom: Vector2, time: float, with_previous: bool = false) -> void:
	if not _camera:
		return
	if with_previous:
		_main.set_parallel(true)
	_main.tween_property(_camera, "global_position", target, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_main.set_parallel(true)
	_main.tween_property(_camera, "zoom", zoom, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_main.set_parallel(false)

func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	_elapsed += minf(float(now - _last_ticks) * 0.001, 0.1)
	_last_ticks = now
	if _done:
		return
	# La sala puede cambiar la velocidad del tiempo (inestabilidad temporal): aquí manda la muerte
	Engine.time_scale = _slow
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(_player.global_position - Vector2(3000, 3000), Vector2(6000, 6000)), Color(0.015, 0.01, 0.03, _dark))

func _unhandled_input(event: InputEvent) -> void:
	if _done or _elapsed < SKIP_AFTER:
		return
	var pressed: bool = (event is InputEventScreenTouch or event is InputEventMouseButton) and event.is_pressed()
	if pressed or (event.is_action_pressed("ui_accept") and not event.is_echo() and not (event is InputEventKey and event.keycode == KEY_SPACE)):
		get_viewport().set_input_as_handled()
		_finish()

func _flash_killer() -> void:
	var spr: CanvasItem = _killer.get("sprite") as CanvasItem
	if not spr:
		return
	var tw := _tween()
	for i in range(2):
		tw.tween_property(spr, "modulate", Color(2.4, 0.55, 0.55, 1.0), 0.13)
		tw.tween_property(spr, "modulate", Color.WHITE, 0.2)

func _whiten() -> void:
	get_tree().paused = true
	var spr: Sprite2D = _player.sprite
	if not spr:
		return
	spr.modulate = Color.WHITE
	for c in _player.get_children():
		if c is CanvasItem and c != spr and c.visible and not c is Camera2D:
			c.visible = false
			_hidden.append(c)
	var mat := ShaderMaterial.new()
	mat.shader = SILHOUETTE
	spr.material = mat
	var home: Vector2 = spr.position
	var tw := _tween()
	tw.tween_method(func(v: float):
		mat.set_shader_parameter("amount", v)
		spr.position = home + Vector2(randf_range(-2.0, 2.0) * v, 0.0)
	, 0.0, 1.0, 0.36)
	tw.tween_callback(func(): spr.position = home)

func _burst() -> void:
	var from: Vector2 = _player.global_position
	_player.visible = false
	if SoundManager:
		SoundManager.play_explosion()
		SoundManager.vibrate_death()

	var ring := _add_sprite(RING, from, Vector2(0.15, 0.15))
	ring.modulate = Color(2.0, 2.0, 2.0, 0.9)
	var tr := _tween().set_parallel(true)
	tr.tween_property(ring, "scale", Vector2(1.7, 1.7), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tr.tween_property(ring, "modulate:a", 0.0, 0.4)

	# Ángulos al azar, repartidos para que no salgan todos hacia el mismo lado
	var tex: Texture2D = ORB_RED if _player.equipped_projectile == "proj_red" else ORB_BLUE
	var turn: float = randf() * TAU
	for i in range(ORB_COUNT):
		var ang: float = turn + (float(i) + randf_range(-0.38, 0.38)) * TAU / float(ORB_COUNT)
		var orb := _add_sprite(tex, from, Vector2(0.1, 0.1))
		orb.modulate = Color(1.8, 1.8, 1.8, 1.0)
		var tw := _tween().set_parallel(true)
		tw.tween_property(orb, "position", from + Vector2.from_angle(ang) * randf_range(250.0, 400.0), 1.0)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(orb, "scale", Vector2(0.52, 0.52), 0.12)
		tw.tween_property(orb, "modulate", Color.WHITE, 0.25)
		tw.tween_property(orb, "scale", Vector2(0.12, 0.12), 0.4).set_delay(0.6)
		tw.tween_property(orb, "modulate:a", 0.0, 0.3).set_delay(0.7)

func _add_sprite(tex: Texture2D, pos: Vector2, p_scale: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = p_scale
	s.z_index = 25
	add_child(s)
	return s

func _finish() -> void:
	if _done:
		return
	_done = true
	if _main and _main.is_valid():
		_main.kill()
	_player.visible = false
	Engine.time_scale = 1.0
	finished.emit()

## Deja la sala, al enemigo y al jugador como estaban (al revivir o volver al lobby)
func clear() -> void:
	if is_instance_valid(_killer):
		_killer.z_index = _killer_z
		_killer.z_as_relative = _killer_z_relative
	if is_instance_valid(_player):
		_player.z_index = _player_z
		_player.visible = true
		if _player.sprite:
			_player.sprite.material = null
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = true
	if is_instance_valid(_camera):
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
		_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	queue_free()
