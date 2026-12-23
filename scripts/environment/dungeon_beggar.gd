extends Area2D
class_name DungeonBeggar

signal beggar_interaction_requested

@export var is_claimed: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var label: Label = $Label
@onready var dialog_bubble: Label = $DialogBubble

var _base_y: float = 0.0
var _spawn_overlapping: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if sprite:
		_base_y = sprite.position.y
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_spawn_overlapping = false

func _process(delta: float) -> void:
	if not is_claimed and sprite:
		var t = Time.get_ticks_msec() / 1000.0
		# Pequeño balanceo de respiración
		sprite.position.y = _base_y + sin(t * 2.5) * 3.0
		if dialog_bubble and dialog_bubble.visible:
			dialog_bubble.position.y = -115.0 + sin(t * 3.0) * 3.0

func _on_body_entered(body: Node2D) -> void:
	if not is_claimed and body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		beggar_interaction_requested.emit()

func set_claimed(claimed: bool) -> void:
	is_claimed = claimed
	_update_visuals()

func _update_visuals() -> void:
	if dialog_bubble:
		dialog_bubble.visible = false
	if label:
		# Sin nombre sobre el NPC: solo agradece después de recibir la ayuda
		label.visible = is_claimed
		if is_claimed:
			label.text = tr("¡Gracias!")
			label.modulate = Color(0.75, 1.0, 0.8, 1.0)
