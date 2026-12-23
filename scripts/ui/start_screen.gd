extends CanvasLayer
class_name StartScreen

signal start_requested

@onready var touch_catcher: Control = $TouchCatcher
@onready var logo_container: Control = $TouchCatcher/LogoContainer
@onready var prompt_container: Control = $TouchCatcher/PromptContainer
@onready var prompt_label: Label = $TouchCatcher/PromptContainer/PromptLabel

var _float_time: float = 0.0
var _base_logo_pos_y: float = 10.0
var _is_dismissing: bool = false
var _input_cooldown: float = 0.25

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	if logo_container:
		_base_logo_pos_y = logo_container.offset_top
		
	if prompt_container:
		prompt_container.pivot_offset = prompt_container.size * 0.5
		
	_update_prompt_text()
	
	if LocalizationManager and LocalizationManager.has_signal("language_changed"):
		LocalizationManager.language_changed.connect(_on_language_changed)
		
	if touch_catcher:
		touch_catcher.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(touch_catcher, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if _input_cooldown > 0.0:
		_input_cooldown -= delta
		
	if _is_dismissing:
		return
		
	_float_time += delta
	
	# 1. Animación suave de flotación vertical armónica para el logo
	if logo_container:
		var bob_y: float = sin(_float_time * 2.2) * 5.0
		logo_container.position.y = _base_logo_pos_y + bob_y
		
	# 2. Pulsación suave de respiración del texto de prompt
	if prompt_container:
		var pulse: float = 0.5 + 0.5 * sin(_float_time * 3.4)
		prompt_container.modulate.a = lerpf(0.40, 1.0, pulse)
		var s: float = lerpf(0.97, 1.03, pulse)
		prompt_container.scale = Vector2(s, s)

func _unhandled_input(event: InputEvent) -> void:
	if _is_dismissing or not visible or _input_cooldown > 0.0:
		return
	if event.is_action_pressed("ui_accept"):
		dismiss()
	elif event is InputEventKey and event.pressed and not event.echo:
		dismiss()

func _on_touch_catcher_gui_input(event: InputEvent) -> void:
	if _is_dismissing or not visible or _input_cooldown > 0.0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		dismiss()
	elif event is InputEventScreenTouch and event.pressed:
		dismiss()

func dismiss() -> void:
	if _is_dismissing:
		return
	_is_dismissing = true
	start_requested.emit()
	
	if SoundManager:
		SoundManager.play_click()
		
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	
	# El logo se oculta elevándose hacia arriba y desvaneciéndose fuera de pantalla
	if logo_container:
		tw.tween_property(logo_container, "position:y", -450.0, 0.7)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(logo_container, "modulate:a", 0.0, 0.5)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			
	# El texto de prompt se desvanece suavemente
	if prompt_container:
		tw.tween_property(prompt_container, "modulate:a", 0.0, 0.22)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			
	tw.chain().tween_callback(queue_free)

func _update_prompt_text() -> void:
	if prompt_label:
		prompt_label.text = tr("Pulsa para empezar")

func _on_language_changed(_new_lang: String) -> void:
	_update_prompt_text()
