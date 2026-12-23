extends Control
class_name TouchJoystick

signal input_vector_changed(vector: Vector2)

@export var max_radius: float = 90.0
@export var deadzone: float = 12.0

var output_vector: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _touch_index: int = -1
var _center_pos: Vector2 = Vector2.ZERO
var _handle_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	# mouse_filter PASS para que los botones con STOP encima capturen el clic prioritariamente
	mouse_filter = Control.MOUSE_FILTER_PASS
	output_vector = Vector2.ZERO
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var touch_idx = event.index if event is InputEventScreenTouch else 0
		if event.is_pressed():
			if not _is_dragging:
				_start_dragging(event.position, touch_idx)
				accept_event()
		else:
			if _is_dragging and _touch_index == touch_idx:
				_stop_dragging()
				accept_event()

	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var touch_idx = event.index if event is InputEventScreenDrag else 0
		if _is_dragging and _touch_index == touch_idx:
			_update_dragging(event.position)
			accept_event()

func _start_dragging(pos: Vector2, touch_idx: int) -> void:
	_is_dragging = true
	_touch_index = touch_idx
	_center_pos = pos
	_handle_pos = pos
	_calculate_vector(pos)
	queue_redraw()

func _update_dragging(pos: Vector2) -> void:
	var offset: Vector2 = pos - _center_pos
	if offset.length() > max_radius:
		offset = offset.normalized() * max_radius
	_handle_pos = _center_pos + offset
	_calculate_vector(_handle_pos)
	queue_redraw()

func _stop_dragging() -> void:
	_is_dragging = false
	_touch_index = -1
	output_vector = Vector2.ZERO
	input_vector_changed.emit(Vector2.ZERO)
	queue_redraw()

func _calculate_vector(pos: Vector2) -> void:
	var diff: Vector2 = pos - _center_pos
	var dist: float = diff.length()
	
	if dist < deadzone:
		output_vector = Vector2.ZERO
	else:
		var factor = clamp((dist - deadzone) / (max_radius - deadzone), 0.0, 1.0)
		output_vector = diff.normalized() * factor
		
	input_vector_changed.emit(output_vector)

func _draw() -> void:
	if not _is_dragging:
		return
	# Base exterior (círculo traslúcido)
	draw_circle(_center_pos, max_radius, Color(0.1, 0.15, 0.25, 0.45))
	draw_arc(_center_pos, max_radius, 0, TAU, 32, Color(0.3, 0.7, 1.0, 0.8), 3.0, true)
	
	# Palanca interior
	draw_circle(_handle_pos, 32.0, Color(0.2, 0.5, 0.9, 0.8))
	draw_circle(_handle_pos, 16.0, Color(0.6, 0.9, 1.0, 0.95))
