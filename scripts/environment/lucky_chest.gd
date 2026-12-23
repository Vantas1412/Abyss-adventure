extends Area2D
class_name LuckyChest

signal chest_opened(reward: String)

@export var is_opened: bool = false
@onready var label: Label = $Label

var rewards = [
	"Carta: Espada Llameante (+30% Daño)",
	"Carta: Suerte del Tahúr (+50% Oro)",
	"Carta: Escudo de Diamante (+40 HP)",
	"Jackpot: ¡Doble Recompensa!"
]

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _update_visuals() -> void:
	if label and not is_opened:
		label.text = tr("[ Cofre de la Suerte ]")
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if is_opened:
		return
	if body is Player:
		open_chest()

func open_chest() -> void:
	is_opened = true
	var random_reward = rewards[randi() % rewards.size()]
	if label:
		label.text = "¡%s!" % random_reward
		label.modulate = Color(1.0, 0.85, 0.2)
	
	# Efecto de escala
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.25, 1.25), 0.15)
	tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.1)
	
	chest_opened.emit(random_reward)
	queue_redraw()

func _draw() -> void:
	var chest_color = Color(0.8, 0.6, 0.15) if not is_opened else Color(0.4, 0.35, 0.25)
	var lock_color = Color(1.0, 0.9, 0.3) if not is_opened else Color(0.6, 0.5, 0.3)
	
	# Base del cofre
	draw_rect(Rect2(-24, -18, 48, 36), chest_color, true)
	draw_rect(Rect2(-24, -18, 48, 36), Color(0.15, 0.1, 0.05), false, 2.5)
	
	# Cerradura / Detalle
	draw_circle(Vector2(0, 0), 6.0, lock_color)
