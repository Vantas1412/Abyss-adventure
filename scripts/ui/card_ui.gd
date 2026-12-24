extends Control
class_name CardUI

signal card_selected(card_id: String)
signal card_buy_requested(card_id: String, price: int)

const CARD_WIDTH: float = 190.0
const CARD_HEIGHT: float = 224.0
const CARD_CORNER_RADIUS: float = 4.0

const NORMAL_MAP_RARE: Texture2D = preload("res://sprites/ui/cards/normal mapcarta.png")
const NORMAL_MAP_MATTE: Texture2D = preload("res://sprites/ui/cards/normal map matecarta.png")
const BACK_CARD_TEXTURE: Texture2D = preload("res://sprites/ui/cards/backcardcarta.png")
const CARD_SHADER: Shader = preload("res://shaders/tcg_foil_card.gdshader")
const CARD_RAINBOW_GLOW_SHADER: Shader = preload("res://shaders/card_rainbow_glow.gdshader")
const GLITTER_PARTICLE_TEX: Texture2D = preload("res://sprites/particles/glitter.png")
const ICON_COIN: Texture2D = preload("res://sprites/ui/Coin.png")

## Tamaño en pantalla. Textos, márgenes y brillo se calculan a partir del ancho (ver set_card_width).
var card_size: Vector2 = Vector2(CARD_WIDTH, CARD_HEIGHT)

var card_data: Dictionary = {}
var is_shop_mode: bool = false
var card_price: int = 0
var can_afford: bool = true
var is_face_down: bool = false
var is_purchased: bool = false
var _glitter_particles: CPUParticles2D = null

@onready var visual_root: Control = $VisualRoot
@onready var card_glow: Control = $VisualRoot.get_node_or_null("CardGlow")
@onready var texture_rect: TextureRect = $VisualRoot/CardTexture
@onready var mystery_label: Label = $VisualRoot.get_node_or_null("MysteryLabel")
@onready var header_panel: PanelContainer = $VisualRoot.get_node_or_null("HeaderPanel")
@onready var header_vbox: VBoxContainer = $VisualRoot.get_node_or_null("HeaderPanel/HeaderVBox") if $VisualRoot.get_node_or_null("HeaderPanel/HeaderVBox") else $VisualRoot.get_node_or_null("HeaderVBox")
@onready var rarity_label: Label = header_vbox.get_node_or_null("RarityLabel") if header_vbox else null
@onready var title_label: Label = header_vbox.get_node_or_null("TitleLabel") if header_vbox else null
@onready var footer_panel: PanelContainer = $VisualRoot/FooterPanel
@onready var desc_label: Control = $VisualRoot/FooterPanel/VBox/DescLabel
@onready var stack_label: Label = $VisualRoot/FooterPanel/VBox/StackLabel
@onready var action_button: Button = $VisualRoot/FooterPanel/VBox/ActionButton

var _combo_badge: PanelContainer = null

## Cinta dorada "COMBO" cuando la carta completa un combo (dato "combo_hint" que pone el HUD)
func _refresh_combo_badge() -> void:
	var hint: String = card_data.get("combo_hint", "")
	if hint.is_empty() or is_face_down or is_purchased:
		if _combo_badge:
			_combo_badge.visible = false
		return
	if not _combo_badge:
		_combo_badge = PanelContainer.new()
		_combo_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_color", Color(0.16, 0.08, 0.0))
		_combo_badge.add_child(l)
		visual_root.add_child(_combo_badge)
	var w: float = card_size.x
	var sb := UIStyle.box(Color(1.0, 0.82, 0.25), Color(1.0, 0.97, 0.75), int(w * 0.05), 2)
	sb.set_content_margin_all(w * 0.015)
	_combo_badge.add_theme_stylebox_override("panel", sb)
	var label: Label = _combo_badge.get_child(0)
	label.text = tr("COMBO: %s") % tr(hint)
	label.add_theme_font_size_override("font_size", int(w * (0.068 if w < 280.0 else 0.062)))
	_combo_badge.visible = true
	_combo_badge.reset_size()
	_combo_badge.position = Vector2((w - _combo_badge.size.x) * 0.5, w * 0.205)

static var _re_stat: RegEx = null

