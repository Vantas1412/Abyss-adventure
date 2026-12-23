extends Control
class_name StreakDisplay

## Racha de bajas en pantalla: contador en llamas a la derecha, y en cada nivel nuevo un anuncio
## junto a él con rayos, chispas y el oro ganado. Todo queda en ese costado: el centro de la
## pantalla se deja libre para poder pelear. Al recibir daño la racha se rompe.

const FLAME: Texture2D = preload("res://sprites/particles/llama.png")
const STAR: Texture2D = preload("res://sprites/particles/star.png")
const COIN: Texture2D = preload("res://sprites/ui/Coin.png")
const MIN_SHOWN: int = 2

var _kills: int = 0
var _tier: int = 0
var _color: Color = Color.WHITE
var _progress: float = 0.0
var _time: float = 0.0
var _announce: float = 0.0 # 1 → 0 mientras se ve el anuncio

const COUNTER_CENTER: Vector2 = Vector2(70, 56)

var _edge: TextureRect = null
var _counter: Control = null
var _number: Label = null
var _caption: Label = null
var _flames: CPUParticles2D = null
var _sparks: CPUParticles2D = null
var _announce_box: HBoxContainer = null
var _title: Label = null
var _reward_label: Label = null
var _announce_tween: Tween = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Borde de fuego de la pantalla
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.8, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.95)
	tex.width = 160
	tex.height = 90
	_edge = TextureRect.new()
	_edge.texture = tex
	_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_edge.material = additive
	_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge.modulate.a = 0.0
	add_child(_edge)
	_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Contador
	_counter = Control.new()
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_counter)
	_counter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_counter.offset_left = -160.0
	_counter.offset_right = -20.0
	_counter.offset_top = -150.0
	_counter.offset_bottom = -10.0
	_counter.pivot_offset = Vector2(70, 70)
	_counter.draw.connect(_draw_counter)
	_flames = _make_flames()
	_counter.add_child(_flames)
	_sparks = _make_sparks(additive, 12, 0.45, 190.0, 0.16)
	_sparks.position = COUNTER_CENTER
	_counter.add_child(_sparks)
	_number = _make_label(60, 14)
	_counter.add_child(_number)
	_number.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_number.offset_top = 18.0
	_caption = _make_label(21, 8)
	_counter.add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_caption.offset_top = 84.0
	_counter.visible = false

	# Anuncio de nivel: una línea encima del contador, pegada al borde derecho
	_announce_box = HBoxContainer.new()
	_announce_box.alignment = BoxContainer.ALIGNMENT_END
	_announce_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_announce_box.add_theme_constant_override("separation", 8)
	add_child(_announce_box)
	_announce_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_announce_box.offset_left = -560.0
	_announce_box.offset_right = -24.0
	_announce_box.offset_top = -206.0
	_announce_box.offset_bottom = -150.0
	_title = _make_label(42, 12)
	_announce_box.add_child(_title)
	_reward_label = _make_label(34, 10)
	_reward_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	_announce_box.add_child(_reward_label)
	var icon := TextureRect.new()
	icon.texture = COIN
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(34, 34)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_announce_box.add_child(icon)
	_announce_box.visible = false

func _make_label(font_size: int, outline: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.08))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _make_flames() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = FLAME
	p.emitting = false
	p.amount = 24
	p.lifetime = 0.75
	p.position = Vector2(70, 74)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(36, 4)
	p.angle_min = -14.0
	p.angle_max = 14.0
	p.direction = Vector2(0, -1)
	p.spread = 9.0
	p.gravity = Vector2(0, -170)
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 95.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.7))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	return p

