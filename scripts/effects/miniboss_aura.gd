class_name MinibossAura
extends Sprite2D

## Un degradado por color, compartido entre minijefes
static var _texture_cache: Dictionary = {}

var _base_scale: Vector2 = Vector2(1.0, 1.0)
var pulse_speed: float = 3.2
var pulse_strength: float = 0.06

func _ready() -> void:
	z_index = -1
	show_behind_parent = true

func _process(_delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) * 0.001 * pulse_speed
	var p: float = 1.0 + sin(t) * pulse_strength
	scale = _base_scale * p

## Configura el degradado circular: claro e intenso en el centro, saturado y transparente al exterior
func setup(color: Color, radius_px: float = 95.0, center_offset_y: float = 18.0) -> void:
	material = null # Sin shaders de glow
	z_index = -1
	show_behind_parent = true
	position = Vector2(0.0, center_offset_y)
	
	if not _texture_cache.has(color):
		_texture_cache[color] = _make_texture(color)
	texture = _texture_cache[color]
	
	var target_scale: float = (radius_px * 2.0) / 192.0
	_base_scale = Vector2(target_scale, target_scale)
	scale = _base_scale

static func _make_texture(color: Color) -> GradientTexture2D:
	var rep := Color(color.r, color.g, color.b, 1.0)
	
	# 1. Centro: color intenso y claro (blanqueado radiante con tinte del color del minijefe)
	var c_center := rep.lerp(Color.WHITE, 0.62)
	c_center.a = 0.95
	
	# 2. Núcleo intermedio: color intenso y saturado
	var c_mid1 := rep.lerp(Color.WHITE, 0.20)
	c_mid1.a = 0.82
	
	# 3. Anillo exterior difuso: saturado pero más translúcido
	var c_mid2 := Color(rep.r, rep.g, rep.b, 0.38)
	
	# 4. Borde exterior: saturado pero 100% transparente para fundirse suavemente simulando resplandor
	var c_edge := Color(rep.r, rep.g, rep.b, 0.0)
	
	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.68, 1.0])
	grad.colors = PackedColorArray([c_center, c_mid1, c_mid2, c_edge])
	
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 192
	tex.height = 192
	
	return tex