static func _format_desc_bbcode(text: String) -> String:
	if text.begins_with("[center]"):
		return text
	if _re_stat == null:
		_re_stat = RegEx.new()
		_re_stat.compile("(?<![a-zA-Z0-9_])([+-]?\\d+(?:\\.\\d+)?(?:%|s|x)?)(?![a-zA-Z0-9_])")
	
	var result := ""
	var last_pos := 0
	for m in _re_stat.search_all(text):
		var start := m.get_start()
		var end := m.get_end()
		var matched := m.get_string()
		result += text.substr(last_pos, start - last_pos)
		
		if matched.begins_with("+"):
			result += "[b][color=#55ff77]%s[/color][/b]" % matched
		elif matched.begins_with("-"):
			result += "[b][color=#ff7777]%s[/color][/b]" % matched
		elif matched.ends_with("%") or matched.ends_with("s") or matched.ends_with("x"):
			result += "[b][color=#55ff77]%s[/color][/b]" % matched
		else:
			result += "[b][color=#ffd54f]%s[/color][/b]" % matched
		last_pos = end
		
	result += text.substr(last_pos)
	return result

var _shader_mat: ShaderMaterial = null
var _glow_mat: ShaderMaterial = null
var _soft_glow: Panel = null
var _target_tilt: Vector2 = Vector2.ZERO
var _current_tilt: Vector2 = Vector2.ZERO
var _front_texture: Texture2D = null
var _is_rare: bool = false
var _is_common: bool = false
var _is_bonus: bool = false
var _is_flipping: bool = false
var _idle_time: float = 0.0
var _idle_phase: float = 0.0

func _ready() -> void:
	_idle_phase = randf() * TAU
	mouse_filter = Control.MOUSE_FILTER_STOP
	
	if not visual_root:
		visual_root = self
		
	if card_glow:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = CARD_RAINBOW_GLOW_SHADER
		_glow_mat.set_shader_parameter("card_size", Vector2(card_size.x, card_size.y))
		_glow_mat.set_shader_parameter("corner_radius", CARD_CORNER_RADIUS)
		_glow_mat.set_shader_parameter("glow_margin", _glow_margin())
		_glow_mat.set_shader_parameter("glow_intensity", 1.15)
		_glow_mat.set_shader_parameter("is_rainbow", false)
		_glow_mat.set_shader_parameter("glow_color", Color(0.22, 0.88, 0.38, 1.0))
		card_glow.material = _glow_mat
		card_glow.visible = false
		
	_setup_glitter_particles()
	_apply_size_layout()
	
	if texture_rect:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = CARD_SHADER
		_shader_mat.set_shader_parameter("normal_map", NORMAL_MAP_MATTE)
		_shader_mat.set_shader_parameter("is_rainbow", false)
		_shader_mat.set_shader_parameter("is_back_face", false)
		_shader_mat.set_shader_parameter("foil_intensity", 0.158)
		_shader_mat.set_shader_parameter("min_ambient_gain", 0.0)
		_shader_mat.set_shader_parameter("time_speed", 0.551)
		_shader_mat.set_shader_parameter("rotation_speed", 0.566)
		_shader_mat.set_shader_parameter("tilt_offset", Vector2.ZERO)
		_shader_mat.set_shader_parameter("beam_width", 0.457)
		_shader_mat.set_shader_parameter("rainbow_scale", 0.5)
		texture_rect.material = _shader_mat
		
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	
	if action_button:
		action_button.pressed.connect(_on_action_button_pressed)
		
	if LocalizationManager:
		LocalizationManager.language_changed.connect(_on_language_changed)
		
	if GameSettings:
		GameSettings.performance_mode_changed.connect(_on_performance_mode_changed)
		
	_apply_performance_mode()
		
	if not card_data.is_empty():
		_refresh_ui()
	else:
		setup({
			"id": "valerosa",
			"name": "Valerosa",
			"desc": "+1 vida máxima (máx. 3).",
			"rarity": "Común",
			"color": Color(0.9, 0.3, 0.35),
			"current_stacks": 1,
			"max_stacks": 3
		})

## Cambia el tamaño de la carta manteniendo la proporción. Llamar antes de agregarla o en cualquier momento.
func set_card_width(width: float) -> void:
	card_size = Vector2(width, roundf(width * CARD_HEIGHT / CARD_WIDTH))
	if is_node_ready():
		_apply_size_layout()
		if not card_data.is_empty():
			_refresh_ui()

