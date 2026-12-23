extends Control
class_name BazaarCasilla

signal revealed(item_data: Dictionary)

@onready var back_panel: Panel = $BackPanel
@onready var front_panel: Panel = $FrontPanel
@onready var icon_rect: TextureRect = $FrontPanel/Margin/VBox/IconCenter/IconRect
@onready var reward_label: Label = $FrontPanel/Margin/VBox/RewardLabel

const ICON_COIN: Texture2D = preload("res://sprites/ui/Coin.png")
const ICON_FICHA: Texture2D = preload("res://sprites/ui/ficha.png")
const ICON_FICHA_NEGRA: Texture2D = preload("res://sprites/ui/ficha_negra.png")
const ICON_TICKET: Texture2D = preload("res://sprites/ui/ticket.png")
const GODOT_ICON: Texture2D = preload("res://icon.svg")
const BACK_CARD_TEXTURE: Texture2D = preload("res://sprites/ui/cards/backcardcarta.png")
const BAZAAR_ORB_TEXTURE: Texture2D = preload("res://sprites/environment/pedestal_icon_bazar.png")

var item_data: Dictionary = {}
var is_revealed: bool = false
var _flip_tween: Tween = null
var _glow_pulse_time: float = 0.0

var border_color: Color:
	get:
		return item_data.get("border_color", Color("ffd43b"))

var item_icon: TextureRect:
	get:
		if not icon_rect:
			icon_rect = get_node_or_null("FrontPanel/Margin/VBox/IconCenter/IconRect")
		return icon_rect

func get_icon_texture() -> Texture2D:
	if not icon_rect:
		icon_rect = get_node_or_null("FrontPanel/Margin/VBox/IconCenter/IconRect")
	if icon_rect and icon_rect.texture:
		return icon_rect.texture
	return null

func _ready() -> void:
	custom_minimum_size = Vector2(206, 244)
	pivot_offset = Vector2(103, 122)
	if not item_data.is_empty():
		_apply_item_visuals()
	reset_card()

func _process(delta: float) -> void:
	# Pulso suave en cartas de alta rareza una vez reveladas
	if is_revealed and is_high_tier():
		_glow_pulse_time += delta * 3.5
		var pulse: float = (sin(_glow_pulse_time) + 1.0) * 0.5
		if front_panel:
			var sbox: StyleBoxFlat = front_panel.get_theme_stylebox("panel") as StyleBoxFlat
			if sbox:
				sbox.shadow_size = int(lerpf(8.0, 16.0, pulse))

func is_high_tier() -> bool:
	var r = item_data.get("rarity", "").to_lower()
	var t = item_data.get("type", "")
	return r in ["legendario", "ext. raro", "muy raro"] or t in ["skin", "black_chip", "card"]

func setup_item(data: Dictionary) -> void:
	item_data = data
	is_revealed = false
	if is_inside_tree() and front_panel:
		_apply_item_visuals()
	reset_card()

