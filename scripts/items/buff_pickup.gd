extends Area2D
class_name BuffPickup

const TEX_VIDA: Texture2D = preload("res://sprites/ui/drop_vida.png")
const TEX_ESCUDO: Texture2D = preload("res://sprites/ui/drop_escudo.png")
const TEX_EXPLOSION: Texture2D = preload("res://sprites/ui/drop_explode.png")
const TEX_MIDAS: Texture2D = preload("res://sprites/ui/drop_coin.png")
const TEX_ACELERON: Texture2D = preload("res://sprites/ui/drop_aceleron.png")
const TEX_TIME_STOP: Texture2D = preload("res://sprites/ui/drop_timestop.png")
const TEX_FICHA: Texture2D = preload("res://sprites/ui/drop_ficha.png")
const StarBurst = preload("res://scripts/effects/star_burst.gd")

enum BuffType {
	VIDA,       # Ganas un corazón al recogerlo
	ESCUDO,     # Gana un escudo al recogerlo
	EXPLOSION,  # Onda expansiva que causa 10% de daño a todos los enemigos
	MIDAS,      # Cada enemigo muerto suelta monedas durante 15 seg
	ACELERON,   # 20% más rápido durante 7 seg, trail y hitbox 50% menor
	TIME_STOP,  # Congela el tiempo durante 4 seg excepto al jugador
	FICHA       # Drop especial tras derrotar 7 jefes (otorga 5 fichas)
}

@export var buff_type: BuffType = BuffType.VIDA
@export var can_vacuum: bool = true

var _is_collected: bool = false
var _time_passed: float = 0.0
var _base_y: float = 0.0
var _magnet_target: Node2D = null
var _magnet_speed: float = 360.0

@onready var label: Label = $Label
@onready var icon_sprite: Sprite2D = $IconSprite

func _ready() -> void:
	z_index = 10
	z_as_relative = false
	add_to_group("pickups")
	collision_layer = 16
	collision_mask = 33 # Capa 1 (Entorno) y Capa 32 (Jugador)
	body_entered.connect(_on_body_entered)
	_base_y = position.y
	_ensure_icon_sprite()
	_update_appearance()
	
	# Comprobar si el jugador ya está sobre el pickup al spawnear
	call_deferred("_check_initial_overlap")
	
	# Efecto de aparición con rebote
	scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.25, 1.25), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.12)

func _ensure_icon_sprite() -> void:
	if not icon_sprite:
		icon_sprite = get_node_or_null("IconSprite") as Sprite2D
	if not icon_sprite:
		icon_sprite = Sprite2D.new()
		icon_sprite.name = "IconSprite"
		icon_sprite.scale = Vector2(0.74, 0.74)
		add_child(icon_sprite)
		move_child(icon_sprite, 0)

func _check_initial_overlap() -> void:
	if _is_collected:
		return
	for b in get_overlapping_bodies():
		if b is Player:
			if b.has_method("can_interact") and not b.can_interact():
				continue
			_on_body_entered(b)
			break

func magnetize_to(target: Node2D, initial_speed: float = 0.0) -> void:
	if _is_collected or not can_vacuum:
		return
	_magnet_target = target
	if initial_speed > 0.0:
		_magnet_speed = max(_magnet_speed, initial_speed)

func set_buff_type(type: BuffType) -> void:
	buff_type = type
	_ensure_icon_sprite()
	_update_appearance()

func _update_appearance() -> void:
	_ensure_icon_sprite()
	if label:
		label.visible = false
		label.text = ""
	
	match buff_type:
		BuffType.VIDA:
			if icon_sprite:
				icon_sprite.texture = TEX_VIDA
		BuffType.ESCUDO:
			if icon_sprite:
				icon_sprite.texture = TEX_ESCUDO
		BuffType.EXPLOSION:
			if icon_sprite:
				icon_sprite.texture = TEX_EXPLOSION
		BuffType.MIDAS:
			if icon_sprite:
				icon_sprite.texture = TEX_MIDAS
		BuffType.ACELERON:
			if icon_sprite:
				icon_sprite.texture = TEX_ACELERON
		BuffType.TIME_STOP:
			if icon_sprite:
				icon_sprite.texture = TEX_TIME_STOP
		BuffType.FICHA:
			if icon_sprite:
				icon_sprite.texture = TEX_FICHA

	# Todos los recogibles tienen un tamaño exacto de 60px (excepto drop_coin a 50px)
	if icon_sprite and icon_sprite.texture:
		var tex_size: Vector2 = icon_sprite.texture.get_size()
		var max_dim: float = maxf(tex_size.x, tex_size.y)
		if max_dim > 0.0:
			var target_px: float = 50.0 if buff_type == BuffType.MIDAS else 60.0
			var target_scale: float = target_px / max_dim
			icon_sprite.scale = Vector2(target_scale, target_scale)

