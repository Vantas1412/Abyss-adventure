class_name PokerMiniHand
extends Control

## Mano de ejemplo en miniatura (3 cartas dibujadas) para explicar las jugadas del póker.
## Un valor 0 dibuja la carta boca abajo; las cartas marcadas llevan borde dorado.

const SUIT_COLORS: Array[Color] = [Color(0.72, 0.45, 1.0), Color(1.0, 0.35, 0.3), Color(0.25, 0.75, 1.0), Color(0.3, 0.95, 0.5)]

var values: Array[int] = []
var marked: Array[int] = []
var card_width: float = 30.0

static func create(p_values: Array[int], p_marked: Array[int] = [], width: float = 30.0) -> PokerMiniHand:
	var m := PokerMiniHand.new()
	m.values = p_values
	m.marked = p_marked
	m.card_width = width
	m.custom_minimum_size = Vector2(width * 3.0 + width * 0.3, width * 1.36)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m

func _draw() -> void:
	var font: Font = get_theme_default_font()
	var h: float = card_width * 1.36
	var font_size: int = int(card_width * 0.72)
	for i in range(values.size()):
		var rect := Rect2(float(i) * card_width * 1.15, 0.0, card_width, h)
		var hidden: bool = values[i] == 0
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(card_width * 0.16))
		sb.set_border_width_all(maxi(1, int(card_width * 0.07)))
		sb.bg_color = Color(0.17, 0.10, 0.26) if hidden else Color(0.12, 0.13, 0.19)
		sb.border_color = Color(1.0, 0.84, 0.3) if marked.has(i) else Color(0.4, 0.44, 0.58)
		draw_style_box(sb, rect)
		var text: String = "?" if hidden else str(values[i])
		var color: Color = Color(1.0, 0.84, 0.3) if hidden else SUIT_COLORS[(i * 2 + values[i]) % 4]
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, rect.position + Vector2((card_width - w) * 0.5, h * 0.5 + font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