func _apply_item_visuals() -> void:
	if not front_panel:
		front_panel = get_node_or_null("FrontPanel")
	if not icon_rect:
		icon_rect = get_node_or_null("FrontPanel/Margin/VBox/IconCenter/IconRect")
	if not reward_label:
		reward_label = get_node_or_null("FrontPanel/Margin/VBox/RewardLabel")
	if not back_panel:
		back_panel = get_node_or_null("BackPanel")

	if not front_panel:
		return
		
	var item_type: String = item_data.get("type", "gold")
	var item_name: String = item_data.get("name", "+5 Oro")
	var border_col: Color = item_data.get("border_color", Color("ffd43b"))
	var bg_col: Color = item_data.get("bg_color", Color(0.18, 0.14, 0.08, 0.96))
	var high_tier: bool = is_high_tier()
	
	# Estilo del frente con halo y sombra según rareza
	var front_style := StyleBoxFlat.new()
	front_style.bg_color = bg_col
	front_style.border_color = border_col
	front_style.set_border_width_all(4 if high_tier else 3)
	front_style.set_corner_radius_all(12)
	front_style.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.55 if high_tier else 0.35)
	front_style.shadow_size = 12 if high_tier else 6
	front_panel.add_theme_stylebox_override("panel", front_style)
	
	if reward_label:
		reward_label.text = tr(item_name)
		reward_label.add_theme_color_override("font_color", border_col)

	if icon_rect:
		icon_rect.modulate = Color.WHITE
		if item_data.has("custom_texture") and item_data["custom_texture"] != null:
			icon_rect.texture = item_data["custom_texture"]
		elif item_type == "gold":
			icon_rect.texture = ICON_COIN
		elif item_type == "chip":
			icon_rect.texture = ICON_FICHA
		elif item_type == "black_chip":
			icon_rect.texture = ICON_FICHA_NEGRA
		elif item_type == "ticket":
			icon_rect.texture = ICON_TICKET
		elif item_type == "card":
			var card_id: String = item_data.get("card_id", "")
			if card_id != "" and CardManager.CARD_TEXTURES.has(card_id):
				var tex_path: String = CardManager.CARD_TEXTURES[card_id]
				if ResourceLoader.exists(tex_path):
					icon_rect.texture = load(tex_path)
				else:
					icon_rect.texture = BACK_CARD_TEXTURE
			else:
				icon_rect.texture = BACK_CARD_TEXTURE
		elif item_type == "skin" and item_data.has("skin_id"):
			icon_rect.texture = SkinManager.get_skin_texture(item_data["skin_id"])
		elif item_type == "stela" and item_data.has("stela_id"):
			icon_rect.texture = StelaManager.get_stela_texture(item_data["stela_id"])
			var s_def: Dictionary = StelaManager.get_stela_def(item_data["stela_id"])
			if s_def.has("color_particle") and s_def["color_particle"].a > 0.1:
				icon_rect.modulate = s_def["color_particle"]
		else:
			icon_rect.texture = GODOT_ICON

func reset_card() -> void:
	is_revealed = false
	scale = Vector2.ONE
	rotation = 0.0
	if not back_panel:
		back_panel = get_node_or_null("BackPanel")
	if not front_panel:
		front_panel = get_node_or_null("FrontPanel")
	if back_panel:
		back_panel.visible = true
	if front_panel:
		front_panel.visible = false

func play_suspense_shake(duration: float = 0.40) -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var steps: int = int(duration / 0.04)
	for s in range(steps):
		var rot_w := deg_to_rad(randf_range(-6.0, 6.0))
		tw.tween_property(self, "rotation", rot_w, 0.04)
	tw.tween_property(self, "rotation", 0.0, 0.05)
	return tw

func _play_shimmer() -> void:
	if not front_panel:
		return
	var shimmer := ColorRect.new()
	shimmer.color = Color(1.0, 1.0, 1.0, 0.45)
	shimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shimmer.size = Vector2(40, 262)
	shimmer.position = Vector2(-40, -5)
	shimmer.rotation = deg_to_rad(18.0)
	front_panel.add_child(shimmer)
	
	var tw := shimmer.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(shimmer, "position:x", 240.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(shimmer, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(shimmer.queue_free)

func reveal(delay: float = 0.0) -> void:
	if is_revealed:
		return
	is_revealed = true
	
	_apply_item_visuals()
	
	if _flip_tween and _flip_tween.is_valid():
		_flip_tween.kill()
		
	_flip_tween = create_tween()
	_flip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	
	if delay > 0.0:
		_flip_tween.tween_interval(delay)
		
	# Giro horizontal simulando volteo de carta
	_flip_tween.tween_property(self, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func():
		if back_panel:
			back_panel.visible = false
		if front_panel:
			front_panel.visible = true
			_play_shimmer()
	)
	var end_scale: float = 1.22 if is_high_tier() else 1.15
	_flip_tween.tween_property(self, "scale:x", end_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.parallel().tween_property(self, "scale:y", end_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_property(self, "scale", Vector2.ONE, 0.10)
	_flip_tween.tween_callback(func():
		revealed.emit(item_data)
	)
