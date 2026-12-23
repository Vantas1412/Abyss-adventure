extends Node2D
class_name FreezerCompanion

## FreezerCompanion (Mini Congelador)
## Mascota acompañante que sigue al jugador flotando a su lado.
## Emite un aura gélida permanente que ralentiza a los enemigos cercanos un 45%.
## Periódicamente estornuda ("achoo!"), liberando una ráfaga escarchada que daña (85% daño del jugador),
## empuja a los enemigos y los congela brevemente.

const FREEZER_TEX: Texture2D = preload("res://sprites/characters/congelador.png")
const SHADOW_TEX: Texture2D = preload("res://sprites/particles/shadow.svg")
const COLD_AURA_TEX: Texture2D = preload("res://sprites/particles/cold aura.png")
const SNOW_PARTICLE_TEX: Texture2D = preload("res://sprites/particles/snow.png")
const StarBurst = preload("res://scripts/effects/star_burst.gd")

@export var follow_lerp_speed: float = 5.4
@export var detection_range: float = 750.0
@export var aura_radius: float = 110.0
@export var sneeze_cooldown_min: float = 4.8
@export var sneeze_cooldown_max: float = 6.2
@export var sneeze_radius: float = 130.0

var player_ref: Player = null
var _sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _aura_sprite: Sprite2D = null
var _snow_particles: CPUParticles2D = null

var _base_scale: float = 0.22
var _current_flip_x: float = -1.0
var _target_flip_x: float = -1.0
var _float_timer: float = 0.0
var _aura_pulse_timer: float = 0.0

var _sneeze_timer: float = 2.2 # Primer estornudo pronto tras spawnear
var _is_shuddering: bool = false
var _slowed_enemies: Dictionary = {} # Enemy (Node2D) -> float (original move_speed)

func _ready() -> void:
	z_index = 1
	z_as_relative = false
	top_level = true
	_setup_visuals()

func _exit_tree() -> void:
	_restore_all_slowed_enemies()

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

	# 2. Aura gélida permanente
	_aura_sprite = Sprite2D.new()
	_aura_sprite.name = "AuraSprite"
	_aura_sprite.texture = COLD_AURA_TEX
	_aura_sprite.z_index = 0
	_aura_sprite.z_as_relative = false
	# La textura cold aura.png mide 150x150 (radio base 75px)
	var target_scale: float = aura_radius / 75.0
	_aura_sprite.scale = Vector2(target_scale, target_scale)
	_aura_sprite.modulate = Color(0.85, 1.15, 1.5, 0.55)
	add_child(_aura_sprite)

	# 3. Partículas de nieve gélida cayendo dentro del aura
	_snow_particles = CPUParticles2D.new()
	_snow_particles.name = "SnowParticles"
	_snow_particles.texture = SNOW_PARTICLE_TEX
	_snow_particles.amount = 14
	_snow_particles.lifetime = 1.3
	_snow_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_snow_particles.emission_sphere_radius = aura_radius * 0.75
	_snow_particles.gravity = Vector2(0, 35)
	_snow_particles.initial_velocity_min = 8.0
	_snow_particles.initial_velocity_max = 22.0
	_snow_particles.scale_amount_min = 0.08
	_snow_particles.scale_amount_max = 0.18
	_snow_particles.color = Color(0.85, 0.96, 1.0, 0.75)
	_snow_particles.z_index = 0
	_snow_particles.z_as_relative = false
	add_child(_snow_particles)

	# 4. Sprite del mini congelador (escala 0.22 mini mascota)
	_sprite = Sprite2D.new()
	_sprite.name = "FreezerSprite"
	_sprite.texture = FREEZER_TEX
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
		_restore_all_slowed_enemies()
		return
	else:
		visible = true

	_float_timer += delta

	# Movimiento de seguimiento al jugador
	_process_following(delta)

	# Actualización del aura gélida y pulso visual
	_process_aura(delta)

	# Estornudo periódico cuando hay enemigos cerca
	if not _is_shuddering:
		_sneeze_timer -= delta
		if _sneeze_timer <= 0.0:
			if not player_ref.is_in_safe_zone and not player_ref.is_room_transitioning:
				if _has_nearby_enemies(detection_range):
					_trigger_sneeze()
				else:
					_sneeze_timer = 1.0 # Reintentar pronto si no hay enemigos cerca

	# Sombra en el suelo
	if _shadow:
		var shadow_y: float = player_ref.global_position.y + 36.0
		_shadow.global_position = Vector2(global_position.x, shadow_y)
		_shadow.visible = visible and not player_ref.is_dead

