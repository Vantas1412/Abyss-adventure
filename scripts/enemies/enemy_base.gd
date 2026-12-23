extends CharacterBody2D
class_name EnemyBase

## Base común de los enemigos nuevos (Escudero, Curandera, Gemelo y Topo):
## vida, minijefe, giro estilo papel, separación, muros, contacto, daño y muerte.

signal died(enemy: Node2D)

const StarBurst = preload("res://scripts/effects/star_burst.gd")
const ENEMY_PROJECTILE: PackedScene = preload("res://scenes/combat/enemy_projectile.tscn")

@export var max_health: int = 3
var current_health: int = 3
@export var move_speed: float = 110.0
@export var aura_color: Color = Color(1.0, 0.4, 0.2, 0.95) # Aura al salir como minijefe

var is_miniboss: bool = false
var counts_as_kill: bool = true # los esbirros no suman bajas, racha ni oro
var is_normal_mode: bool = false

var _base_scale: Vector2 = Vector2(0.375, 0.375)
var _squash: Vector2 = Vector2.ONE
var _target_flip_x: float = -1.0
var _current_flip_x: float = -1.0
var _bob_time: float = 0.0
var _contact_damage_cooldown: float = 0.0
var _is_dying: bool = false

var _room_bounds: Rect2 = Rect2(-350, -600, 700, 1200)
var _room_polygon: PackedVector2Array = []
var _cached_player: Node2D = null
var _hp_bar_tween: Tween = null
var _squash_tween: Tween = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HPBar

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 2
	z_as_relative = false
	add_to_group("enemies")
	_bob_time = randf() * TAU
	current_health = max_health
	if hp_bar:
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		VFXGlow.setup_enemy_hp_bar(hp_bar)
	if is_miniboss:
		_apply_miniboss_visuals()
	_apply_sprite_scale()
	_on_ready()
	queue_redraw()

## ------------------------------------------------------------------
## Puntos de extensión de cada enemigo
## ------------------------------------------------------------------
func _on_ready() -> void:
	pass

func _get_base_health() -> int:
	return 2 if is_normal_mode else 3

func _on_difficulty_set() -> void:
	pass

func _on_miniboss_set() -> void:
	pass

func _on_damaged() -> void:
	pass

func _on_death() -> void:
	pass

## ------------------------------------------------------------------
## Interfaz que usa combat_room.gd
## ------------------------------------------------------------------
func set_room_shape(bounds: Rect2, poly: PackedVector2Array = []) -> void:
	_room_bounds = bounds
	_room_polygon = poly

func set_evolution(extra_hp: int, p_is_normal_mode: bool = false) -> void:
	is_normal_mode = p_is_normal_mode
	max_health = maxi(1, _get_base_health() + extra_hp)
	current_health = max_health
	_on_difficulty_set()

func set_miniboss(p_is_miniboss: bool = true) -> void:
	is_miniboss = p_is_miniboss
	if not is_miniboss:
		return
	max_health = int(max_health * 2.2) + 2
	current_health = max_health
	_base_scale = Vector2(0.56, 0.56)
	_on_miniboss_set()

func _apply_miniboss_visuals() -> void:
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col and col.shape is CircleShape2D:
		col.shape = col.shape.duplicate()
		col.shape.radius = 38.0
	if hp_bar:
		hp_bar.offset_left = -46.0
		hp_bar.offset_right = 46.0
		hp_bar.offset_top = -74.0
		hp_bar.offset_bottom = -66.0
	VFXGlow.apply_miniboss_crown(self, -86.0)
	VFXGlow.apply_miniboss_aura(self, aura_color)

## ------------------------------------------------------------------
## Utilidades compartidas
## ------------------------------------------------------------------
func _get_player() -> Node2D:
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	return _cached_player

func _get_room() -> Node2D:
	return get_tree().get_first_node_in_group("combat_room") as Node2D if is_inside_tree() else null

func _face(dir_x: float) -> void:
	if dir_x > 0.05:
		_target_flip_x = -1.0
	elif dir_x < -0.05:
		_target_flip_x = 1.0

## Giro estilo papel, flotación y deformación del sprite
func _update_sprite(delta: float, bob_speed: float = 4.0, bob_height: float = 4.0) -> void:
	_current_flip_x = move_toward(_current_flip_x, _target_flip_x, delta * 12.0)
	_bob_time += delta * bob_speed
	if sprite:
		sprite.position.y = -absf(sin(_bob_time)) * bob_height
	_apply_sprite_scale()
	queue_redraw()