func _apply_size_layout() -> void:
	var w: float = card_size.x
	var h: float = card_size.y
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	if _glow_mat:
		_glow_mat.set_shader_parameter("card_size", Vector2(w, h))
		_glow_mat.set_shader_parameter("corner_radius", CARD_CORNER_RADIUS)
	pivot_offset = Vector2(w * 0.5, h * 0.5)
	
	if visual_root and visual_root != self:
		visual_root.custom_minimum_size = Vector2(w, h)
		visual_root.pivot_offset = Vector2(w * 0.5, h * 0.5)
		
	var margin: float = round(w * 0.045)
	var small: float = 1.18 if w < 280.0 else 1.0 # en cartas chicas el texto ocupa proporcionalmente más
	if title_label:
		title_label.add_theme_font_size_override("font_size", int(w * 0.088))
		title_label.add_theme_constant_override("outline_size", int(w * 0.03))
	if rarity_label:
		rarity_label.add_theme_font_size_override("font_size", int(w * 0.056 * small))
	if desc_label:
		desc_label.custom_minimum_size = Vector2(w - margin * 4.0, 0)
		for font_key in ["normal_font_size", "bold_font_size"]:
			desc_label.add_theme_font_size_override(font_key, int(w * 0.070 * small))
		desc_label.add_theme_constant_override("outline_size", int(w * 0.02))
	if stack_label:
		stack_label.add_theme_font_size_override("font_size", int(w * 0.055 * small))
	if mystery_label:
		mystery_label.add_theme_font_size_override("font_size", int(w * 0.30))
	if action_button:
		action_button.custom_minimum_size = Vector2(0, round(w * 0.19))
		action_button.add_theme_font_size_override("font_size", int(w * 0.115))
		action_button.add_theme_constant_override("icon_max_width", int(w * 0.13))
		action_button.add_theme_constant_override("h_separation", 8)
		action_button.add_theme_constant_override("outline_size", 6)
		action_button.add_theme_color_override("icon_normal_color", Color.WHITE)
		action_button.add_theme_color_override("icon_disabled_color", Color.WHITE)
	var header: Control = header_panel if header_panel else header_vbox
	if header:
		header.offset_left = margin
		header.offset_right = -margin
		header.offset_top = round(w * 0.025)
		header.offset_bottom = round(w * 0.18)
	if footer_panel:
		# Fondo oscuro para que la descripción se lea sobre cualquier ilustración; crece hacia arriba
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.03, 0.04, 0.08, 0.80)
		bg.set_corner_radius_all(int(w * 0.035))
		bg.set_content_margin_all(round(w * 0.028))
		footer_panel.add_theme_stylebox_override("panel", bg)
		footer_panel.offset_left = margin
		footer_panel.offset_right = -margin
		footer_panel.offset_top = -margin
		footer_panel.offset_bottom = -margin
	if card_glow:
		var gm: float = _glow_margin()
		card_glow.offset_left = -gm
		card_glow.offset_top = -gm
		card_glow.offset_right = gm
		card_glow.offset_bottom = gm

func _glow_margin() -> float:
	return round(card_size.x * 0.085)

func _on_language_changed(_new_lang: String) -> void:
	if not card_data.is_empty():
		_refresh_ui()

func _on_performance_mode_changed(_enabled: bool) -> void:
	_apply_performance_mode()
	if not card_data.is_empty():
		_refresh_ui()

func _apply_performance_mode() -> void:
	var is_perf: bool = GameSettings and GameSettings.is_performance_mode()
	if is_perf:
		if texture_rect:
			texture_rect.material = null
		if card_glow:
			card_glow.material = null
			card_glow.color = Color.TRANSPARENT # el brillo lo pone SoftGlow
	else:
		if texture_rect and _shader_mat:
			texture_rect.material = _shader_mat
		if card_glow and _glow_mat:
			card_glow.material = _glow_mat
			card_glow.color = Color.WHITE
	if _soft_glow:
		_soft_glow.visible = is_perf

