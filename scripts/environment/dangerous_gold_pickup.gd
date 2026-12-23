extends Area2D
class_name DangerousGoldPickup

signal pact_toggled(is_active: bool)
signal dangerous_gold_collected(uses_count: int)

@export var float_speed: float = 3.2
@export var float_amplitude: float = 5.0

var is_pact_active: bool = false

@onready var label: Label = $Label
@onready var base_sprite: Sprite2D = $BaseSprite if has_node("BaseSprite") else null
@onready var icon_sprite: Sprite2D = $IconSprite if has_node("IconSprite") else null
@onready var coin_sprite: Sprite2D = icon_sprite # Alias para compatibilidad hacia atrás

var _base_icon_y: float = -56.0
var _base_scale: Vector2 = Vector2(0.75, 0.75)
var _cooldown_timer: float = 0.5
var _spawn_overlapping: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if icon_sprite:
		_base_icon_y = icon_sprite.position.y
		_base_scale = icon_sprite.scale
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_spawn_overlapping = false

func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta
	PedestalMotion.animate(self, base_sprite, icon_sprite, _base_icon_y, float_speed, float_amplitude, delta)

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		if _cooldown_timer <= 0.0:
			_cooldown_timer = 0.8
			_toggle_pact(body as Player)

func _toggle_pact(player: Player) -> void:
	is_pact_active = not is_pact_active
	player.set_pact_active(is_pact_active)
	_play_toggle_feedback()
	_update_visuals()
	pact_toggled.emit(is_pact_active)
	dangerous_gold_collected.emit(1 if is_pact_active else 0)

func set_pact_active(active: bool) -> void:
	is_pact_active = active
	_update_visuals()

func set_uses(uses: int) -> void:
	set_pact_active(uses > 0)

func _play_toggle_feedback() -> void:
	if icon_sprite:
		set_meta("icon_busy", true) # este rebote manda sobre el movimiento por cercanía
		icon_sprite.scale = _base_scale * 1.45
		var tw := create_tween()
		tw.tween_property(icon_sprite, "scale", _base_scale, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(remove_meta.bind("icon_busy"))
		
	if SoundManager:
		if is_pact_active:
			SoundManager.play_hit()
		else:
			SoundManager.play_click()

	var parent_node: Node = get_parent()
	if not parent_node:
		parent_node = self
		
	var is_en: bool = (LocalizationManager and (LocalizationManager.is_english() if LocalizationManager.has_method("is_english") else LocalizationManager.current_language == "en"))
	var popup_text: String = ("Pact Active! (1 HP)" if is_en else "¡Pacto Activado! (1 HP)") if is_pact_active else ("Pact Deactivated" if is_en else "Pacto Desactivado")
	var text_color: Color = Color(1.0, 0.35, 0.35, 1.0) if is_pact_active else Color(0.4, 0.9, 1.0, 1.0)
	
	var text_container := Node2D.new()
	text_container.z_index = 65
	text_container.z_as_relative = false
	text_container.global_position = global_position + Vector2(0.0, -52.0)
	parent_node.add_child(text_container)
	
	var lbl := Label.new()
	lbl.text = popup_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(260.0, 40.0)
	lbl.size = Vector2(260.0, 40.0)
	lbl.position = Vector2(-130.0, -20.0)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.05, 1.0))
	lbl.add_theme_constant_override("outline_size", 5)
	text_container.add_child(lbl)
	
	text_container.scale = Vector2(0.5, 0.5)
	var tw_txt := text_container.create_tween()
	tw_txt.parallel().tween_property(text_container, "scale", Vector2(1.2, 1.2), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_txt.parallel().tween_property(text_container, "position:y", text_container.position.y - 15.0, 0.18)
	tw_txt.chain().tween_property(text_container, "scale", Vector2.ONE, 0.10)
	tw_txt.chain().tween_interval(0.55)
	tw_txt.chain().tween_property(text_container, "modulate:a", 0.0, 0.25)
	tw_txt.parallel().tween_property(text_container, "position:y", text_container.position.y - 25.0, 0.25)
	tw_txt.chain().tween_callback(text_container.queue_free)

func _update_visuals() -> void:
	if label:
		if is_pact_active:
			label.text = tr("Pacto (Activo)")
			label.modulate = Color(1.0, 0.35, 0.35, 1.0)
		else:
			label.text = tr("Pacto de Oro")
			label.modulate = Color(1.0, 0.85, 0.35, 1.0)
			
	if icon_sprite:
		if is_pact_active:
			icon_sprite.modulate = Color(1.3, 0.45, 0.45, 1.0)
		else:
			icon_sprite.modulate = Color.WHITE
		
