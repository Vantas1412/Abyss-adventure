extends EnemyBase
class_name LadronEnemy

## LADRÓN: visita rara. Corre hacia el jugador, le quita algo de oro (sin hacer daño) y huye.
## Si lo atrapas te devuelve el doble; si no, escapa con el botín. No cuenta para limpiar la sala,
## y si la limpias antes de que escape suelta lo robado.

enum State { HUNT, FLEE, ESCAPE }

const GOLD: Color = Color(1.0, 0.84, 0.28)
const FLEE_TIME: float = 9.0
const HUNT_TIME: float = 12.0

var state: State = State.HUNT
var stolen_gold: int = 0
var _timer: float = HUNT_TIME
var _coin_trail: float = 0.0

func _on_difficulty_set() -> void:
	move_speed = 235.0 if is_normal_mode else 265.0

func _on_ready() -> void:
	FloatingText.spawn(get_parent(), global_position + Vector2(0, -70), tr("¡LADRÓN!"), GOLD, 30)
	if SoundManager:
		SoundManager.play_sound("coin", 0.7, 0.0)

func _is_touching_player(player: Node2D) -> bool:
	return global_position.distance_to(player.global_position) <= 56.0

func _steal(player: Player) -> void:
	stolen_gold = mini(player.gold, clampi(int(float(player.gold) * 0.1), 4, 15))
	state = State.FLEE
	_timer = FLEE_TIME
	velocity = (global_position - player.global_position).normalized() * move_speed * 1.5
	_punch(Vector2(1.3, 0.75), 0.3)
	if stolen_gold > 0:
		player.set_gold(player.gold - stolen_gold)
		FloatingText.spawn(get_parent(), player.global_position + Vector2(0, -60), "-%d" % stolen_gold, Color(1.0, 0.4, 0.35), 34)
		StarBurst.create_burst(get_parent(), player.global_position, GOLD, 1.0, 6)
	if SoundManager:
		SoundManager.play_coin()

func _give_back(amount: int) -> void:
	var player := _get_player() as Player
	if player and amount > 0:
		player.add_gold(amount)
		FloatingText.spawn(get_parent(), global_position + Vector2(0, -50), "+%d" % amount, GOLD, 38)
		StarBurst.create_burst(get_parent(), global_position, GOLD, 1.3, 9)

## La sala se despejó con el Ladrón todavía dentro
func on_room_cleared() -> void:
	if _is_dying:
		return
	_give_back(stolen_gold)
	_leave()

func _leave() -> void:
	SmokeBurst.create_burst(get_parent(), global_position, Color(0.55, 0.62, 0.75, 0.9), 1.2, 8)
	_is_dying = true
	set_physics_process(false)
	remove_from_group("enemies")
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(0.1, 1.6), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

func _on_death() -> void:
	_give_back(maxi(4, stolen_gold * 2))
	var room := _get_room()
	if room:
		DeathCrossEffect.create_cross(room, global_position, 50.0)

func _physics_process(delta: float) -> void:
	var player := _get_player() as Player
	if not player:
		_update_sprite(delta)
		return
	_timer -= delta
	var to_player: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_player.normalized()
	var wall: Vector2 = _get_wall_avoidance_vector()
	if state == State.HUNT:
		_face(dir.x)
		_move_towards((dir + dir.orthogonal() * sin(_bob_time * 0.4) * 0.5 + wall * 0.6).normalized(), move_speed, delta, 1000.0)
		if _is_touching_player(player) and not player.is_dead:
			_steal(player)
		elif _timer <= 0.0:
			_leave()
	else:
		# Huye del jugador; junto a un muro resbala hacia el lado más despejado
		var away: Vector2 = -dir
		var lateral: Vector2 = away.orthogonal()
		var to_center: Vector2 = _room_bounds.get_center() - global_position
		if lateral.dot(to_center) < 0.0:
			lateral = -lateral
		var flee: Vector2 = (away + lateral * (1.2 if wall != Vector2.ZERO else 0.35) + wall * 1.3).normalized()
		_face(flee.x)
		_move_towards(flee, move_speed * (0.62 if to_player.length() > 420.0 else 0.92), delta, 1100.0)
		_coin_trail -= delta
		if stolen_gold > 0 and _coin_trail <= 0.0:
			_coin_trail = 0.5
			StarBurst.create_burst(get_parent(), global_position, GOLD, 0.45, 2)
		if _timer <= 0.0:
			if stolen_gold > 0:
				FloatingText.spawn(get_parent(), global_position + Vector2(0, -60), tr("¡Escapó!"), Color(1.0, 0.5, 0.4), 28)
			_leave()
	_update_sprite(delta, 11.0, 7.0)

func _draw() -> void:
	super._draw()
	if state == State.FLEE:
		# Reloj de escape sobre la cabeza
		var k: float = clampf(_timer / FLEE_TIME, 0.0, 1.0)
		draw_circle(Vector2(0, -66), 10.0, Color(0.05, 0.05, 0.09, 0.8))
		draw_arc(Vector2(0, -66), 8.0, -PI * 0.5, -PI * 0.5 + TAU * k, 20, GOLD if k > 0.35 else Color(1.0, 0.35, 0.3), 4.0)