func _apply_sprite_scale() -> void:
	if sprite:
		sprite.scale = Vector2(_base_scale.x * _squash.x * _current_flip_x, _base_scale.y * _squash.y)

func _punch(amount: Vector2, time: float = 0.2) -> void:
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash = amount
	_squash_tween = create_tween()
	_squash_tween.tween_property(self, "_squash", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _move_towards(dir: Vector2, speed: float, delta: float, accel: float = 800.0) -> void:
	velocity = velocity.move_toward(dir * speed, accel * delta)
	move_and_slide()

func _is_touching_player(player: Node2D) -> bool:
	return global_position.distance_to(player.global_position) <= (66.0 if is_miniboss else 54.0)

func _try_contact_damage(player: Node2D, delta: float) -> bool:
	_contact_damage_cooldown = maxf(0.0, _contact_damage_cooldown - delta)
	if _contact_damage_cooldown > 0.0 or not _is_touching_player(player):
		return false
	_contact_damage_cooldown = 0.6
	if player.has_method("take_damage"):
		player.take_damage(1, self)
	return true

func _fire_at(dir: Vector2, speed: float, p_scale: float = 1.0) -> void:
	var proj: EnemyProjectile = ENEMY_PROJECTILE.instantiate()
	proj.source_enemy = self
	proj.global_position = global_position + dir * (34.0 if is_miniboss else 26.0)
	proj.scale = Vector2(p_scale, p_scale)
	proj.speed = speed
	proj.set_target_direction(dir)
	get_parent().add_child(proj)

func _get_separation_vector() -> Vector2:
	var sep := Vector2.ZERO
	for e in get_parent().get_children():
		if e != self and e is CharacterBody2D:
			var d_sq: float = global_position.distance_squared_to(e.global_position)
			if d_sq < 3600.0 and d_sq > 0.001:
				sep += (global_position - e.global_position) * (60.0 / d_sq)
	return sep.normalized() if sep.length_squared() > 0.01 else Vector2.ZERO

func _get_wall_avoidance_vector() -> Vector2:
	if _room_polygon.is_empty() or _room_bounds.grow(-75.0).has_point(global_position) and _room_polygon.size() <= 4:
		return Vector2.ZERO
	var is_inside: bool = Geometry2D.is_point_in_polygon(global_position, _room_polygon)
	var avoid := Vector2.ZERO
	var count: int = _room_polygon.size()
	for i in range(count):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(global_position, _room_polygon[i], _room_polygon[(i + 1) % count])
		var dist: float = global_position.distance_to(closest)
		if dist < 70.0 and dist > 0.1:
			var push: Vector2 = (global_position - closest).normalized() * (1.0 if is_inside else -1.0)
			avoid += push * ((70.0 - dist) / 70.0)
	if not is_inside and avoid == Vector2.ZERO:
		avoid = (_room_bounds.get_center() - global_position).normalized()
	return avoid.normalized() if avoid.length() > 0.05 else Vector2.ZERO

func _draw() -> void:
	VFXGlow.draw_paper_shadow(self, _base_scale.y, sprite.position.y if sprite else 0.0)

## ------------------------------------------------------------------
## Daño y muerte
## ------------------------------------------------------------------
func take_damage(amount: int) -> void:
	if _is_dying:
		return
	current_health -= amount
	if SoundManager:
		SoundManager.play_enemy_hit()
	if hp_bar:
		hp_bar.value = maxi(0, current_health)
		_hp_bar_tween = VFXGlow.flash_enemy_hp_bar(self, hp_bar, _hp_bar_tween)
	if sprite:
		sprite.modulate = Color(3.0, 3.0, 3.0, 1.0)
		create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.12)
	_punch(Vector2(1.18, 0.84))
	if current_health <= 0:
		_die()
	else:
		_on_damaged()

func heal(amount: int) -> void:
	if _is_dying:
		return
	current_health = mini(max_health, current_health + amount)
	if hp_bar:
		hp_bar.value = current_health

func _die() -> void:
	_is_dying = true
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("enemies")
	_on_death()
	died.emit(self)
	var player := _get_player()
	if counts_as_kill and player and player.has_method("on_enemy_killed"):
		player.on_enemy_killed()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