func _make_sparks(mat: Material, amount: int, life: float, speed: float, max_scale: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = STAR
	p.material = mat
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = life
	p.spread = 180.0
	p.gravity = Vector2(0, 260)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.angular_velocity_min = -320.0
	p.angular_velocity_max = 320.0
	p.scale_amount_min = max_scale * 0.35
	p.scale_amount_max = max_scale
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	return p

## ------------------------------------------------------------------
func on_streak_changed(kills: int) -> void:
	var old_tier: int = _tier
	_kills = kills
	_tier = KillStreak.get_tier(kills)
	if kills < MIN_SHOWN:
		if kills == 0 and not _is_breaking():
			_counter.visible = false
		_flames.emitting = false
		return
	_color = KillStreak.get_color(kills)
	var tint: Color = _color.lightened(0.35)
	if not _counter.visible or _is_breaking():
		_counter.set_meta("breaking", false)
		_counter.visible = true
		_counter.modulate = Color.WHITE
		_counter.rotation = 0.0
		UIMotion.enter(_counter, 0.0, Vector2(140, 0), 0.7, 0.3)
	_number.text = "x%d" % kills
	_number.add_theme_color_override("font_color", tint)
	_caption.text = tr("RACHA")
	_caption.add_theme_color_override("font_color", _color.lightened(0.55))
	UIMotion.punch(_number, 1.3 + 0.05 * float(_tier), 0.3)
	_sparks.color = _color.lightened(0.3)
	_sparks.restart()
	_sparks.emitting = true
	if _tier != old_tier or not _flames.emitting:
		_set_flames()
	if KillStreak.get_reward(kills) > 0:
		_play_announce(KillStreak.get_reward(kills))

func _set_flames() -> void:
	_flames.emitting = _tier > 0
	if _tier == 0:
		return
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([Color(_color.lightened(0.55), 0.9), Color(_color, 0.85), Color(_color.darkened(0.45), 0.0)])
	_flames.color_ramp = ramp
	_flames.amount = 12 if GameSettings.is_performance_mode() else 22 + 5 * _tier
	_flames.scale_amount_min = 0.32 + 0.04 * float(_tier)
	_flames.scale_amount_max = 0.55 + 0.07 * float(_tier)

func _play_announce(gold: int) -> void:
	_announce = 1.0
	_title.text = tr(KillStreak.TIERS[_tier - 1]["name"])
	_title.add_theme_color_override("font_color", _color.lightened(0.3))
	_reward_label.text = "+%d" % gold
	_announce_box.visible = true
	_announce_box.modulate.a = 1.0
	UIMotion.enter(_announce_box, 0.0, Vector2(260, 0), 0.8, 0.32)
	if SoundManager:
		SoundManager.play_sound("victory", 1.15 + 0.08 * float(_tier), -6.0)
		SoundManager.vibrate_light()
	if _announce_tween and _announce_tween.is_valid():
		_announce_tween.kill()
	_announce_tween = create_tween()
	_announce_tween.tween_interval(1.5)
	_announce_tween.tween_property(_announce_box, "modulate:a", 0.0, 0.3)
	_announce_tween.tween_callback(_announce_box.hide)

func _is_breaking() -> bool:
	return _counter.get_meta("breaking", false)

func on_streak_broken(lost: int) -> void:
	_flames.emitting = false
	if lost < MIN_SHOWN:
		return
	_counter.set_meta("breaking", true)
	_number.text = "x%d" % lost
	_number.add_theme_color_override("font_color", Color(0.62, 0.64, 0.72))
	_caption.text = tr("RACHA PERDIDA") if lost >= 5 else tr("RACHA")
	_caption.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42))
	var tw := _counter.create_tween()
	for i in range(4):
		tw.tween_property(_counter, "rotation", 0.09 * (1.0 if i % 2 == 0 else -1.0), 0.05)
	tw.tween_property(_counter, "rotation", 0.35, 0.45).set_delay(0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_counter, "modulate:a", 0.0, 0.45).set_delay(0.35)
	tw.tween_callback(func():
		if _is_breaking():
			_counter.set_meta("breaking", false)
			_counter.visible = false
			_counter.modulate.a = 1.0
			_counter.rotation = 0.0)

func _process(delta: float) -> void:
	_time += delta
	_announce = maxf(0.0, _announce - delta / 1.45)
	# Borde de la pantalla: solo un destello tenue y breve al subir de nivel
	var strength: float = 0.0 if GameSettings.is_performance_mode() else _announce * 0.30
	_edge.modulate = Color(_color, move_toward(_edge.modulate.a, strength, delta * 1.8))
	_edge.visible = _edge.modulate.a > 0.004
	if _counter.visible:
		var from: int = KillStreak.get_previous_goal(_kills)
		var to: int = KillStreak.get_next_goal(_kills)
		_progress = lerpf(_progress, float(_kills - from) / float(maxi(1, to - from)), 1.0 - exp(-10.0 * delta))
		_counter.queue_redraw()

func _draw_counter() -> void:
	if _is_breaking():
		return
	if _announce > 0.0:
		_draw_rays()
	# Avance hacia el próximo premio
	var r := Rect2(18, 116, 104, 8)
	var filled := Vector2(r.size.x * clampf(_progress, 0.0, 1.0), r.size.y)
	_counter.draw_rect(r.grow(2), Color(0.04, 0.04, 0.09, 0.85))
	_counter.draw_rect(Rect2(r.position, filled), KillStreak.get_color(maxi(5, KillStreak.get_next_goal(_kills))))
	_counter.draw_rect(Rect2(r.position, Vector2(filled.x, 3)), Color(1, 1, 1, 0.45))

## Rayos y onda detrás del número al alcanzar un nivel
func _draw_rays() -> void:
	var a: float = clampf(_announce * 2.0, 0.0, 1.0)
	var grow: float = 1.0 - pow(_announce, 4.0)
	for i in range(12):
		var ang: float = _time * 0.9 + float(i) * TAU / 12.0
		var half: float = 0.11 if i % 2 == 0 else 0.06
		var far: float = (120.0 if i % 2 == 0 else 88.0) * grow
		_counter.draw_polygon(PackedVector2Array([COUNTER_CENTER, COUNTER_CENTER + Vector2.from_angle(ang - half) * maxf(far, 4.0), COUNTER_CENTER + Vector2.from_angle(ang + half) * maxf(far, 4.0)]),
			PackedColorArray([Color(_color, 0.6 * a), Color(_color, 0.0), Color(_color, 0.0)]))
	_counter.draw_arc(COUNTER_CENTER, 30.0 + 95.0 * grow, 0.0, TAU, 40, Color(_color.lightened(0.4), _announce), 5.0 * _announce + 0.5)
