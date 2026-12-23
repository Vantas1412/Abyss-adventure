extends CPUParticles2D
class_name AmbientMotes

## Motas de luz que flotan por una sala para que el escenario no se vea quieto.
## Un solo nodo y una sola textura por sala; se apagan en modo rendimiento.

static var _dot: GradientTexture2D = null

static func create(parent: Node2D, area: Vector2, color: Color, count: int = 26) -> AmbientMotes:
	var m := AmbientMotes.new()
	m.name = "AmbientMotes"
	m._setup(area, color, count)
	parent.add_child(m)
	return m

func _setup(area: Vector2, tint: Color, count: int) -> void:
	texture = _get_dot()
	amount = count
	lifetime = 7.0
	preprocess = 7.0
	z_index = 4
	z_as_relative = false
	emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	emission_rect_extents = area * 0.5
	direction = Vector2(0.4, -1.0)
	spread = 60.0
	gravity = Vector2(0, -1.5)
	initial_velocity_min = 5.0
	initial_velocity_max = 18.0
	scale_amount_min = 0.35
	scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(tint, 0.0), Color(tint, 0.75), Color(tint, 0.35), Color(tint, 0.75), Color(tint, 0.0)])
	color_ramp = ramp

func _ready() -> void:
	visible = not GameSettings.is_performance_mode()
	GameSettings.performance_mode_changed.connect(func(on: bool): visible = not on)

static func _get_dot() -> GradientTexture2D:
	if not _dot:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.width = 16
		_dot.height = 16
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
	return _dot