func _process(delta: float) -> void:
	# Animación idle de levitación, rotación e inclinación suave
	if not _is_flipping and visual_root:
		_idle_time += delta
		var t: float = _idle_time * 1.8 + _idle_phase
		visual_root.position.y = sin(t) * 5.0
		visual_root.position.x = cos(t * 0.7) * 1.5
		visual_root.rotation = sin(t * 0.8) * 0.018
		
		# Inclinación reactiva en el shader sin rotar por completo (desactivado en modo rendimiento)
		if not (GameSettings and GameSettings.is_performance_mode()) and _shader_mat:
			_target_tilt = Vector2(sin(t * 0.9) * 0.10, cos(t * 1.1) * 0.08)
			_current_tilt = _current_tilt.lerp(_target_tilt, delta * 5.0)
			_shader_mat.set_shader_parameter("tilt_offset", _current_tilt)

func setup(data: Dictionary, shop_mode: bool = false, current_gold: int = 0) -> void:
	card_data = data
	is_shop_mode = shop_mode
	card_price = card_data.get("price", 0)
	is_purchased = card_data.get("is_purchased", false)
	can_afford = true if card_data.get("is_mystery", false) else (current_gold >= card_price)
	
	_apply_size_layout()
	
	if is_inside_tree():
		_refresh_ui()
		if is_purchased:
			set_face_down(true)
			if action_button:
				action_button.disabled = true
				action_button.visible = false
			if mystery_label:
				mystery_label.visible = false

func update_affordability(current_gold: int) -> void:
	if is_purchased:
		can_afford = false
		if action_button:
			action_button.disabled = true
			action_button.visible = false
		if mystery_label:
			mystery_label.visible = false
		return
		
	if card_data.get("is_mystery", false):
		can_afford = true
		if action_button:
			action_button.disabled = false
			action_button.modulate = Color.WHITE
		if mystery_label:
			mystery_label.visible = true
		return

	can_afford = (current_gold >= card_price)
	if action_button:
		action_button.disabled = not can_afford
		action_button.modulate = Color.WHITE
		action_button.add_theme_color_override("icon_normal_color", Color.WHITE)
		action_button.add_theme_color_override("icon_disabled_color", Color.WHITE)
		action_button.add_theme_color_override("icon_hover_color", Color.WHITE)
		if can_afford:
			action_button.add_theme_color_override("font_color", Color(1.0, 0.95, 0.4, 1.0))
		else:
			action_button.add_theme_color_override("font_disabled_color", Color(1.0, 0.42, 0.42, 1.0))

func set_face_down(face_down: bool) -> void:
	is_face_down = face_down
	var show_content = not is_face_down
	if is_node_ready():
		_refresh_combo_badge()
	if header_panel:
		header_panel.visible = show_content
	elif header_vbox:
		header_vbox.visible = show_content
	if footer_panel:
		footer_panel.visible = show_content
	if is_face_down:
		if texture_rect:
			texture_rect.texture = BACK_CARD_TEXTURE
		if _shader_mat:
			_shader_mat.set_shader_parameter("is_back_face", true)
			_shader_mat.set_shader_parameter("is_rainbow", false)
		if card_glow:
			card_glow.visible = false
		if _glitter_particles:
			_glitter_particles.visible = false
			_glitter_particles.emitting = false
	else:
		if texture_rect:
			texture_rect.texture = BACK_CARD_TEXTURE if card_data.get("is_mystery", false) else _front_texture
		if _shader_mat:
			_shader_mat.set_shader_parameter("is_back_face", false)
			_shader_mat.set_shader_parameter("is_rainbow", _is_rare)
		if card_glow:
			var show_glow = (_is_rare or _is_common) and not is_purchased and not card_data.get("is_mystery", false)
			card_glow.visible = show_glow
			if show_glow:
				_apply_glow_parameters()
		if _glitter_particles:
			var show_glitter = not is_purchased and not card_data.get("is_mystery", false)
			_glitter_particles.visible = show_glitter
			_glitter_particles.emitting = show_glitter
			if show_glitter:
				_apply_glitter_parameters()

