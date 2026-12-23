extends Control
class_name DashButton

## Botón de dash: sirve para pulsarlo en táctil y como indicador de recarga en PC.

signal dash_pressed

const ICON: Texture2D = preload("res://sprites/ui/icono_dash.png")
const DIAMETER: float = 104.0

var player: Player = null
var _ready_flash: float = 0.0
var _was_ready: bool = true
var _time: float = 0.0
var _press: float = 0.0
var _hint: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -DIAMETER - 26.0
	offset_right = -26.0
	offset_top = -DIAMETER - 44.0
	offset_bottom = -44.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		_hint = Label.new()
		_hint.text = tr("ESPACIO")
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.add_theme_font_size_override("font_size", 20)
		_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.1))
		_hint.add_theme_constant_override("outline_size", 7)
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_hint)
		_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_hint.offset_top = 2.0
		_hint.offset_bottom = 30.0
		LocalizationManager.language_changed.connect(func(_l): _hint.text = tr("ESPACIO"))

func _gui_input(event: InputEvent) -> void:
	var tap: bool = event is InputEventScreenTouch and event.pressed
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if tap or click:
		_press = 1.0
		dash_pressed.emit()
		accept_event()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(player):
		return
	_time += delta
	_press = maxf(0.0, _press - delta * 5.0)
	_ready_flash = maxf(0.0, _ready_flash - delta * 2.4)
	var is_ready: bool = player.dash_cooldown_timer <= 0.0
	if is_ready and not _was_ready:
		_ready_flash = 1.0
	_was_ready = is_ready
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var c: Vector2 = size * 0.5
	var r: float = DIAMETER * 0.5
	var left: float = clampf(player.dash_cooldown_timer / player.get_dash_cooldown(), 0.0, 1.0)
	var s: float = 1.0 - 0.12 * _press + 0.16 * _ready_flash
	draw_set_transform(c, 0.0, Vector2(s, s))
	if left <= 0.0:
		draw_circle(Vector2.ZERO, r + 5.0 + 3.0 * sin(_time * 3.5), Color(0.4, 0.85, 1.0, 0.22))
	draw_texture_rect(ICON, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color.WHITE if left <= 0.0 else Color(0.45, 0.5, 0.62, 0.9))
	if left > 0.0:
		var pts := PackedVector2Array([Vector2.ZERO])
		for i in range(25):
			pts.append(Vector2.from_angle(-PI * 0.5 - TAU * left * float(i) / 24.0) * r * 0.94)
		draw_colored_polygon(pts, Color(0.02, 0.03, 0.08, 0.55))
		draw_arc(Vector2.ZERO, r * 0.96, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - left), 36, Color(0.65, 0.95, 1.0), 5.0)
	if _ready_flash > 0.0:
		draw_arc(Vector2.ZERO, r + 26.0 * (1.0 - _ready_flash), 0.0, TAU, 36, Color(0.75, 0.97, 1.0, _ready_flash), 5.0)
	draw_set_transform(Vector2.ZERO)