func _process_following(delta: float) -> void:
	var facing_dir: float = player_ref._current_flip_x
	if facing_dir == 0.0:
		facing_dir = 1.0

	var target_offset := Vector2(-50.0 * facing_dir, -30.0)
	target_offset.y += sin(_float_timer * 3.8) * 4.0
	var target_pos: Vector2 = player_ref.global_position + target_offset

	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_lerp_speed * delta))

	if not _is_shuddering:
		_update_flip_direction(Vector2(facing_dir, 0.0), delta)

func _update_flip_direction(dir: Vector2, delta: float) -> void:
	if dir.x > 0.05:
		_target_flip_x = -1.0
	elif dir.x < -0.05:
		_target_flip_x = 1.0

	if _current_flip_x != _target_flip_x:
		_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)

	if _sprite and not _is_shuddering:
		_sprite.scale.x = _base_scale * _current_flip_x
		_sprite.scale.y = _base_scale

func _process_aura(delta: float) -> void:
	# Pulso visual de brillo suave del aura gélida
	_aura_pulse_timer += delta * 2.8
	var pulse: float = (sin(_aura_pulse_timer) + 1.0) * 0.5
	var brightness: float = lerpf(0.9, 1.45, pulse)
	var alpha: float = lerpf(0.40, 0.65, pulse)
	if _aura_sprite and is_instance_valid(_aura_sprite):
		_aura_sprite.modulate = Color(brightness * 0.85, brightness * 1.15, brightness * 1.5, alpha)

	# Manejo de ralentización a enemigos en el área
	var enemies = get_tree().get_nodes_in_group("enemies")
	var current_in_aura: Array[Node2D] = []

	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue

		var dist: float = global_position.distance_to(enemy.global_position)
		if dist <= aura_radius:
			current_in_aura.append(enemy)

			# Llamar a apply_slow si lo soporta
			if enemy.has_method("apply_slow"):
				enemy.apply_slow(0.55, 0.3)

			# Aplicar ralentización de velocidad y tinte escarchado
			if not _slowed_enemies.has(enemy):
				if "move_speed" in enemy:
					_slowed_enemies[enemy] = enemy.move_speed
					enemy.move_speed = enemy.move_speed * 0.55
				else:
					_slowed_enemies[enemy] = -1.0 # Marca sin move_speed explícito
				
				# Tinte escarchado azulado
				if "sprite" in enemy and is_instance_valid(enemy.sprite):
					enemy.sprite.modulate = Color(0.65, 0.9, 1.35, 1.0)

			# Amortiguar velocidad si es CharacterBody2D para control de inercia
			if enemy is CharacterBody2D:
				enemy.velocity = enemy.velocity.move_toward(Vector2.ZERO, 120.0 * delta)

	# Restaurar enemigos que salieron del aura o murieron
	var to_remove: Array[Node2D] = []
	for slowed_enemy in _slowed_enemies.keys():
		if not is_instance_valid(slowed_enemy) or slowed_enemy.is_queued_for_deletion() or not current_in_aura.has(slowed_enemy):
			to_remove.append(slowed_enemy)

	for enemy_to_restore in to_remove:
		_restore_single_enemy(enemy_to_restore)
		_slowed_enemies.erase(enemy_to_restore)

func _restore_single_enemy(enemy: Node2D) -> void:
	if not is_instance_valid(enemy):
		return
	var orig_speed: float = _slowed_enemies.get(enemy, -1.0)
	if orig_speed > 0.0 and "move_speed" in enemy:
		enemy.move_speed = orig_speed
	if "sprite" in enemy and is_instance_valid(enemy.sprite):
		enemy.sprite.modulate = Color.WHITE

func _restore_all_slowed_enemies() -> void:
	for enemy in _slowed_enemies.keys():
		_restore_single_enemy(enemy)
	_slowed_enemies.clear()

func _has_nearby_enemies(range_dist: float) -> bool:
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy is Node2D and not enemy.is_queued_for_deletion():
			if "is_dead" in enemy and enemy.is_dead:
				continue
			if global_position.distance_to(enemy.global_position) <= range_dist:
				return true
	return false