func reveal_flip(delay: float = 0.0, on_done: Callable = Callable()) -> void:
	if not is_face_down or not visual_root or is_purchased:
		if on_done.is_valid():
			on_done.call()
		return
		
	_is_flipping = true
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if delay > 0.0:
		tw.tween_interval(delay)
		
	tw.tween_property(visual_root, "scale:x", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		set_face_down(false)
		if SoundManager:
			SoundManager.play_card()
	)
	tw.tween_property(visual_root, "scale:x", 1.0, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_is_flipping = false
		if on_done.is_valid():
			on_done.call()
	)

func flip_to_back(on_done: Callable = Callable()) -> void:
	if not visual_root:
		if on_done.is_valid():
			on_done.call()
		return
		
	is_purchased = true
	card_data["is_purchased"] = true
	if card_glow:
		card_glow.visible = false
	if _glitter_particles:
		_glitter_particles.visible = false
		_glitter_particles.emitting = false
	if mystery_label:
		mystery_label.visible = false
	_is_flipping = true
	if action_button:
		action_button.disabled = true
		action_button.visible = false
		action_button.icon = null
		
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(visual_root, "scale:x", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		set_face_down(true)
		if SoundManager:
			SoundManager.play_card()
	)
	tw.tween_property(visual_root, "scale:x", 1.0, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_is_flipping = false
		if on_done.is_valid():
			on_done.call()
	)

