extends Area2D
class_name ShieldPedestal

signal shield_pedestal_triggered

@export var is_claimed: bool = false
@onready var label: Label = $Label
@onready var icon_label: Label = $IconLabel

var _base_icon_y: float = -22.0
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

func _process(_delta: float) -> void:
	if not is_claimed and icon_label:
		var t = Time.get_ticks_msec() / 1000.0
		icon_label.position.y = _base_icon_y + sin(t * 3.5) * 6.0
		icon_label.rotation = deg_to_rad(sin(t * 2.2) * 6.0)

func _on_body_entered(body: Node2D) -> void:
	if not is_claimed and body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		shield_pedestal_triggered.emit()

func set_claimed(claimed: bool) -> void:
	is_claimed = claimed
	_update_visuals()

func _update_visuals() -> void:
	if label:
		if is_claimed:
			label.text = tr("Activo")
			label.modulate = Color(0.55, 0.6, 0.7, 0.6)
		else:
			label.text = tr("Escudo")
			label.modulate = Color(0.4, 0.85, 1.0, 1.0)
			
	if icon_label:
		icon_label.visible = not is_claimed
		
	queue_redraw()

func _draw() -> void:
	# Pedestal de piedra base
	draw_rect(Rect2(-36, 10, 72, 26), Color(0.12, 0.16, 0.26, 0.95), true)
	draw_rect(Rect2(-36, 10, 72, 26), Color(0.25, 0.45, 0.70, 0.9), false, 2.0)
	# Moldura superior del pedestal
	draw_rect(Rect2(-42, 4, 84, 10), Color(0.18, 0.28, 0.44, 1.0), true)
	draw_rect(Rect2(-42, 4, 84, 10), Color(0.35, 0.65, 0.95, 1.0), false, 2.0)
