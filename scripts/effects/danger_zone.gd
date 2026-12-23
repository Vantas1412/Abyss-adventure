extends Node2D
class_name DangerZone

## Círculo de aviso en el suelo que explota al llenarse. Lo usan el jefe y los élite volátiles.
## Se detiene con el bufo de parar el tiempo, igual que los enemigos.

signal exploded

var radius: float = 80.0
var delay: float = 0.9
var color: Color = Color(1.0, 0.35, 0.2)
var damage: int = 1
var source: Node2D = null
var _time: float = 0.0
var _room: Node = null

static func create(parent: Node, pos: Vector2, p_radius: float, p_delay: float, p_color: Color, p_source: Node2D = null) -> DangerZone:
	if not is_instance_valid(parent):
		return null
	var z := DangerZone.new()
	z.radius = p_radius
	z.delay = p_delay
	z.color = p_color
	z.source = p_source
	z.z_index = 1
	z.z_as_relative = false
	parent.add_child(z)
	z.global_position = pos
	z.reset_physics_interpolation()
	return z

func _ready() -> void:
	_room = get_tree().get_first_node_in_group("combat_room")

func _physics_process(delta: float) -> void:
	if is_instance_valid(_room) and _room.get("_time_stop_active") == true:
		return
	_time += delta
	queue_redraw()
	if _time >= delay:
		_explode()

func _explode() -> void:
	set_physics_process(false)
	ExplosionEffect.create_explosion(get_parent(), global_position, radius / 75.0, true)
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		var dist: float = player.global_position.distance_to(global_position)
		if dist <= radius:
			player.take_damage(damage, source if is_instance_valid(source) else null)
		if dist <= radius + 200.0:
			player.apply_screen_shake(3.0, 0.16)
	exploded.emit()
	queue_free()

func _draw() -> void:
	var k: float = clampf(_time / delay, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(color, 0.12))
	draw_circle(Vector2.ZERO, radius * k, Color(color, 0.18 + 0.22 * k))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 44, Color(color.lightened(0.25), 0.65 + 0.35 * absf(sin(_time * 14.0))), 3.5)
	for i in range(4):
		var a: float = _time * 1.6 + float(i) * TAU / 4.0
		draw_arc(Vector2.ZERO, radius * 0.86, a, a + 0.6, 8, Color(color.lightened(0.5), 0.8), 4.0)
