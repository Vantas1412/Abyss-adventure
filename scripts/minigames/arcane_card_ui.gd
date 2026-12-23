class_name ArcaneCardUI
extends Control

## ArcaneCardUI
## Representación visual e interactiva de una carta de Poker Arcano.

signal clicked(card_ui: ArcaneCardUI)

var card_data: Dictionary = {}
var is_face_up: bool = true
var is_selected: bool = false
var is_interactive: bool = false
var _suggest_tag: Label = null

@onready var front_panel: PanelContainer = $FrontPanel
@onready var back_panel: PanelContainer = $BackPanel
@onready var selection_border: Panel = $SelectionBorder
@onready var value_label_top: Label = $FrontPanel/MarginContainer/VBoxContainer/TopRow/ValueLabelTop
@onready var suit_label_top: Label = $FrontPanel/MarginContainer/VBoxContainer/TopRow/SuitLabelTop
@onready var center_value: Label = $FrontPanel/MarginContainer/VBoxContainer/CenterBox/CenterValue
@onready var center_suit: Label = $FrontPanel/MarginContainer/VBoxContainer/CenterBox/CenterSuit
@onready var suit_name_label: Label = $FrontPanel/MarginContainer/VBoxContainer/SuitNameLabel
@onready var discard_tag: Label = $DiscardTag
@onready var button: Button = $ClickButton

func _ready() -> void:
	if button:
		button.pressed.connect(_on_button_pressed)
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())
	_update_visuals()

func set_card_data(data: Dictionary, face_up: bool = true, interactive: bool = false) -> void:
	card_data = data
	is_face_up = face_up
	is_interactive = interactive
	is_selected = false
	_update_visuals()

func set_face_up(face_up: bool, animated: bool = false) -> void:
	if animated and is_face_up != face_up:
		if SoundManager:
			SoundManager.play_card()
		var tw := create_tween()
		tw.tween_property(self, "scale:x", 0.05, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			is_face_up = face_up
			_update_visuals()
		)
		tw.tween_property(self, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		is_face_up = face_up
		_update_visuals()

func set_selected(selected: bool) -> void:
	is_selected = selected
	_update_selection_state()

## Etiqueta discreta en las cartas que conviene cambiar
func set_suggested(suggested: bool) -> void:
	if suggested and not _suggest_tag:
		_suggest_tag = Label.new()
		_suggest_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_suggest_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_suggest_tag.add_theme_font_size_override("font_size", 18)
		_suggest_tag.add_theme_color_override("font_color", Color(0.16, 0.10, 0.0))
		var sb := UIStyle.box(Color(1.0, 0.84, 0.3), Color(1.0, 0.95, 0.7), 8, 2)
		sb.set_content_margin_all(3.0)
		_suggest_tag.add_theme_stylebox_override("normal", sb)
		add_child(_suggest_tag)
		_suggest_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_suggest_tag.offset_left = 58.0
		_suggest_tag.offset_right = -8.0
		_suggest_tag.offset_top = 10.0
	if _suggest_tag:
		_suggest_tag.text = tr("Cambia esta")
		_suggest_tag.set_meta("on", suggested)
		_suggest_tag.visible = suggested and not is_selected

func toggle_selected() -> void:
	set_selected(not is_selected)

func _update_selection_state() -> void:
	if selection_border:
		selection_border.visible = is_selected
	if discard_tag:
		discard_tag.visible = is_selected
	if _suggest_tag:
		_suggest_tag.visible = _suggest_tag.get_meta("on", false) and not is_selected
		
	# Pequeña elevación visual al seleccionarse
	var target_y = -12.0 if is_selected else 0.0
	var tw := create_tween()
	tw.tween_property(self, "position:y", target_y, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_button_pressed() -> void:
	if not is_interactive:
		return
	if SoundManager:
		SoundManager.play_card()
	clicked.emit(self)

func _update_visuals() -> void:
	if not front_panel or not back_panel:
		return
		
	front_panel.visible = is_face_up
	back_panel.visible = not is_face_up
	if selection_border:
		selection_border.visible = is_selected and is_face_up
	if discard_tag:
		discard_tag.visible = is_selected and is_face_up
		discard_tag.text = tr("CAMBIAR")
	if button:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if is_interactive else Control.MOUSE_FILTER_IGNORE
		
	if card_data.is_empty():
		return
		
	var val_str = str(card_data.get("value", "?"))
	var suit_sym = str(card_data.get("suit_symbol", "🔮"))
	var suit_name = str(card_data.get("suit_name", "Arcano"))
	var color: Color = card_data.get("color", Color.WHITE)
	
	if value_label_top:
		value_label_top.text = val_str
		value_label_top.modulate = color
	if suit_label_top:
		suit_label_top.text = suit_sym
	if center_value:
		center_value.text = val_str
		center_value.modulate = color
	if center_suit:
		center_suit.text = suit_sym
	if suit_name_label:
		suit_name_label.text = tr(suit_name)
		suit_name_label.modulate = color
