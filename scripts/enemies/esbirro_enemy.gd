extends EnemyBase
class_name EsbirroEnemy

## ESBIRRO: sirviente débil del Invocador y del jefe. No cuenta como baja (no da oro ni racha)
## y desaparece cuando muere quien lo invocó.

var summoner: Node2D = null
var _spawn_timer: float = 0.45

func _init() -> void:
	counts_as_kill = false
	_base_scale = Vector2(0.4, 0.4)

func setup(p_summoner: Node2D, p_health: int, p_normal_mode: bool) -> void:
	summoner = p_summoner
	is_normal_mode = p_normal_mode
	max_health = maxi(1, p_health)
	current_health = max_health
	move_speed = 128.0 if is_normal_mode else 158.0

func _on_ready() -> void:
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_contact_damage_cooldown = 0.8
	if is_instance_valid(summoner) and summoner.has_signal("died"):
		summoner.died.connect(vanish.unbind(1))

func _is_touching_player(player: Node2D) -> bool:
	return global_position.distance_to(player.global_position) <= 46.0

func vanish() -> void:
	if _is_dying:
		return
	SmokeBurst.create_burst(get_parent(), global_position, Color(1.0, 0.6, 0.45, 0.8), 0.6, 4)
	_die()

func _physics_process(delta: float) -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_move_towards(Vector2.ZERO, 0.0, delta)
		_update_sprite(delta)
		return
	_spawn_timer -= delta
	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	_face(dir.x)
	if _spawn_timer > 0.0:
		_move_towards(Vector2.ZERO, 0.0, delta)
	else:
		var wave: Vector2 = dir.orthogonal() * sin(_bob_time * 0.6) * 0.5
		_move_towards((dir + wave + _get_separation_vector() * 0.6 + _get_wall_avoidance_vector() * 0.6).normalized(), move_speed, delta)
	if _try_contact_damage(player, delta):
		velocity = -dir * 190.0
	_update_sprite(delta, 6.0, 7.0)
