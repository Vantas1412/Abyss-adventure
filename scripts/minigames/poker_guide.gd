class_name PokerGuide
extends Control

## Ayuda siempre visible a los lados de la mesa de póker.
## Izquierda: qué mano gana a cuál, con la tuya resaltada. Derecha: en qué paso vas, tu apuesta
## y qué ganas o pierdes exactamente con cada decisión.

signal raise_pressed

const GOLD: Color = Color(1.0, 0.84, 0.3)
const COIN: Texture2D = preload("res://sprites/ui/Coin.png")
const CHIP: Texture2D = preload("res://sprites/ui/ficha.png")
const TICKET: Texture2D = preload("res://sprites/ui/ticket.png")
const PANEL_WIDTH: float = 322.0

## De mejor a peor: categoría, nombre, explicación, ejemplo y cartas que forman la jugada
const RANKS: Array[Dictionary] = [
	{"rank": 4, "name": "Trío", "desc": "3 números iguales", "cards": [7, 7, 7], "marked": [0, 1, 2]},
	{"rank": 3, "name": "Escalera", "desc": "3 números seguidos", "cards": [4, 5, 6], "marked": [0, 1, 2]},
	{"rank": 2, "name": "Pareja", "desc": "2 números iguales", "cards": [9, 9, 3], "marked": [0, 1]},
	{"rank": 1, "name": "Carta Alta", "desc": "Nada: cuenta la mayor", "cards": [2, 5, 10], "marked": [2]}
]
const STEPS: Array[String] = ["Cambia hasta 2 cartas", "Decide: jugar o retirarte", "Gana la mejor mano"]

var _rank_rows: Dictionary = {}
var _step_rows: Array[PanelContainer] = []
var _titles: Dictionary = {}
var _bet_label: Label = null
var _raise_btn: Button = null
var _win_box: HBoxContainer = null
var _lose_label: Label = null
var _fold_label: Label = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_left()
	_build_right()

static func make_label(text: String, font_size: int, color: Color = Color(0.92, 0.95, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func make_icon(texture: Texture2D, size_px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size_px, size_px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Filas de "qué gana a qué". También las usa el tutorial, en grande.
static func make_rank_row(info: Dictionary, position_text: String, big: bool = false) -> PanelContainer:
	var row := PanelContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12 if not big else 22)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var pos := make_label(position_text, 26 if not big else 34, GOLD)
	pos.custom_minimum_size.x = 24 if not big else 44
	h.add_child(pos)
	var cards: Array[int] = []
	cards.assign(info["cards"])
	var marked: Array[int] = []
	marked.assign(info["marked"])
	var mini := PokerMiniHand.create(cards, marked, 28.0 if not big else 46.0)
	mini.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mini)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(make_label(TranslationServer.translate(info["name"]), 23 if not big else 32))
	v.add_child(make_label(TranslationServer.translate(info["desc"]), 16 if not big else 23, Color(0.7, 0.76, 0.88)))
	return row

func _make_side(right: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.08, 0.14, 0.95), Color(0.33, 0.36, 0.52), 16, 2))
	add_child(panel)
	panel.anchor_left = 1.0 if right else 0.0
	panel.anchor_right = panel.anchor_left
	panel.offset_left = -PANEL_WIDTH - 16.0 if right else 16.0
	panel.offset_right = -16.0 if right else PANEL_WIDTH + 16.0
	panel.offset_top = 78.0
	panel.grow_vertical = Control.GROW_DIRECTION_END
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	return v

func _add_title(parent: Control, key: String) -> void:
	var l := make_label(tr(key), 24, GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)

func _build_left() -> void:
	var v := _make_side(false)
	_add_title(v, "QUÉ GANA A QUÉ")
	for i in range(RANKS.size()):
		var row := make_rank_row(RANKS[i], str(i + 1))
		v.add_child(row)
		_rank_rows[int(RANKS[i]["rank"])] = row
	var note := make_label(tr("Si tienen la misma jugada, gana el número más alto. Los colores no importan."), 16, Color(0.7, 0.76, 0.88))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)
	set_hand(0)

