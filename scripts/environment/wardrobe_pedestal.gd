extends Area2D
class_name WardrobePedestal

## WardrobePedestal
## Pedestal de Vestuario en el Lobby para cambiar y previsualizar aspectos (skins).

signal wardrobe_triggered

@export var float_speed: float = 3.2
@export var float_amplitude: float = 5.0

@onready var label: Label = $Label
@onready var base_sprite: Sprite2D = $BaseSprite if has_node("BaseSprite") else null
@onready var icon_sprite: Sprite2D = $IconSprite if has_node("IconSprite") else null

var _base_icon_y: float = -56.0
var _cooldown_timer: float = 0.5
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

func _update_visuals() -> void:
	if label:
		label.text = tr("Vestuario")

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	PedestalMotion.animate(self, base_sprite, icon_sprite, _base_icon_y, float_speed, float_amplitude, delta)

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		if _cooldown_timer <= 0.0:
			_cooldown_timer = 0.8
			wardrobe_triggered.emit()
