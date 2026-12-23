extends Area2D
class_name PokerTable

signal poker_triggered(table: PokerTable)

@onready var label: Label = $Label
@onready var icon_label: Label = $IconLabel
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var is_active: bool = true
var _base_icon_y: float = -45.0
var _retrigger_cooldown: float = 0.5
var _spawn_overlapping: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if icon_label:
		_base_icon_y = icon_label.position.y
	_update_visuals()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_visuals())

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_spawn_overlapping = false

func _update_visuals() -> void:
	if label:
		label.text = tr("Poker Arcano")

func _process(delta: float) -> void:
	if _retrigger_cooldown > 0.0:
		_retrigger_cooldown -= delta
	if icon_label and is_active:
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		icon_label.position.y = _base_icon_y + sin(t * 3.0) * 5.0
		icon_label.rotation = deg_to_rad(sin(t * 2.2) * 6.0)
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if not is_active:
		return
	if body is Player:
		if body.has_method("can_interact") and not body.can_interact():
			_spawn_overlapping = true
			return
		if _spawn_overlapping:
			return
		if _retrigger_cooldown <= 0.0:
			_retrigger_cooldown = 1.0
			if "gold" in body and body.gold < 10:
				_show_insufficient_gold_notice(body.gold)
				return
			poker_triggered.emit(self)

func _show_insufficient_gold_notice(current_gold: int) -> void:
	if SoundManager:
		SoundManager.play_click()
	var label_notice := Label.new()
	label_notice.text = tr("Oro insuficiente (Tienes %d / Mínimo 10)") % current_gold
	label_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_notice.add_theme_font_size_override("font_size", 16)
	label_notice.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35, 1.0))
	label_notice.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.18, 1.0))
	label_notice.add_theme_constant_override("outline_size", 6)
	label_notice.global_position = global_position + Vector2(-120, -75)
	label_notice.custom_minimum_size = Vector2(240, 30)
	label_notice.z_index = 50
	
	var parent_node = get_parent()
	if not parent_node:
		parent_node = self
	parent_node.add_child(label_notice)
	
	var tw := label_notice.create_tween()
	tw.parallel().tween_property(label_notice, "position:y", label_notice.position.y - 28.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label_notice, "scale", Vector2(1.15, 1.15), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label_notice, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.6)
	tw.parallel().tween_property(label_notice, "modulate:a", 0.0, 0.35)
	tw.tween_callback(label_notice.queue_free)

func disappear() -> void:
	if not is_active:
		return
	is_active = false
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	
	if SoundManager:
		SoundManager.play_card()
		
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.finished.connect(func():
		queue_free()
	)

func _draw() -> void:
	if not is_active:
		return
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	var pulse: float = (sin(t * 3.5) + 1.0) * 0.5
	
	# 1. Aura circular mística de juego arcano
	draw_circle(Vector2(0, 10), 40.0 + pulse * 6.0, Color(0.65, 0.25, 0.95, 0.12 + pulse * 0.08))
	draw_arc(Vector2(0, 10), 40.0 + pulse * 6.0, 0, TAU, 28, Color(0.85, 0.45, 1.0, 0.35 + pulse * 0.25), 2.0)
	
	# 2. Base de pedestal de madera noble / mármol oscuro
	draw_rect(Rect2(-38, 12, 76, 24), Color(0.12, 0.09, 0.18, 0.95), true)
	draw_rect(Rect2(-38, 12, 76, 24), Color(0.75, 0.55, 0.22, 0.9), false, 2.0)
	
	# 3. Tablero superior de terciopelo esmeralda/morado de mesa de cartas
	draw_rect(Rect2(-44, 4, 88, 12), Color(0.20, 0.12, 0.32, 1.0), true)
	draw_rect(Rect2(-44, 4, 88, 12), Color(1.0, 0.85, 0.35, 1.0), false, 2.0)
