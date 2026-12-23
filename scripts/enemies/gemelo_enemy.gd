extends EnemyBase
class_name GemeloEnemy

## GEMELO: persigue al jugador y, al morir, se parte en dos mitades más rápidas y
## frágiles que atacan cada una por un lado.

enum Half { NONE, ROSA, TURQUESA }

const TEX_ROSA: Texture2D = preload("res://sprites/characters/gemelo_rosa.png")
const TEX_TURQUESA: Texture2D = preload("res://sprites/characters/gemelo_turquesa.png")
const ROSA: Color = Color(1.0, 0.32, 0.56)
const TURQUESA: Color = Color(0.2, 0.92, 0.86)

var half: Half = Half.NONE
var _launch_timer: float = 0.0

func _on_ready() -> void:
	if half == Half.NONE:
		return
	sprite.texture = TEX_ROSA if half == Half.ROSA else TEX_TURQUESA
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if col and col.shape is CircleShape2D:
		col.shape = col.shape.duplicate()
		col.shape.radius = 20.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = ROSA if half == Half.ROSA else TURQUESA
	fill.set_corner_radius_all(3)
	hp_bar.add_theme_stylebox_override("fill", fill)
	hp_bar.offset_left = -22.0
	hp_bar.offset_right = 22.0

func _on_difficulty_set() -> void:
	move_speed = 100.0 if is_normal_mode else 122.0

## Convierte esta instancia en una de las dos mitades (antes de entrar al árbol)
func setup_half(p_half: Half, p_health: int, p_normal_mode: bool, launch_velocity: Vector2, p_scale: float) -> void:
	half = p_half
	is_normal_mode = p_normal_mode
	max_health = maxi(1, p_health)
	current_health = max_health
	move_speed = 158.0 if is_normal_mode else 188.0
	_base_scale = Vector2(p_scale, p_scale)
	velocity = launch_velocity
	_launch_timer = 0.4
	_contact_damage_cooldown = 0.7

func _physics_process(delta: float) -> void:
	var player := _get_player()
	if not player or not is_instance_valid(player):
		_move_towards(Vector2.ZERO, 0.0, delta)
		_update_sprite(delta)
		return
	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	_face(dir.x)

	if _launch_timer > 0.0:
		# Las mitades salen despedidas antes de empezar a perseguir
		_launch_timer -= delta
		_move_towards(Vector2.ZERO, 0.0, delta, 700.0)
	else:
		var side := Vector2.ZERO
		if half != Half.NONE:
			# Cada mitad rodea por su lado hasta estar cerca
			var flank: float = clampf((to_player.length() - 80.0) / 220.0, 0.0, 0.9)
			side = dir.orthogonal() * (1.0 if half == Half.ROSA else -1.0) * flank
		else:
			side = dir.orthogonal() * sin(_bob_time * 0.55) * 0.45
		var near: Vector2 = -dir * 0.8 if to_player.length() < 46.0 else Vector2.ZERO
		var desired: Vector2 = (dir + side + _get_separation_vector() * 0.45 + _get_wall_avoidance_vector() * 0.8 + near).normalized()
		_move_towards(desired, move_speed, delta)
	if _try_contact_damage(player, delta):
		velocity = -dir * 160.0
	_update_sprite(delta, 9.0 if half != Half.NONE else 5.0, 6.0)

func _on_death() -> void:
	if half != Half.NONE:
		return
	var room := _get_room()
	if not room or not room.has_method("spawn_split_enemy"):
		return
	var player := _get_player()
	var dir: Vector2 = (player.global_position - global_position).normalized() if player else Vector2.DOWN
	var side: Vector2 = dir.orthogonal()
	var hp: int = int(ceil(float(max_health) * (0.35 if is_miniboss else 0.5)))
	var half_scale: float = 0.42 if is_miniboss else 0.32
	for h in [Half.ROSA, Half.TURQUESA]:
		var s: float = 1.0 if h == Half.ROSA else -1.0
		var child: GemeloEnemy = load(scene_file_path).instantiate()
		child.setup_half(h, hp, is_normal_mode, (side * s - dir * 0.35) * 330.0, half_scale)
		room.spawn_split_enemy(child, global_position + side * s * 22.0)
	StarBurst.create_burst(get_parent(), global_position, ROSA, 1.1, 5)
	StarBurst.create_burst(get_parent(), global_position, TURQUESA, 1.1, 5)
	if SoundManager:
		SoundManager.play_sound("projectile_hit", 0.6, 0.0)
