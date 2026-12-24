extends CPUParticles2D
class_name StarBurst

const SCENE: PackedScene = preload("res://scenes/effects/star_burst.tscn")

## Máximo de ráfagas simultáneas: con la pantalla llena no se distinguen y cuestan rendimiento
const MAX_ACTIVE: int = 14
const MAX_ACTIVE_PERFORMANCE: int = 8
static var _active: int = 0

func _ready() -> void:
	finished.connect(queue_free)

func _enter_tree() -> void:
	_active += 1

func _exit_tree() -> void:
	_active -= 1

func play_burst(pos: Vector2, p_color: Color = Color(1.0, 0.85, 0.25, 1.0), p_scale: float = 1.0, p_count: int = 8) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	global_position = pos
	if has_method("reset_physics_interpolation"):
		reset_physics_interpolation()
	amount = p_count
	color = p_color
	scale_amount_min = 0.12 * p_scale
	scale_amount_max = 0.22 * p_scale
	initial_velocity_min = 60.0 * p_scale
	initial_velocity_max = 140.0 * p_scale
	restart()
	emitting = true

static func create_burst(parent: Node, pos: Vector2, p_color: Color = Color(1.0, 0.85, 0.25, 1.0), p_scale: float = 1.0, p_count: int = 8) -> StarBurst:
	if not parent or not is_instance_valid(parent):
		return null
	if _active >= (MAX_ACTIVE_PERFORMANCE if GameSettings.is_performance_mode() else MAX_ACTIVE):
		return null
	var burst: StarBurst = SCENE.instantiate()
	burst.top_level = true
	burst.global_position = pos
	if burst.has_method("reset_physics_interpolation"):
		burst.reset_physics_interpolation()
	parent.add_child(burst)
	burst.play_burst(pos, p_color, p_scale, p_count)
	return burst