func _refresh_ui() -> void:
	if card_data.is_empty():
		return
	_refresh_combo_badge()
		
	# 1. Textura de la carta
	var tex: Texture2D = null
	if card_data.has("texture") and card_data["texture"] is Texture2D:
		tex = card_data["texture"]
	elif card_data.has("texture_path") and ResourceLoader.exists(card_data["texture_path"]):
		tex = load(card_data["texture_path"])
	else:
		tex = _load_texture_by_id(card_data.get("id", ""))
		
	_front_texture = tex
	
	# 2. Encabezado (Rareza y Nombre)
	var card_id = card_data.get("id", "")
	var orig_rarity = card_data.get("rarity", "Común")
	var rarity_text = LocalizationManager.get_card_rarity(orig_rarity).to_upper() if LocalizationManager else orig_rarity.to_upper()
	var card_color = card_data.get("color", Color(1.0, 1.0, 1.0))
	var upper_r = orig_rarity.to_upper()
	_is_rare = (upper_r == "RARA" or rarity_text == "RARE")
	_is_bonus = (upper_r in ["BONO", "BONUS"] or rarity_text in ["BONO", "BONUS"])
	_is_common = not _is_rare and not _is_bonus
	
	if _shader_mat and not (GameSettings and GameSettings.is_performance_mode()):
		_shader_mat.set_shader_parameter("normal_map", NORMAL_MAP_RARE if _is_rare else NORMAL_MAP_MATTE)
		_shader_mat.set_shader_parameter("is_rainbow", _is_rare)
		_shader_mat.set_shader_parameter("is_back_face", is_face_down)
		
	var is_mystery = card_data.get("is_mystery", false)
	if mystery_label:
		mystery_label.visible = is_mystery and not is_purchased

	if is_mystery:
		if card_glow:
			card_glow.visible = false
		if _glitter_particles:
			_glitter_particles.visible = false
			_glitter_particles.emitting = false
		if texture_rect:
			texture_rect.texture = BACK_CARD_TEXTURE
		if _shader_mat:
			_shader_mat.set_shader_parameter("is_back_face", true)
		if is_purchased:
			if header_panel:
				header_panel.visible = false
			elif header_vbox:
				header_vbox.visible = false
			if footer_panel:
				footer_panel.visible = false
			if action_button:
				action_button.visible = false
			return
		if header_panel:
			header_panel.visible = true
		elif header_vbox:
			header_vbox.visible = true
		if footer_panel:
			footer_panel.visible = true
		if rarity_label:
			rarity_label.text = "✦ " + tr("ANUNCIO") + " ✦"
			rarity_label.modulate = Color(1.0, 0.85, 0.2)
		if title_label:
			title_label.text = tr("Carta Gratis")
			title_label.modulate = Color(1.0, 0.95, 0.5)
		if desc_label:
			var msg = tr("+1 carta al azar.")
			if desc_label is RichTextLabel:
				desc_label.text = "[center]" + msg + "[/center]"
			else:
				desc_label.text = msg
		if stack_label:
			stack_label.text = tr("Misteriosa")
		if action_button:
			action_button.visible = true
			action_button.icon = null
			action_button.text = tr("📺 Gratis")
			action_button.disabled = is_purchased
			action_button.modulate = Color.WHITE
		return

	if is_face_down:
		if texture_rect:
			texture_rect.texture = BACK_CARD_TEXTURE
		if header_panel:
			header_panel.visible = false
		elif header_vbox:
			header_vbox.visible = false
		if footer_panel:
			footer_panel.visible = false
	else:
		if texture_rect and _front_texture:
			texture_rect.texture = _front_texture
		if header_panel:
			header_panel.visible = true
		elif header_vbox:
			header_vbox.visible = true
		if footer_panel:
			footer_panel.visible = true
			
	if card_glow:
		var show_glow = (_is_rare or _is_common) and not is_face_down and not is_purchased and not is_mystery
		card_glow.visible = show_glow
		if show_glow:
			_apply_glow_parameters()
			
	if _glitter_particles:
		var show_glitter = not is_face_down and not is_purchased and not is_mystery
		_glitter_particles.visible = show_glitter
		_glitter_particles.emitting = show_glitter
		if show_glitter:
			_apply_glitter_parameters()
			
	if rarity_label:
		rarity_label.text = "✦ %s ✦" % rarity_text
		rarity_label.modulate = card_color
		
	if title_label:
		var display_name = LocalizationManager.get_card_name(card_id, card_data.get("name", "")) if LocalizationManager else card_data.get("name", "")
		title_label.text = display_name.to_upper()
		title_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
		
	# 3. Pie de carta (Descripción y Acumulaciones)
	if desc_label:
		var lvl: int = card_data.get("current_level", 0)
		var display_desc = LocalizationManager.get_card_desc(card_id, card_data.get("desc", ""), lvl) if LocalizationManager else card_data.get("desc", "")
		var formatted = _format_desc_bbcode(display_desc)
		if desc_label is RichTextLabel:
			desc_label.text = "[center]" + formatted + "[/center]"
		else:
			desc_label.text = display_desc
		
	if stack_label:
		var cur_stacks = card_data.get("current_stacks", 0)
		var max_stacks = card_data.get("max_stacks", -1)
		var is_bono = card_data.get("rarity", "") == "Bono" or card_id.begins_with("bono_")
		if max_stacks > 0:
			stack_label.text = tr("Acumulación: %d / %d") % [cur_stacks, max_stacks]
		elif max_stacks == -1 and not is_bono:
			stack_label.text = tr("Acumulaciones: %d") % cur_stacks
		else:
			stack_label.text = tr("Efecto Inmediato")
			
	# 4. Botón de Acción según Modo
	if action_button:
		if is_shop_mode and not is_purchased:
			action_button.visible = true
			action_button.icon = ICON_COIN
			action_button.expand_icon = true
			action_button.text = "%d" % card_price
			action_button.disabled = not can_afford
			action_button.modulate = Color.WHITE
			action_button.add_theme_color_override("icon_normal_color", Color.WHITE)
			action_button.add_theme_color_override("icon_disabled_color", Color.WHITE)
			action_button.add_theme_color_override("icon_hover_color", Color.WHITE)
			if can_afford:
				action_button.add_theme_color_override("font_color", Color(1.0, 0.95, 0.4, 1.0))
			else:
				action_button.add_theme_color_override("font_disabled_color", Color(1.0, 0.42, 0.42, 1.0))
		else:
			action_button.icon = null
			action_button.visible = false

