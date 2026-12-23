extends RefCounted
class_name UIStyle

## Botones con el mismo aspecto en todos los menús (Bazar, Vestuario, Carrera, pantalla de muerte).

const GREEN := Color("1fae5b")
const BLUE := Color("2b74d9")
const PURPLE := Color("7a3fe0")
const GOLD := Color("d8890f")
const DARK := Color("272c3d")

static func box(bg: Color, border: Color, radius: int = 16, border_w: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb

static func button(btn: Button, color: Color, font_size: int = 28) -> void:
	if not btn:
		return
	var normal := box(color, color.lightened(0.45))
	normal.border_width_bottom = 6
	normal.border_color = color.lightened(0.4)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = color.lightened(0.14)
	hover.border_color = Color.WHITE
	var pressed: StyleBoxFlat = normal.duplicate()
	pressed.bg_color = color.darkened(0.18)
	var disabled := box(Color(0.13, 0.14, 0.19, 0.95), Color(0.30, 0.33, 0.42))
	disabled.border_width_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		btn.add_theme_color_override(state, Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.66, 0.76))
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.85))
	btn.add_theme_constant_override("outline_size", 6)
	btn.add_theme_constant_override("h_separation", 12)
