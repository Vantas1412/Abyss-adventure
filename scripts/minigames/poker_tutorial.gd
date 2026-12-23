class_name PokerTutorial
extends Control

## Explicación del póker en 3 páginas con dibujos. Sale sola la primera vez que se juega y se
## puede volver a abrir con "¿Cómo se juega?".

signal closed

const GOLD: Color = Color(1.0, 0.84, 0.3)
const SOFT: Color = Color(0.78, 0.84, 0.95)
const PAGES: int = 3

var _page: int = 0
var _content: VBoxContainer = null
var _title: Label = null
var _dots: Label = null
var _back: Button = null
var _next: Button = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.05, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(880, 610)
	var sb := UIStyle.box(Color(0.08, 0.07, 0.13), GOLD, 22, 3)
	sb.set_content_margin_all(26.0)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	_title = PokerGuide.make_label("", 38, GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_content = VBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 14)
	v.add_child(_content)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 20)
	v.add_child(nav)
	_back = _make_button(UIStyle.DARK, func(): _go(_page - 1))
	nav.add_child(_back)
	_dots = PokerGuide.make_label("", 24, SOFT)
	_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dots.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nav.add_child(_dots)
	_next = _make_button(UIStyle.GREEN, func(): _go(_page + 1))
	nav.add_child(_next)
	visible = false

func _make_button(color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 66)
	UIStyle.button(b, color, 28)
	b.pressed.connect(func():
		if SoundManager:
			SoundManager.play_click()
		action.call())
	return b

func open() -> void:
	visible = true
	_go(0)

func _go(page: int) -> void:
	if page >= PAGES or page < 0:
		visible = false
		closed.emit()
		return
	_page = page
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	match page:
		0: _page_goal()
		1: _page_ranks()
		2: _page_turn()
	_back.text = tr("Saltar") if page == 0 else tr("Atrás")
	_next.text = tr("¡A jugar!") if page == PAGES - 1 else tr("Siguiente")
	_dots.text = "%d / %d" % [page + 1, PAGES]
	UIMotion.enter_all(_content.get_children(), 0.0, 0.07, Vector2(60, 0), 0.95)

func _add_text(text: String, font_size: int = 27, color: Color = SOFT) -> void:
	var l := PokerGuide.make_label(text, font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(l)

func _page_goal() -> void:
	_title.text = tr("La meta: tener mejor mano que el rival")
	_add_text(tr("Los dos reciben 3 cartas con números del 1 al 10."))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 44)
	_content.add_child(h)
	for side in [["Tú", [5, 5, 9], [0, 1], "Pareja"], ["VS", [], [], ""], ["Rival", [0, 0, 0], [], "Ocultas"]]:
		if side[0] == "VS":
			var vs := PokerGuide.make_label("VS", 46, GOLD)
			vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(vs)
			continue
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		h.add_child(v)
		for t in [[tr(side[0]), 28, Color.WHITE], null, [tr(side[3]), 24, GOLD]]:
			if t == null:
				var cards: Array[int] = []
				cards.assign(side[1])
				var marked: Array[int] = []
				marked.assign(side[2])
				v.add_child(PokerMiniHand.create(cards, marked, 74.0))
				continue
			var l := PokerGuide.make_label(t[0], t[1], t[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
	_add_text(tr("Las del rival están ocultas hasta el final. Se juega una sola ronda."))

func _page_ranks() -> void:
	_title.text = tr("Qué mano gana a cuál")
	_add_text(tr("La 1 es la mejor y la 4 la peor. Tendrás esta lista a la vista mientras juegas."), 23)
	for i in range(PokerGuide.RANKS.size()):
		var row := PokerGuide.make_rank_row(PokerGuide.RANKS[i], str(i + 1), true)
		var sb := UIStyle.box(Color(0.13, 0.14, 0.22), Color(0.3, 0.33, 0.5), 12, 2)
		sb.set_content_margin_all(8.0)
		row.add_theme_stylebox_override("panel", sb)
		row.custom_minimum_size.x = 560
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_content.add_child(row)

func _page_turn() -> void:
	_title.text = tr("Tu turno, paso a paso")
	var steps: Array = [
		["Cambia hasta 2 cartas", "Toca las que no te sirvan y pulsa Cambiar. Te marcamos las que conviene cambiar."],
		["Decide: jugar o retirarte", "Si crees que ganas, juega. Si no, retírate y pierdes solo la mitad de tu apuesta."],
		["Gana la mejor mano", "Se destapan las cartas. Si ganas te llevas oro, fichas y tickets."]
	]
	for i in range(steps.size()):
		var p := PanelContainer.new()
		var sb := UIStyle.box(Color(0.13, 0.14, 0.22), Color(0.3, 0.33, 0.5), 14, 2)
		sb.set_content_margin_all(12.0)
		p.add_theme_stylebox_override("panel", sb)
		_content.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 20)
		p.add_child(h)
		var n := PokerGuide.make_label(str(i + 1), 46, GOLD)
		n.custom_minimum_size.x = 40
		h.add_child(n)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		v.add_child(PokerGuide.make_label(tr(steps[i][0]), 29, Color.WHITE))
		var d := PokerGuide.make_label(tr(steps[i][1]), 22, SOFT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
	_add_text(tr("Antes de jugar puedes subir la apuesta: arriesgas más, pero el premio crece."), 23, GOLD)