func _trigger_sneeze() -> void:
	_is_shuddering = true
	_sneeze_timer = randf_range(sneeze_cooldown_min, sneeze_cooldown_max)

	if not _sprite:
		_is_shuddering = false
		return

	# Animación de estremecimiento y estornudo cómico:
	# 1. Escalofrío lateral rápido
	# 2. Inhalación / compresión elástica
	# 3. ¡ESTORNUDO! Expansión hacia adelante con ráfaga gélida
	# 4. Regreso a la escala normal
	var tw := create_tween()

	tw.tween_property(_sprite, "rotation", deg_to_rad(9.0), 0.04)
	tw.tween_property(_sprite, "rotation", deg_to_rad(-9.0), 0.04)
	tw.tween_property(_sprite, "rotation", deg_to_rad(6.0), 0.04)
	tw.tween_property(_sprite, "rotation", deg_to_rad(-6.0), 0.04)
	tw.tween_property(_sprite, "rotation", 0.0, 0.04)

	# Inhalación previa
	tw.parallel().tween_property(_sprite, "scale", Vector2(_base_scale * 0.82 * _current_flip_x, _base_scale * 1.25), 0.15)

	# ¡Achoo!
	tw.tween_callback(_execute_sneeze_burst)
	tw.tween_property(_sprite, "scale", Vector2(_base_scale * 1.38 * _current_flip_x, _base_scale * 0.72), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sprite, "scale", Vector2(_base_scale * _current_flip_x, _base_scale), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_is_shuddering = false
		if _sprite:
			_sprite.rotation = 0.0
			_sprite.scale = Vector2(_base_scale * _current_flip_x, _base_scale)
	)

func _execute_sneeze_burst() -> void:
	# 1. Sonido robótico de acción
	if SoundManager:
		SoundManager.play_robot_action(false, 1)

	# 2. Texto flotante cómico "achoo"
	_spawn_achoo_text()

	# 3. Ráfaga de partículas de escarcha celeste
	var parent_node := get_parent()
	if parent_node and is_instance_valid(parent_node):
		StarBurst.create_burst(parent_node, global_position, Color(0.65, 0.95, 1.25, 1.0), 1.15, 12)

	# 4. Daño de estornudo (85% del daño del héroe), empuje y congelamiento
	if not is_instance_valid(player_ref):
		return

	var sneeze_damage: int = maxi(1, int(round(float(player_ref.attack_damage) * 0.85)))
	var enemies = get_tree().get_nodes_in_group("enemies")

	for enemy in enemies:
		if not is_instance_valid(enemy) or not (enemy is Node2D) or enemy.is_queued_for_deletion():
			continue
		if "is_dead" in enemy and enemy.is_dead:
			continue
		if enemy.has_method("can_take_damage") and not enemy.can_take_damage():
			continue

		var dist: float = global_position.distance_to(enemy.global_position)
		if dist <= sneeze_radius:
			if enemy.has_method("take_damage"):
				enemy.take_damage(sneeze_damage)

			# Empuje gélido hacia afuera
			if enemy is CharacterBody2D:
				var push_dir: Vector2 = (enemy.global_position - global_position).normalized()
				if push_dir == Vector2.ZERO:
					push_dir = Vector2.RIGHT * -_current_flip_x
				enemy.velocity += push_dir * 185.0

			# Congelamiento extra temporal
			if enemy.has_method("apply_slow"):
				enemy.apply_slow(0.35, 0.85)

func _spawn_achoo_text() -> void:
	var parent_node := get_parent()
	if not parent_node or not is_instance_valid(parent_node):
		return

	var label := Label.new()
	label.text = "achoo"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18)
	# Celeste gélido brillante con borde azul profundo
	label.add_theme_color_override("font_color", Color(0.72, 0.95, 1.0, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.16, 0.35, 1.0))
	label.add_theme_constant_override("outline_size", 5)
	label.pivot_offset = Vector2(25, 12)
	label.scale = Vector2.ZERO
	label.top_level = true
	label.z_index = 10
	label.global_position = global_position + Vector2(-25, -42)

	parent_node.add_child(label)

	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector2(1.2, 1.2), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2.ONE, 0.06)
	tw.parallel().tween_property(label, "global_position:y", label.global_position.y - 28.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "rotation", deg_to_rad(randf_range(-10.0, 10.0)), 0.55)
	tw.tween_interval(0.15)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.22)
	tw.tween_callback(label.queue_free)