func _apply_glow_parameters() -> void:
	if GameSettings and GameSettings.is_performance_mode():
		_apply_soft_glow()
		return
	if not _glow_mat:
		return
	var w: float = card_size.x
	var h: float = card_size.y
	_glow_mat.set_shader_parameter("card_size", Vector2(w, h))
	_glow_mat.set_shader_parameter("corner_radius", CARD_CORNER_RADIUS)
	_glow_mat.set_shader_parameter("glow_margin", _glow_margin())
	
	if _is_rare:
		# Glow arcoíris para cartas raras con intensidad reducida y suave
		_glow_mat.set_shader_parameter("is_rainbow", true)
		_glow_mat.set_shader_parameter("glow_color", Color(1.0, 1.0, 1.0, 1.0))
		_glow_mat.set_shader_parameter("glow_intensity", 1.15)
		_glow_mat.set_shader_parameter("glow_falloff", 1.85)
		_glow_mat.set_shader_parameter("pulse_speed", 2.8)
		_glow_mat.set_shader_parameter("pulse_amount", 0.16)
		_glow_mat.set_shader_parameter("rainbow_speed", 1.2)
	elif _is_common:
		# Glow verde esmeralda vibrante para cartas comunes
		_glow_mat.set_shader_parameter("is_rainbow", false)
		_glow_mat.set_shader_parameter("glow_color", Color(0.22, 0.88, 0.38, 1.0))
		_glow_mat.set_shader_parameter("glow_intensity", 0.95)
		_glow_mat.set_shader_parameter("glow_falloff", 1.85)
		_glow_mat.set_shader_parameter("pulse_speed", 2.2)
		_glow_mat.set_shader_parameter("pulse_amount", 0.12)

## Brillo del modo rendimiento: la sombra de un StyleBoxFlat alrededor de la carta, sin shader
func _apply_soft_glow() -> void:
	if not card_glow:
		return
	if not _soft_glow:
		_soft_glow = Panel.new()
		_soft_glow.name = "SoftGlow"
		_soft_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_glow.add_child(_soft_glow)
		_soft_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gm: float = _glow_margin()
	_soft_glow.offset_left = gm + 3.0
	_soft_glow.offset_top = gm + 3.0
	_soft_glow.offset_right = -gm - 3.0
	_soft_glow.offset_bottom = -gm - 3.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color.TRANSPARENT
	box.set_corner_radius_all(int(CARD_CORNER_RADIUS))
	box.shadow_size = int(gm + 6.0)
	box.shadow_color = Color(0.80, 0.42, 1.0, 0.75) if _is_rare else Color(0.22, 0.92, 0.42, 0.6)
	_soft_glow.add_theme_stylebox_override("panel", box)
	_soft_glow.visible = true

func _setup_glitter_particles() -> void:
	if _glitter_particles and is_instance_valid(_glitter_particles):
		return
	_glitter_particles = CPUParticles2D.new()
	_glitter_particles.name = "GlitterParticles"
	_glitter_particles.texture = GLITTER_PARTICLE_TEX
	_glitter_particles.amount = 7
	_glitter_particles.lifetime = 1.35
	_glitter_particles.preprocess = 0.0
	_glitter_particles.local_coords = true
	_glitter_particles.speed_scale = 1.0
	_glitter_particles.explosiveness = 0.0
	_glitter_particles.randomness = 0.6
	
	_glitter_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_glitter_particles.direction = Vector2(0, -1)
	_glitter_particles.spread = 180.0
	_glitter_particles.gravity = Vector2(0, -8.0)
	_glitter_particles.initial_velocity_min = 4.0
	_glitter_particles.initial_velocity_max = 12.0
	_glitter_particles.angular_velocity_min = -60.0
	_glitter_particles.angular_velocity_max = 60.0
	
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.2))
	scale_curve.add_point(Vector2(0.35, 1.0))
	scale_curve.add_point(Vector2(0.70, 0.65))
	scale_curve.add_point(Vector2(1.0, 0.0))
	_glitter_particles.scale_amount_curve = scale_curve
	
	_glitter_particles.scale_amount_min = 0.08
	_glitter_particles.scale_amount_max = 0.15
	
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.25, Color(1, 1, 1, 0.95))
	grad.add_point(0.75, Color(1, 1, 1, 0.85))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	_glitter_particles.color_ramp = grad
	
	_glitter_particles.z_index = 2
	_glitter_particles.z_as_relative = true
	_glitter_particles.visible = false
	if visual_root:
		visual_root.add_child(_glitter_particles)
	else:
		add_child(_glitter_particles)

