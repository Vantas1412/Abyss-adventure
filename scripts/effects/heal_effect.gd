extends Node2D
class_name HealEffect

## Cruces menta que suben y un anillo que se abre sobre quien recibe la curación.

const MINT: Color = Color(0.35, 1.0, 0.74)
const DURATION: float = 0.8

var _time: float = 0.0
var _radius: float = 34.0
var _color: Color = MINT
var _crosses: Array[Vector3] = [] # x, retardo, tamaño

static func create(target: Node2D, radius: float = 34.0, color: Color = MINT) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var fx := HealEffect.new()
	fx._radius = radius
	fx._color = color
	fx.z_index = 1
	for i in range(3 if GameSettings.is_performance_mode() else 5):
		fx._crosses.append(Vector3(randf_range(-0.8, 0.8) * radius, randf() * 0.3, randf_range(4.0, 7.0)))
	target.add_child(fx)

static func draw_cross(canvas: CanvasItem, pos: Vector2, size: float, color: Color) -> void:
	var t: float = size * 0.36
	canvas.draw_rect(Rect2(pos.x - t, pos.y - size, t * 2.0, size * 2.0), color)
	canvas.draw_rect(Rect2(pos.x - size, pos.y - t, size * 2.0, t * 2.0), color)

func _process(delta: float) -> void:
	_time += delta
	if _time >= DURATION:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var k: float = _time / DURATION
	draw_arc(Vector2(0, 8), _radius * lerpf(0.4, 1.25, ease(k, 0.4)), 0.0, TAU, 28, Color(_color, (1.0 - k) * 0.8), 3.0 * (1.0 - k) + 0.5)
	for c in _crosses:
		var t: float = clampf((_time - c.y) / (DURATION - c.y), 0.0, 1.0)
		if t > 0.0:
			draw_cross(self, Vector2(c.x, 14.0 - 52.0 * t), c.z, Color(_color.lightened(0.25), sin(t * PI)))
