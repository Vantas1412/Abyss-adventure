extends RefCounted
class_name VFXGlow

const GLOW_SHADER: Shader = preload("res://shaders/outer_glow.gdshader")
const TEX_SHADOW: Texture2D = preload("res://sprites/particles/shadow.svg")

static func create_glow_material(
	color: Color = Color(1.0, 0.85, 0.2, 1.0),
	radius: float = 12.0,
	intensity: float = 2.4,
	pulse_speed: float = 3.5,
	pulse_amount: float = 0.25,
	expand: float = 16.0,
	is_rainbow: bool = false,
	rainbow_speed: float = 1.6,
	inner_illumination: float = 0.0
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("glow_radius", radius)
	mat.set_shader_parameter("glow_intensity", intensity)
	mat.set_shader_parameter("pulse_speed", pulse_speed)
	mat.set_shader_parameter("pulse_amount", pulse_amount)
	mat.set_shader_parameter("expand_pixels", expand)
	mat.set_shader_parameter("is_rainbow", is_rainbow)
	mat.set_shader_parameter("rainbow_speed", rainbow_speed)
	mat.set_shader_parameter("inner_illumination", inner_illumination)
	return mat

static func apply_glow(
	target: CanvasItem,
	color: Color = Color(1.0, 0.85, 0.2, 1.0),
	radius: float = 12.0,
	intensity: float = 2.4,
	pulse_speed: float = 3.5,
	pulse_amount: float = 0.25,
	expand: float = 16.0,
	is_rainbow: bool = false,
	rainbow_speed: float = 1.6,
	inner_illumination: float = 0.0
) -> ShaderMaterial:
	if not target or not is_instance_valid(target):
		return null
	var mat = create_glow_material(color, radius, intensity, pulse_speed, pulse_amount, expand, is_rainbow, rainbow_speed, inner_illumination)
	target.material = mat
	return mat

static func remove_glow(target: CanvasItem) -> void:
	if target and is_instance_valid(target):
		target.material = null

static func apply_miniboss_crown(enemy: Node2D, base_y: float = -78.0) -> MinibossCrown:
	if not enemy or not is_instance_valid(enemy):
		return null
	var crown = enemy.get_node_or_null("MinibossCrown") as MinibossCrown
	if not crown:
		crown = MinibossCrown.new()
		crown.name = "MinibossCrown"
		crown.base_y = base_y
		enemy.add_child(crown)
	crown.base_y = base_y
	crown.visible = true
	return crown

static func apply_miniboss_aura(enemy: Node2D, color: Color = Color(1.0, 0.4, 0.1, 0.9)) -> MinibossAura:
	if not enemy or not is_instance_valid(enemy):
		return null
	var aura = enemy.get_node_or_null("MinibossAura") as MinibossAura
	if not aura:
		aura = MinibossAura.new()
		aura.name = "MinibossAura"
		enemy.add_child(aura)
		enemy.move_child(aura, 0)
	aura.visible = true
	aura.setup(color, 95.0, 18.0)
	return aura

## Polígono estático de sombra precalculado (12 vértices normalizados, sin asignaciones de memoria ni trig en runtime)
static var _unit_shadow_polygon: PackedVector2Array = PackedVector2Array([
	Vector2(1.0, 0.0),
	Vector2(0.866025, 0.5),
	Vector2(0.5, 0.866025),
	Vector2(0.0, 1.0),
	Vector2(-0.5, 0.866025),
	Vector2(-0.866025, 0.5),
	Vector2(-1.0, 0.0),
	Vector2(-0.866025, -0.5),
	Vector2(-0.5, -0.866025),
	Vector2(0.0, -1.0),
	Vector2(0.5, -0.866025),
	Vector2(0.866025, -0.5)
])

## Dibuja la sombra proyectada en el suelo para entidades usando shadow.svg
static func draw_paper_shadow(
	canvas: CanvasItem,
	base_scale_y: float = 0.375,
	sprite_pos_y: float = 0.0,
	base_y: float = 36.0,
	base_rx: float = 20.0,
	base_ry: float = 9.0
) -> void:
	if not canvas or not is_instance_valid(canvas):
		return
	var scale_mult: float = 1.0
	if base_scale_y > 0.0:
		scale_mult = (base_scale_y / 0.125) if base_scale_y <= 0.20 else (base_scale_y / 0.375)
	var altitude: float = max(0.0, -sprite_pos_y)
	var bob_effect: float = clamp(1.0 - (altitude * 0.015), 0.55, 1.0)
	var shadow_alpha: float = clamp(0.88 - (altitude * 0.005), 0.28, 0.88)
	var shadow_rx := base_rx * scale_mult * bob_effect
	var shadow_ry := base_ry * scale_mult * bob_effect
	var shadow_y := base_y * scale_mult
	
	# shadow.svg tiene una relación de aspecto 203.8 / 90.9 (~2.24:1) con degradado radial suave.
	# Se escala para que el núcleo oscuro cubra la base de la entidad
	# y el degradado radial difumine los bordes hacia el suelo de forma natural.
	var shadow_w: float = shadow_rx * 2.0 * 1.6
	var shadow_h: float = shadow_ry * 2.0 * 1.6
	var shadow_rect := Rect2(-shadow_w * 0.5, shadow_y - shadow_h * 0.5, shadow_w, shadow_h)
	
	canvas.draw_texture_rect(TEX_SHADOW, shadow_rect, false, Color(1.0, 1.0, 1.0, shadow_alpha))

## Configuración de transparencia de barras de vida de enemigos
## Por defecto son 70% transparentes (30% opacas). Al recibir daño son 100% visibles.
## Si no reciben daño durante 1.0s, regresan suavemente a 70% transparentes.
const ENEMY_HP_BAR_ALPHA: float = 0.30

static func setup_enemy_hp_bar(hp_bar: ProgressBar) -> void:
	if hp_bar and is_instance_valid(hp_bar):
		hp_bar.modulate.a = ENEMY_HP_BAR_ALPHA

static func flash_enemy_hp_bar(enemy: Node, hp_bar: ProgressBar, current_tween: Tween) -> Tween:
	if not hp_bar or not is_instance_valid(hp_bar) or not enemy or not is_instance_valid(enemy):
		return null
	if current_tween and current_tween.is_valid():
		current_tween.kill()
		
	# 100% visible inmediatamente al recibir daño
	hp_bar.modulate.a = 1.0
	
	if not enemy.is_inside_tree():
		return null
		
	# Regresa a 70% transparente si no recibe daño durante 1.0s
	var tw := enemy.create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(hp_bar, "modulate:a", ENEMY_HP_BAR_ALPHA, 0.35)
	return tw
