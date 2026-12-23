extends Area2D
class_name PickupItem

const ICON_COIN: Texture2D = preload("res://sprites/ui/Coin.png")
const ICON_CHIP: Texture2D = preload("res://sprites/ui/ficha.png")
const ICON_CHIP_GROUND: Texture2D = preload("res://sprites/ui/fichasuelo.png")
const ICON_HEART: Texture2D = preload("res://sprites/ui/corazon.png")
const ICON_DROP_CHIP: Texture2D = preload("res://sprites/ui/drop_ficha.png")

enum RewardType {
	GREEN_HEART,
	ONE_COIN,
	TWO_COINS,
	THREE_COINS,
	CHIP,
	CHIPS_STACK,
	PACT_CHIP
}

@export var reward_type: RewardType = RewardType.GREEN_HEART
@export var can_vacuum: bool = true

var _is_collected: bool = false
var _time_passed: float = 0.0
var _base_y: float = 0.0
var _magnet_target: Node2D = null
var _magnet_speed: float = 380.0

@onready var label: Label = $Label

func _ready() -> void:
	z_index = 10
	z_as_relative = false
	add_to_group("pickups")
	body_entered.connect(_on_body_entered)
	_base_y = position.y
	_update_label()
	queue_redraw()
	
	# Efecto de aparición elástica
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.2, 1.2), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.1)

func set_reward_type(type: RewardType) -> void:
	reward_type = type
	_update_label()
	queue_redraw()

func _update_label() -> void:
	if label:
		label.visible = false
		label.text = ""

func magnetize_to(target: Node2D, initial_speed: float = 0.0) -> void:
	if _is_collected or not can_vacuum:
		return
	_magnet_target = target
	if initial_speed > 0.0:
		_magnet_speed = max(_magnet_speed, initial_speed)

func _process(delta: float) -> void:
	if _is_collected:
		return
	if _magnet_target and is_instance_valid(_magnet_target):
		_magnet_speed = min(2400.0, _magnet_speed + 1700.0 * delta)
		global_position = global_position.move_toward(_magnet_target.global_position, _magnet_speed * delta)
		if global_position.distance_to(_magnet_target.global_position) < 32.0:
			_on_body_entered(_magnet_target)
	else:
		_time_passed += delta * 4.0
		# Flotación suave arriba y abajo
		position.y = _base_y + sin(_time_passed) * 6.0
		# Proximidad suave para recogida segura si no es magnetizado
		var player_node = get_tree().get_first_node_in_group("player") as Node2D
		if player_node and is_instance_valid(player_node):
			var dist = global_position.distance_to(player_node.global_position)
			if dist < 32.0:
				if not (player_node.has_method("can_interact") and not player_node.can_interact()):
					_on_body_entered(player_node)
			elif can_vacuum and player_node is Player and player_node.has_combo("iman_de_oro") and _time_passed > 1.2:
				if player_node.can_interact():
					magnetize_to(player_node, 420.0)
			elif "magnetica_stacks" in player_node and player_node.magnetica_stacks > 0:
				var magnet_radius = 70.0 + (float(player_node.magnetica_stacks) * 35.0)
				if dist <= magnet_radius and can_vacuum:
					if not (player_node.has_method("can_interact") and not player_node.can_interact()):
						magnetize_to(player_node, 260.0 + (float(player_node.magnetica_stacks) * 40.0))

func _on_body_entered(body: Node2D) -> void:
	if _is_collected or not (body is Player):
		return
	# Al limpiar la sala el jugador queda "en transición" y no puede interactuar: sin esta excepción
	# se perdía el botín que ya volaba hacia él (el del último enemigo y el del jefe)
	var flying_in: bool = _magnet_target == body and not body.is_dead
	if not flying_in and body.has_method("can_interact") and not body.can_interact():
		return
	_is_collected = true
	set_deferred("monitoring", false)
	
	var player := body as Player
	match reward_type:
		RewardType.GREEN_HEART:
			player.heal(1)
		RewardType.ONE_COIN:
			player.add_gold(1)
		RewardType.TWO_COINS:
			player.add_gold(2)
		RewardType.THREE_COINS:
			player.add_gold(3)
		RewardType.CHIP:
			player.add_chips(1)
		RewardType.CHIPS_STACK:
			player.add_chips(5)
		RewardType.PACT_CHIP:
			player.add_chips(1)
			
	# Animación de recolección
	var tween := create_tween()
	tween.parallel().tween_property(self, "position:y", position.y - 35.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "scale", Vector2(1.4, 1.4), 0.3)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)

func _draw() -> void:
	match reward_type:
		RewardType.GREEN_HEART:
			# Corazón verde: tamaño 60px centrado
			draw_texture_rect(ICON_HEART, Rect2(-30, -30, 60, 60), false)
			
		RewardType.ONE_COIN:
			# Moneda de oro única (+1 oro): tamaño 50px centrado (-10px reducido)
			draw_texture_rect(ICON_COIN, Rect2(-25, -25, 50, 50), false)
			
		RewardType.TWO_COINS:
			# Dos monedas de oro (+2 oro): cluster proporcionado a 50px
			draw_texture_rect(ICON_COIN, Rect2(-25, -15, 35, 35), false, Color(0.85, 0.85, 0.85, 0.95))
			draw_texture_rect(ICON_COIN, Rect2(-8, -23, 37, 37), false)

		RewardType.THREE_COINS:
			# Tres monedas de oro (botín de minijefe): cluster proporcionado a 50px
			draw_texture_rect(ICON_COIN, Rect2(-25, -10, 27, 27), false, Color(0.85, 0.85, 0.85, 0.95))
			draw_texture_rect(ICON_COIN, Rect2(-2, -10, 27, 27), false, Color(0.85, 0.85, 0.85, 0.95))
			draw_texture_rect(ICON_COIN, Rect2(-17, -25, 34, 34), false)

		RewardType.CHIP:
			# Ficha morada individual: tamaño 60px centrado
			draw_texture_rect(ICON_CHIP, Rect2(-30, -30, 60, 60), false)

		RewardType.CHIPS_STACK:
			# Pila de fichas colocables en el suelo: ancho de 60px centrado
			draw_texture_rect(ICON_CHIP_GROUND, Rect2(-30, -14, 60, 28), false)

		RewardType.PACT_CHIP:
			# Ficha especial del pacto de oro (drop_ficha.png): tamaño 60px centrado
			draw_texture_rect(ICON_DROP_CHIP, Rect2(-30, -30, 60, 60), false)
