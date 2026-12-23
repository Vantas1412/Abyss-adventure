extends Label
class_name FloatingText

## Texto corto que salta sobre un punto de la sala y se desvanece.

static func spawn(parent: Node, pos: Vector2, p_text: String, color: Color = Color.WHITE, font_size: int = 26) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var l := FloatingText.new()
	l.text = p_text
	l.z_index = 60
	l.z_as_relative = false
	l.top_level = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.08, 0.95))
	l.add_theme_constant_override("outline_size", int(font_size * 0.35))
	parent.add_child(l)
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size * 0.5
	l.global_position = pos - l.size * 0.5
	l.scale = Vector2(0.3, 0.3)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2(1.15, 1.15), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.08)
	tw.parallel().tween_property(l, "global_position:y", l.global_position.y - 46.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.tween_callback(l.queue_free)
