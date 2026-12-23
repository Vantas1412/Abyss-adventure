extends Node2D
class_name StreakAura

## Fuego de racha alrededor del jugador: crece y cambia de color con cada nivel, y lanza una
## onda al subir. Solo visual.

const FLAME: Texture2D = preload("res://sprites/particles/llama.png")

var _flames: CPUParticles2D = null
var _tier: int = 0
var _color: Color = Color.WHITE
var _wave: float = 1.0
var _time: float = 0.0

func _ready() -> void:
	z_index = -1
	_flames = CPUParticles2D.new()
	_flames.texture = FLAME
	_flames.emitting = false
	_flames.amount = 26
	_flames.lifetime = 0.6
	_flames.local_coords = false
	_flames.position = Vector2(0, 26)
	_flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_flames.emission_rect_extents = Vector2(26, 7)
	_flames.direction = Vector2(0, -1)
	_flames.spread = 12.0
	_flames.gravity = Vector2(0, -160)
	_flames.initial_velocity_min = 30.0
	_flames.initial_velocity_max = 75.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	_flames.scale_amount_curve = curve
	_flames.angle_min = -12.0
	_flames.angle_max = 12.0
	add_child(_flames)
	set_process(false)

func set_streak(kills: int) -> void:
	var tier: int = KillStreak.get_tier(kills)
	if tier == _tier:
		return
	var up: bool = tier > _tier
	_tier = tier
	_color = KillStreak.get_color(kills)
	_flames.emitting = tier > 0
	if tier > 0:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		ramp.colors = PackedColorArray([Color(_color.lightened(0.5), 0.85), Color(_color, 0.8), Color(_color.darkened(0.4), 0.0)])
		_flames.color_ramp = ramp
		_flames.amount = (8 if GameSettings.is_performance_mode() else 16 + 7 * tier)
		_flames.scale_amount_min = 0.26 + 0.05 * float(tier)
		_flames.scale_amount_max = 0.45 + 0.09 * float(tier)
	if up:
		_wave = 0.0
	set_process(true)

func _process(delta: float) -> void:
	_time += delta
	_wave = minf(1.0, _wave + delta * 1.7)
	queue_redraw()
	if _tier == 0 and _wave >= 1.0:
		set_process(false)

func _draw() -> void:
	if _tier > 0:
		var pulse: float = 0.5 + 0.5 * sin(_time * 6.0)
		draw_set_transform(Vector2(0, 32), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 34.0 + 3.0 * float(_tier) + pulse * 3.0, Color(_color, 0.16 + 0.05 * pulse))
		draw_arc(Vector2.ZERO, 34.0 + 3.0 * float(_tier) + pulse * 3.0, 0.0, TAU, 32, Color(_color, 0.55), 2.5)
		draw_set_transform(Vector2.ZERO)
	if _wave < 1.0:
		var r: float = lerpf(30.0, 330.0, ease(_wave, 0.35))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(_color, 1.0 - _wave), 14.0 * (1.0 - _wave) + 1.0)
		draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 48, Color(_color.lightened(0.5), 0.7 * (1.0 - _wave)), 5.0)
