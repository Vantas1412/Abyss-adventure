extends Node2D
class_name PoisonEffect

## Veneno del combo "Onda Tóxica": daña poco a poco al enemigo al que se pega.

const GREEN: Color = Color(0.45, 1.0, 0.25)
const TICK: float = 0.7

var _damage: int = 1
var _ticks: int = 4
var _timer: float = TICK
var _time: float = 0.0

static func apply(enemy: Node2D, damage: int, ticks: int = 4) -> void:
	if not is_instance_valid(enemy) or not enemy.is_in_group("enemies"):
		return
	var fx: PoisonEffect = enemy.get_node_or_null("PoisonEffect")
	if not fx:
		fx = PoisonEffect.new()
		fx.name = "PoisonEffect"
		fx.z_index = 1
		enemy.add_child(fx)
	fx._damage = maxi(1, damage)
	fx._ticks = ticks

func _physics_process(delta: float) -> void:
	_time += delta
	_timer -= delta
	queue_redraw()
	if _timer > 0.0:
		return
	_timer = TICK
	_ticks -= 1
	var enemy := get_parent()
	if enemy and enemy.is_in_group("enemies") and enemy.has_method("take_damage"):
		enemy.take_damage(_damage)
	if _ticks <= 0:
		queue_free()

func _draw() -> void:
	for i in range(5):
		var t: float = fposmod(_time * 0.9 + float(i) * 0.2, 1.0)
		var x: float = sin(float(i) * 2.4 + _time * 2.0) * 20.0
		var p := Vector2(x, 16.0 - 46.0 * t)
		var r: float = lerpf(5.5, 2.0, t)
		draw_circle(p, r, Color(GREEN, 0.75 * sin(t * PI)))
		draw_circle(p + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.8 * sin(t * PI)))