func _build_right() -> void:
	var v := _make_side(true)
	_add_title(v, "PASOS")
	for i in range(STEPS.size()):
		var row := PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		h.add_child(make_label(str(i + 1), 26, GOLD))
		h.add_child(make_label(tr(STEPS[i]), 20))
		v.add_child(row)
		_step_rows.append(row)
	v.add_child(HSeparator.new())
	_add_title(v, "TU APUESTA")
	_bet_label = make_label("", 21)
	_bet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_bet_label)
	_raise_btn = Button.new()
	_raise_btn.focus_mode = Control.FOCUS_NONE
	_raise_btn.custom_minimum_size.y = 50
	UIStyle.button(_raise_btn, UIStyle.GOLD, 21)
	_raise_btn.pressed.connect(func(): raise_pressed.emit())
	v.add_child(_raise_btn)
	_win_box = HBoxContainer.new()
	_win_box.add_theme_constant_override("separation", 5)
	_win_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_win_box)
	_lose_label = make_label("", 20, Color(1.0, 0.48, 0.45))
	v.add_child(_lose_label)
	_fold_label = make_label("", 20, Color(0.78, 0.82, 0.92))
	v.add_child(_fold_label)
	set_step(0)

func _highlight(row: PanelContainer, on: bool, dim: bool) -> void:
	var sb := UIStyle.box(Color(0.30, 0.23, 0.07, 0.95) if on else Color(0.12, 0.13, 0.20, 0.6), GOLD if on else Color(0, 0, 0, 0), 10, 2)
	sb.set_content_margin_all(6.0)
	row.add_theme_stylebox_override("panel", sb)
	row.modulate.a = 0.55 if dim else 1.0

## rank: PokerRules.HandRank de tu mano (0 = ninguna resaltada)
func set_hand(rank: int) -> void:
	for r in _rank_rows:
		var was: bool = _rank_rows[r].get_meta("on", false)
		_highlight(_rank_rows[r], r == rank, false)
		_rank_rows[r].set_meta("on", r == rank)
		if r == rank and not was and is_inside_tree():
			UIMotion.punch(_rank_rows[r], 1.08, 0.3)

func set_step(step: int) -> void:
	for i in range(_step_rows.size()):
		_highlight(_step_rows[i], i == step, i < step)

func set_stakes(total: int, bet: int, next_bet: int, win: Dictionary, fold_loss: int) -> void:
	_bet_label.text = tr("%d de tus %d de oro") % [bet, total]
	_raise_btn.text = tr("Subir a %d") % next_bet if next_bet > 0 else tr("Apuesta máxima")
	_raise_btn.icon = COIN if next_bet > 0 else null
	_raise_btn.add_theme_constant_override("icon_max_width", 28)
	for c in _win_box.get_children():
		_win_box.remove_child(c)
		c.queue_free()
	var green := Color(0.42, 0.95, 0.5)
	_win_box.add_child(make_label(tr("Si ganas:"), 20, green))
	for pair in [[win["gold"], COIN], [win["chips"], CHIP], [win["tickets"], TICKET]]:
		if int(pair[0]) > 0:
			_win_box.add_child(make_label("+%d" % pair[0], 21, green))
			_win_box.add_child(make_icon(pair[1], 24.0))
	_lose_label.text = tr("Si pierdes: -%d de oro") % bet
	_fold_label.text = tr("Si te retiras: -%d de oro") % fold_loss

func set_raise_enabled(enabled: bool) -> void:
	_raise_btn.disabled = not enabled

func pulse_stakes() -> void:
	UIMotion.punch(_bet_label, 1.25, 0.25)
	UIMotion.punch(_win_box, 1.12, 0.25)
