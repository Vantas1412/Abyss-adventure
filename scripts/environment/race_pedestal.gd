extends Area2D
class_name RacePedestal

signal race_pedestal_triggered

@export var float_speed: float = 3.2
@export var float_amplitude: float = 5.0

@onready var label: Label = $Label
@onready var base_sprite: Sprite2D = $BaseSprite if has_node("BaseSprite") else null
@onready var icon_sprite: Sprite2D = $IconSprite if has_node("IconSprite") else null

var _base_icon_y: float = -56.0
var _spawn_overlapping: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if icon_sprite:
		_base_icon_y = icon_sprite.position.y
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_spawn_overlapping = false

func _process(delta: float) -> void:
	PedestalMotion.animate(self, base_sprite, icon_sprite, _base_icon_y, float_speed, float_amplitude, delta)

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		race_pedestal_triggered.emit()

func _update_visuals() -> void:
	if label:
		label.text = tr("Carrera")
		label.modulate = Color(1.0, 0.85, 0.3, 1.0)
