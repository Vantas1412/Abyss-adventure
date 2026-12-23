extends Node2D
class_name DroneCompanion

## DroneCompanion
## Mascota acompañante que sigue al jugador flotando a su lado.
## Dispara proyectiles 50% más débiles que los ataques del jugador
## (basado en su daño total con acumulaciones de la carta "Dañina") cada 3 segundos.

const SHOOTER_TEX: Texture2D = preload("res://sprites/characters/tirador.png")
const SHADOW_TEX: Texture2D = preload("res://sprites/particles/shadow.svg")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/combat/player_projectile.tscn")

@export var follow_lerp_speed: float = 5.2
@export var shoot_interval: float = 3.0
@export var detection_range: float = 520.0

var player_ref: Player = null
var _shoot_timer: float = 2.0 # Primer disparo tras 2s de spawn
var _float_timer: float = 0.0
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _recoil_scale: Vector2 = Vector2.ONE
var _base_scale: float = 0.24 # Escala reducida para tamaño mini mascota

# Giro horizontal tipo papel idéntico al resto de enemigos (Paper Mario style)
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0

func _ready() -> void:
	# Capa visual Z=1 para permanecer siempre detrás del jugador (Z=2)
	z_index = 1
	z_as_relative = false
	top_level = true
	_setup_visuals()

func _setup_visuals() -> void:
	# Sombra suave usando shadow.svg escalada proporcionalmente al tamaño del mini tirador
	_shadow = Sprite2D.new()
	_shadow.name = "MiniShadow"
	_shadow.texture = SHADOW_TEX
	_shadow.modulate = Color(1.0, 1.0, 1.0, 0.55)
	# shadow.svg nativo es ~204x91 px -> con escala 0.11 queda en ~22x10 px discreta y natural
	_shadow.scale = Vector2(0.11, 0.11)
	_shadow.top_level = true
	_shadow.z_index = 0
	_shadow.z_as_relative = false
	add_child(_shadow)

	# Sprite del mini tirador (en capa Z=1, detrás del jugador Z=2)
	_sprite = Sprite2D.new()
	_sprite.name = "DroneSprite"
	_sprite.texture = SHOOTER_TEX
	_sprite.scale = Vector2(-_base_scale, _base_scale)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.z_index = 1
	_sprite.z_as_relative = false
	add_child(_sprite)

func set_player(player: Player) -> void:
	player_ref = player
	if is_instance_valid(player_ref):
		global_position = player_ref.global_position + Vector2(-52.0, -32.0)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player_ref):
		return
		
	if player_ref.is_dead:
		visible = false
		return
	else:
		visible = true

	_float_timer += delta

	# Determinar lado de seguimiento según la orientación del jugador
	var facing_dir: float = player_ref._current_flip_x
	if facing_dir == 0.0:
		facing_dir = 1.0

	# Posición objetivo: mayor separación detrás del jugador para no estar pegado
	var target_offset := Vector2(-52.0 * facing_dir, -32.0)
	target_offset.y += sin(_float_timer * 3.6) * 5.0
	var target_pos: Vector2 = player_ref.global_position + target_offset

	# Suavizado de movimiento (lerp)
	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_lerp_speed * delta))

	# Actualizar posición y visibilidad de la sombra para mantener anclaje visual en el suelo del personaje
	if _shadow:
		_shadow.global_position = Vector2(global_position.x, player_ref.global_position.y + 36.0)
		_shadow.visible = visible and not player_ref.is_dead

	# 1. Determinar dirección de apuntado (enemigo objetivo o hacia donde apunta/mira el jugador)
	var aim_dir := Vector2.ZERO
	var target_enemy: Node2D = null

	if player_ref.has_method("get_aim_target"):
		target_enemy = player_ref.get_aim_target()

	if not is_instance_valid(target_enemy) or (target_enemy.has_method("can_take_damage") and not target_enemy.can_take_damage()):
		target_enemy = _find_closest_enemy()

	if is_instance_valid(target_enemy):
		aim_dir = (target_enemy.global_position - global_position).normalized()
	else:
		# Si no hay enemigos en rango, mira hacia la dirección de apuntado/movimiento del jugador
		if player_ref.last_facing_dir != Vector2.ZERO:
			aim_dir = player_ref.last_facing_dir
		else:
			aim_dir = Vector2(player_ref._target_flip_x, 0.0)

	# 2. Girar horizontalmente hacia la dirección de apuntado
	# tirador.png mira a la izquierda de forma nativa; por tanto, escala negativa (-1.0) mira a la derecha
	if aim_dir.x > 0.05:
		_target_flip_x = -1.0 # Mirar hacia la derecha
	elif aim_dir.x < -0.05:
		_target_flip_x = 1.0  # Mirar hacia la izquierda

	# 3. Animación de volteo horizontal suave tipo papel (Paper Mario), idéntica a los demás enemigos
	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)

	if _sprite:
		_sprite.scale.x = _base_scale * _current_flip_x * _recoil_scale.x
		_sprite.scale.y = _base_scale * _recoil_scale.y

	# Temporizador de disparo
	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_shoot_timer = shoot_interval
		_try_shoot()

func _try_shoot() -> void:
	if not is_instance_valid(player_ref) or player_ref.is_dead or player_ref.is_in_safe_zone or player_ref.is_room_transitioning:
		return

	var target_enemy: Node2D = null
	if player_ref.has_method("get_aim_target"):
		target_enemy = player_ref.get_aim_target()

	if not is_instance_valid(target_enemy) or (target_enemy.has_method("can_take_damage") and not target_enemy.can_take_damage()) or global_position.distance_to(target_enemy.global_position) > detection_range:
		target_enemy = _find_closest_enemy()

	if not is_instance_valid(target_enemy):
		return

	var shoot_dir: Vector2 = (target_enemy.global_position - global_position).normalized()
	_fire_projectile(shoot_dir)

func _fire_projectile(dir: Vector2) -> void:
	if not is_instance_valid(player_ref):
		return
		
	# Daño: 50% del daño total del jugador (incluyendo Dañina / Furiosa), mínimo 1
	var drone_damage: int = maxi(1, int(round(float(player_ref.attack_damage) * 0.5)))

	var proj: PlayerProjectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = global_position + (dir * 18.0)
	proj.damage = drone_damage
	proj.pierce_count = 0
	proj.bounce_count = 0
	# Proyectil mini para la mascota (reducido para aspecto mini más proporcionado)
	proj.scale = Vector2(0.46, 0.46)
	proj.set_target_direction(dir)

	var parent_node: Node = get_parent()
	if parent_node:
		parent_node.add_child(proj)

	# Sonido suave de disparo robot
	if SoundManager:
		SoundManager.play_robot_action(false, 1)

	# Animación de retroceso/recoil en el mini tirador
	_recoil_scale = Vector2(1.3, 0.75)
	var tw := create_tween()
	tw.tween_property(self, "_recoil_scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _find_closest_enemy() -> Node2D:
	var enemies = get_tree().get_nodes_in_group("enemies")
	var closest: Node2D = null
	var min_dist: float = detection_range

	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy is Node2D:
			if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
				continue
			var d: float = global_position.distance_to(enemy.global_position)
			if d < min_dist:
				min_dist = d
				closest = enemy

	return closest
