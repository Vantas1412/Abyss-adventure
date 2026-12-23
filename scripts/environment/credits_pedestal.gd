extends Area2D
class_name CreditsPedestal

signal credits_triggered

@onready var label: Label = $Label
@onready var icon_label: Label = $IconLabel

var _base_icon_y: float = -22.0
var _cooldown_timer: float = 0.5
var _spawn_overlapping: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if icon_label:
		_base_icon_y = icon_label.position.y
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_spawn_overlapping = false

func _update_visuals() -> void:
	if label:
		label.text = tr("Créditos")

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	if icon_label:
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		icon_label.position.y = _base_icon_y + sin(t * 2.8) * 4.5
		icon_label.rotation = deg_to_rad(sin(t * 1.8) * 4.0)

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		if _cooldown_timer <= 0.0:
			_cooldown_timer = 0.8
			credits_triggered.emit()

func _draw() -> void:
	# Pedestal de piedra gris/violácea base
	draw_rect(Rect2(-36, 10, 72, 26), Color(0.14, 0.14, 0.22, 0.95), true)
	draw_rect(Rect2(-36, 10, 72, 26), Color(0.55, 0.55, 0.75, 0.9), false, 2.0)
	# Moldura superior del pedestal
	draw_rect(Rect2(-42, 4, 84, 10), Color(0.22, 0.22, 0.34, 1.0), true)
	draw_rect(Rect2(-42, 4, 84, 10), Color(0.70, 0.70, 0.95, 1.0), false, 2.0)
