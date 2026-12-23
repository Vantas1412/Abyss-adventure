extends Area2D
class_name DoorExit

signal door_triggered

@export var is_open: bool = true
@export var theme_color: Color = Color(0.2, 0.8, 0.4, 0.7)
@export var border_color: Color = Color(0.4, 1.0, 0.6)
@export var door_title: String = ""

@onready var label: Label = $Label

var _arm_timer: float = 0.8

func _ready() -> void:
	_arm_timer = 0.8
	body_entered.connect(_on_body_entered)
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _process(delta: float) -> void:
	if is_open:
		queue_redraw()
	if _arm_timer > 0.0:
		_arm_timer -= delta
		if _arm_timer <= 0.0:
			for b in get_overlapping_bodies():
				if is_open and b is Player:
					if b.has_method("can_interact") and not b.can_interact():
						continue
					door_triggered.emit()
					break

func set_door_state(open: bool, text: String = "") -> void:
	is_open = open
	if text != "":
		door_title = text
	_update_visuals()

func set_door_theme(col: Color, border: Color) -> void:
	theme_color = col
	border_color = border
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if _arm_timer <= 0.0 and is_open and body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			return
		door_triggered.emit()

func _update_visuals() -> void:
	if label:
		if door_title != "":
			label.text = tr(door_title)
		else:
			label.text = tr("SALIDA") if is_open else tr("CERRADO")
	queue_redraw()

func _draw() -> void:
	var color := theme_color if is_open else Color(0.6, 0.1, 0.1, 0.7)
	var b_color := border_color if is_open else Color(0.9, 0.2, 0.2)
	
	# Marco de puerta
	draw_rect(Rect2(-45, -30, 90, 60), color, true)
	draw_rect(Rect2(-45, -30, 90, 60), b_color, false, 3.0)
	
	# Puerta abierta: franjas de luz que suben y flecha que invita a pasar
	if is_open:
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		for i in range(3):
			var k: float = fmod(t * 0.55 + float(i) / 3.0, 1.0)
			draw_rect(Rect2(-43, lerpf(24.0, -28.0, k), 86, 4), Color(b_color.r, b_color.g, b_color.b, 0.55 * sin(k * PI)), true)
		var bob: float = sin(t * 4.0) * 4.0
		var points = PackedVector2Array([
			Vector2(0, -18 + bob),
			Vector2(-15, 8 + bob),
			Vector2(15, 8 + bob)
		])
		draw_colored_polygon(points, Color(1.0, 1.0, 1.0, 0.9))