func _apply_glitter_parameters() -> void:
	if not _glitter_particles:
		return
	var w: float = card_size.x
	var h: float = card_size.y
	_glitter_particles.position = Vector2(w * 0.5, h * 0.5)
	_glitter_particles.emission_rect_extents = Vector2(w * 0.40, h * 0.42)
	_glitter_particles.scale_amount_min = w * 0.00042
	_glitter_particles.scale_amount_max = w * 0.00080
	
	if _is_rare:
		# Colores aleatorios espectrales para cartas raras
		var init_ramp := Gradient.new()
		init_ramp.set_color(0, Color(1.0, 0.35, 0.85, 1.0))     # Magenta
		init_ramp.add_point(0.22, Color(1.0, 0.85, 0.20, 1.0)) # Oro
		init_ramp.add_point(0.48, Color(0.25, 0.95, 0.95, 1.0)) # Cyan
		init_ramp.add_point(0.74, Color(0.70, 0.45, 1.0, 1.0)) # Violeta
		init_ramp.set_color(init_ramp.get_point_count() - 1, Color(0.35, 1.0, 0.55, 1.0)) # Lima
		_glitter_particles.color_initial_ramp = init_ramp
		_glitter_particles.color = Color.WHITE
		_glitter_particles.amount = 9
	elif _is_common:
		# Colores verde claro para cartas comunes
		_glitter_particles.color_initial_ramp = null
		_glitter_particles.color = Color(0.45, 1.0, 0.60, 0.95)
		_glitter_particles.amount = 6
	elif _is_bonus:
		# Colores grises para cartas bono
		_glitter_particles.color_initial_ramp = null
		_glitter_particles.color = Color(0.78, 0.82, 0.88, 0.95)
		_glitter_particles.amount = 5
	else:
		_glitter_particles.color_initial_ramp = null
		_glitter_particles.color = Color(1.0, 0.9, 0.7, 0.95)
		_glitter_particles.amount = 6
	if GameSettings and GameSettings.is_performance_mode():
		_glitter_particles.amount = maxi(3, _glitter_particles.amount / 2)

func _load_texture_by_id(id: String) -> Texture2D:
	var path_map = {
		"valerosa": "res://sprites/ui/cards/valerosacarta.png",
		"codiciosa": "res://sprites/ui/cards/codiciosacarta.png",
		"vampiresa": "res://sprites/ui/cards/vampiresacarta.png",
		"precisa": "res://sprites/ui/cards/freneticacarta.png",
		"furiosa": "res://sprites/ui/cards/dañinacarta.png",
		"perforadora": "res://sprites/ui/cards/perforadoracarta.png",
		"rebote": "res://sprites/ui/cards/rebotecarta.png",
		"ligera": "res://sprites/ui/cards/rapidacarta.png",
		"entropica": "res://sprites/ui/cards/entropicacarta.png",
		"suertuda": "res://sprites/ui/cards/suertudacarta.png",
		"caotica": "res://sprites/ui/cards/caoticacarta.png",
		"sabia": "res://sprites/ui/cards/sabiacarta.png",
		"impoluta": "res://sprites/ui/cards/explosivacarta.png",
		"asustadiza": "res://sprites/ui/cards/etereacarta.png",
		"radioactiva": "res://sprites/ui/cards/radioactivacarta.png",
		"defensiva": "res://sprites/ui/cards/defensivacarta.png",
		"magnetica": "res://sprites/ui/cards/magneticacarta.png",
		"bono_oro": "res://sprites/ui/cards/bono orocarta.png",
		"bono_curacion": "res://sprites/ui/cards/bono curacioncarta.png",
		"bono_rerun": "res://sprites/ui/cards/reruncarta.png",
		"bono_escudo": "res://sprites/ui/cards/bono escudocarta.png"
	}
	if path_map.has(id) and ResourceLoader.exists(path_map[id]):
		return load(path_map[id])
	return null

## Al pasar el cursor la carta se acerca un poco y queda por encima de las demás.
func _set_hover(on: bool) -> void:
	if not is_inside_tree() or not visual_root or visual_root == self:
		return
	if on and (is_purchased or is_face_down):
		return
	z_index = 5 if on else 0
	UIMotion._prepare(visual_root)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(visual_root, "offset_transform_scale", Vector2.ONE * (1.07 if on else 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_action_button_pressed()

func _on_action_button_pressed() -> void:
	if is_purchased or is_face_down or _is_flipping:
		return
		
	var id = card_data.get("id", "")
	if id.is_empty():
		return
		
	if is_shop_mode:
		if can_afford:
			card_buy_requested.emit(id, card_price)
	else:
		card_selected.emit(id)
