extends PanelContainer
class_name ComboPopup

## Aviso de combo desbloqueado: las dos cartas chocan y aparece el efecto que activan.

var _queue: Array[String] = []
var _busy: bool = false
var _cards: Array[TextureRect] = []
var _title: Label = null
var _desc: Label = null
var _style: StyleBoxFlat = null
var _box: HBoxContainer = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = UIStyle.box(Color(0.05, 0.06, 0.12, 0.96), Color.WHITE, 22, 4)
	_style.shadow_size = 18
	add_theme_stylebox_override("panel", _style)
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", 18)
	add_child(_box)
	for i in range(2):
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(76, 90)
		_cards.append(t)
		_box.add_child(t)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	_box.add_child(vb)
	_title = _make_label(34, vb)
	_desc = _make_label(22, vb)
	_ignore_mouse(self)
	visible = false

func _make_label(font_size: int, parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.07))
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l

func _ignore_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)

func push(combo_id: String) -> void:
	_queue.append(combo_id)
	if not _busy:
		_show_next()

func _show_next() -> void:
	if _queue.is_empty():
		_busy = false
		visible = false
		return
	_busy = true
	var combo: Dictionary = CardCombos.COMBOS[_queue.pop_front()]
	var color: Color = combo["color"]
	_style.border_color = color
	_style.shadow_color = Color(color, 0.45)
	for i in range(2):
		_cards[i].texture = load(CardManager.CARD_TEXTURES[combo["cards"][i]])
	_title.text = tr("¡COMBO! %s") % tr(combo["name"])
	_title.add_theme_color_override("font_color", color.lightened(0.25))
	_desc.text = tr(combo["desc"])
	visible = true
	reset_size()
	position = Vector2((get_parent_control().size.x - size.x) * 0.5, 108.0)
	UIMotion.enter(self, 0.0, Vector2(0, -170), 0.7, 0.45)
	UIMotion.enter(_cards[0], 0.12, Vector2(-120, 0), 0.6, 0.35)
	UIMotion.enter(_cards[1], 0.12, Vector2(120, 0), 0.6, 0.35)
	if SoundManager:
		SoundManager.play_sound("victory", 1.45, -5.0)
	var tw := create_tween()
	tw.tween_interval(3.4)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_show_next)
