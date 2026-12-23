extends Control
class_name BossBar

## Barra de vida del jefe: aparece abajo al centro, con marcas de fase y rastro de daño.

const WIDTH: float = 660.0
const HEIGHT: float = 30.0
const SLANT: float = 14.0

var _boss: ReyAbismoBoss = null
var _shown: float = 1.0
var _trail: float = 1.0
var _shake: float = 0.0
var _time: float = 0.0
var _name: Label = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -WIDTH * 0.5 + 104.0
	offset_right = WIDTH * 0.5 + 104.0
	offset_top = -92.0
	offset_bottom = -26.0
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 28)
	_name.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	_name.add_theme_color_override("font_outline_color", Color(0.12, 0.0, 0.05))
	_name.add_theme_constant_override("outline_size", 9)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name)
	_name.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	visible = false

func show_boss(boss: ReyAbismoBoss) -> void:
	_boss = boss
	_shown = 0.0
	_trail = 0.0
	_name.text = tr("REY DEL ABISMO")
	visible = true
	modulate.a = 1.0
	boss.phase_changed.connect(func(_p): _shake = 1.0)
	UIMotion.enter(self, 0.9, Vector2(0, 90), 0.8, 0.5)

func hide_boss() -> void:
	_boss = null
	if not visible:
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): if not is_instance_valid(_boss): visible = false)

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var target: float = _boss.get_health_ratio() if is_instance_valid(_boss) else 0.0
	if target < _shown - 0.004 and _shown <= 1.0 and _trail >= _shown:
		_shake = maxf(_shake, 0.35)
	# Al entrar se llena; después baja al instante y el rastro claro la alcanza
	_shown = move_toward(_shown, target, delta * (0.75 if _shown < target else 6.0))
	_trail = maxf(_shown, move_toward(_trail, _shown, delta * 0.28))
	_shake = maxf(0.0, _shake - delta * 2.2)
	queue_redraw()

func _band(x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
	var k0: float = SLANT * (1.0 - (y0 / HEIGHT))
	var k1: float = SLANT * (1.0 - (y1 / HEIGHT))
	return PackedVector2Array([Vector2(x0 + k0, y0), Vector2(x1 + k0, y0), Vector2(x1 + k1, y1), Vector2(x0 + k1, y1)])

func _draw() -> void:
	var w: float = size.x - SLANT
	var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 7.0 * _shake
	draw_set_transform(Vector2(0, 36) + jitter)
	var color: Color = ReyAbismoBoss.PHASE_COLORS[_boss.phase - 1] if is_instance_valid(_boss) else ReyAbismoBoss.RED
	draw_colored_polygon(_band(-6, w + 6, -6, HEIGHT + 6), Color(color, 0.18 + 0.10 * sin(_time * 4.0)))
	draw_colored_polygon(_band(-3, w + 3, -3, HEIGHT + 3), Color(0.98, 0.8, 0.4))
	draw_colored_polygon(_band(0, w, 0, HEIGHT), Color(0.07, 0.05, 0.10))
	if _trail > 0.003:
		draw_colored_polygon(_band(2, 2 + (w - 4) * _trail, 3, HEIGHT - 3), Color(1.0, 0.93, 0.8, 0.9))
	if _shown > 0.003:
		draw_colored_polygon(_band(2, 2 + (w - 4) * _shown, 3, HEIGHT - 3), color.darkened(0.12))
		draw_colored_polygon(_band(2, 2 + (w - 4) * _shown, 4, HEIGHT * 0.42), Color(color.lightened(0.45), 0.75))
		var shine: float = fposmod(_time * 0.35, 1.4)
		if shine < _shown - 0.06:
			draw_colored_polygon(_band(2 + w * shine, 2 + w * (shine + 0.05), 3, HEIGHT - 3), Color(1, 1, 1, 0.28))
	for mark in [0.33, 0.66]:
		draw_colored_polygon(_band(w * mark - 2, w * mark + 2, -4, HEIGHT + 4), Color(0.98, 0.8, 0.4))
	draw_set_transform(Vector2.ZERO)