func _process(delta: float) -> void:
	if _is_collected:
		return
	if _magnet_target and is_instance_valid(_magnet_target):
		_magnet_speed = min(2400.0, _magnet_speed + 1700.0 * delta)
		global_position = global_position.move_toward(_magnet_target.global_position, _magnet_speed * delta)
		if global_position.distance_to(_magnet_target.global_position) < 36.0:
			_on_body_entered(_magnet_target)
	else:
		_time_passed += delta * 4.0
		position.y = _base_y + sin(_time_passed) * 6.0
		# Comprobación de seguridad por proximidad (garantiza recogida fluida al caminar encima)
		var player = get_tree().get_first_node_in_group("player") as Node2D
		if player and is_instance_valid(player):
			var dist = global_position.distance_to(player.global_position)
			if dist < 38.0:
				if not (player.has_method("can_interact") and not player.can_interact()):
					_on_body_entered(player)
			elif "magnetica_stacks" in player and player.magnetica_stacks > 0:
				var magnet_radius = 70.0 + (float(player.magnetica_stacks) * 35.0)
				if dist <= magnet_radius and can_vacuum:
					if not (player.has_method("can_interact") and not player.can_interact()):
						magnetize_to(player, 260.0 + (float(player.magnetica_stacks) * 40.0))

func _on_body_entered(body: Node2D) -> void:
	if _is_collected or not (body is Player):
		return
	if body.has_method("can_interact") and not body.can_interact():
		return
	_is_collected = true
	set_deferred("monitoring", false)
	
	var player := body as Player
	var combat_room = _find_combat_room()
	
	if SoundManager:
		match buff_type:
			BuffType.VIDA, BuffType.ESCUDO:
				SoundManager.play_card()
			BuffType.EXPLOSION:
				SoundManager.play_explosion()
			BuffType.MIDAS:
				SoundManager.play_coin()
			BuffType.ACELERON, BuffType.TIME_STOP, BuffType.FICHA:
				SoundManager.play_victory()
	
	match buff_type:
		BuffType.VIDA:
			player.heal(1)
			if player.has_method("activate_vida_buff"):
				player.activate_vida_buff(3.5)
		BuffType.ESCUDO:
			player.add_shields(1)
			if player.has_method("activate_escudo_buff"):
				player.activate_escudo_buff(5.0)
		BuffType.EXPLOSION:
			if combat_room and combat_room.has_method("trigger_explosion_buff"):
				combat_room.trigger_explosion_buff(global_position)
			else:
				# Fallback directo en enemigos
				for enemy in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(enemy) and enemy.has_method("take_damage"):
						var max_hp = enemy.get("max_health") if "max_health" in enemy else 10
						var dmg = max(1, int(ceil(float(max_hp) * 0.10)))
						enemy.take_damage(dmg)
		BuffType.MIDAS:
			if player.has_method("activate_midas"):
				player.activate_midas(15.0)
		BuffType.ACELERON:
			if player.has_method("activate_aceleron"):
				player.activate_aceleron(7.0)
		BuffType.TIME_STOP:
			if player.has_method("activate_time_stop"):
				player.activate_time_stop(4.0)
			if combat_room and combat_room.has_method("activate_time_stop"):
				combat_room.activate_time_stop(4.0)
			else:
				# Fallback directo congelando enemigos y proyectiles
				for enemy in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(enemy):
						enemy.set_physics_process(false)
						enemy.set_process(false)
				for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
					if is_instance_valid(proj):
						proj.set_physics_process(false)
						proj.set_process(false)
				get_tree().create_timer(4.0).timeout.connect(func():
					for enemy in get_tree().get_nodes_in_group("enemies"):
						if is_instance_valid(enemy):
							enemy.set_physics_process(true)
							enemy.set_process(true)
					for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
						if is_instance_valid(proj):
							proj.set_physics_process(true)
							proj.set_process(true)
				)
		BuffType.FICHA:
			player.add_chips(5)
			StarBurst.create_burst(get_parent(), global_position, Color("d070ff"), 1.35, 8)
				
	# Animación de recogida
	var tween := create_tween()
	tween.parallel().tween_property(self, "position:y", position.y - 40.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "scale", Vector2(1.5, 1.5), 0.28)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.28)
	tween.tween_callback(queue_free)

func _find_combat_room() -> Node2D:
	var curr = get_parent()
	while curr:
		if curr is CombatRoom:
			return curr
		curr = curr.get_parent()
	var tree = get_tree()
	if tree:
		var found = tree.get_first_node_in_group("combat_room")
		if found:
			return found
		if tree.current_scene and "current_combat_room" in tree.current_scene:
			return tree.current_scene.current_combat_room
	return null
