extends Node2D
class_name CombatRoom

signal all_enemies_cleared
signal enemy_count_changed(remaining: int)
signal enemy_roster_updated(active_normal: int, active_miniboss: int, queue_normal: int, queue_miniboss: int)
signal beggar_encountered(beggar: DungeonBeggar)
signal shop_encountered
signal enemy_defeated(enemy: Node2D)
signal time_hazard_phase_changed(is_fast: bool)

@export var room_number: int = 1

var shooter_scene = preload("res://scenes/enemies/shooter_enemy.tscn")
var explosive_scene = preload("res://scenes/enemies/explosive_enemy.tscn")
var gunner_scene = preload("res://scenes/enemies/gunner_enemy.tscn")
var freezer_scene = preload("res://scenes/enemies/freezer_enemy.tscn")
var bull_scene = preload("res://scenes/enemies/bull_enemy.tscn")
var mage_scene = preload("res://scenes/enemies/mage_enemy.tscn")
var slime_scene = preload("res://scenes/enemies/slime_enemy.tscn")
var escudero_scene = preload("res://scenes/enemies/escudero_enemy.tscn")
var curandera_scene = preload("res://scenes/enemies/curandera_enemy.tscn")
var gemelo_scene = preload("res://scenes/enemies/gemelo_enemy.tscn")
var topo_scene = preload("res://scenes/enemies/topo_enemy.tscn")

## Sala en la que se estrena cada enemigo nuevo (ese día aparece seguro al menos uno)
const ESCUDERO_ROOM: int = 4
const CURANDERA_ROOM: int = 5
const GEMELO_ROOM: int = 7
const TOPO_ROOM: int = 8
const INVOCADOR_ROOM: int = 10
var invocador_scene = preload("res://scenes/enemies/invocador_enemy.tscn")
var ladron_scene = preload("res://scenes/enemies/ladron_enemy.tscn")
var boss_scene = preload("res://scenes/enemies/rey_abismo_boss.tscn")

## Jefe: una sala entera para él cada 12 niveles (12, 24, 36...)
const BOSS_EVERY: int = 12
var boss: ReyAbismoBoss = null

## Élites: enemigos normales con un rasgo extra, desde la sala 3
const ELITE_FIRST_ROOM: int = 3
## Ladrón: visita rara fuera de la cuenta de enemigos
const THIEF_FIRST_ROOM: int = 3
const THIEF_CHANCE: float = 0.16
var _thief_timer: float = -1.0

var _debut_scene: PackedScene = null
var _active_by_scene: Dictionary = {}
var pickup_scene = preload("res://scenes/items/pickup_item.tscn")
var buff_pickup_scene = preload("res://scenes/items/buff_pickup.tscn")
var beggar_scene = preload("res://scenes/environment/dungeon_beggar.tscn")
var shop_pedestal_scene = preload("res://scenes/environment/shop_pedestal.tscn")
const ProceduralFloorGenerator = preload("res://scripts/environment/procedural_floor_generator.gd")
const ExplosionEffect = preload("res://scripts/effects/explosion_effect.gd")
const DeathCrossEffect = preload("res://scripts/effects/death_cross_effect.gd")
const LAVA_TEX: Texture2D = preload("res://sprites/environment/lava.png")
const METEOR_TEX: Texture2D = preload("res://sprites/environment/meteoro.png")
const RANGO_EXP_TEX: Texture2D = preload("res://sprites/particles/rango exp.png")
const GLITTER_TEX: Texture2D = preload("res://sprites/particles/glitter.png")
const SMOKE_TEX: Texture2D = preload("res://sprites/particles/part_smoke.png")
const LAVA_SHADER: Shader = preload("res://shaders/lava_hazard.gdshader")

const MAX_ACTIVE_SLOTS_HARD: int = 8
const MAX_ACTIVE_SLOTS_NORMAL: int = 5
const DANGEROUS_ACTIVE_SLOTS_HARD: int = 13
const DANGEROUS_ACTIVE_SLOTS_NORMAL: int = 9
const MAX_ACTIVE_SLOTS: int = 13
const REINFORCEMENT_INTERVAL: float = 2.0
const BATCH_SPAWN_COUNT: int = 2

static var total_bosses_killed_run: int = 0

func is_dangerous_level() -> bool:
	return room_number > 0 and (room_number % 6 == 0)

func is_boss_room() -> bool:
	return room_number > 0 and room_number % BOSS_EVERY == 0

func get_max_active_slots() -> int:
	if is_dangerous_level():
		return DANGEROUS_ACTIVE_SLOTS_HARD if is_hard_mode else DANGEROUS_ACTIVE_SLOTS_NORMAL
	return MAX_ACTIVE_SLOTS_HARD if is_hard_mode else MAX_ACTIVE_SLOTS_NORMAL

func get_remaining_enemies() -> int:
	return _remaining_enemies

var _reinforcement_timer: float = 2.0

var _remaining_enemies: int = 0
var _pending_normal: int = 0
var _pending_minibosses: int = 0
var _active_normal_count: int = 0
var _active_miniboss_count: int = 0
var _extra_hp: int = 0
var _available_scenes: Array[PackedScene] = []
var _current_polygon: PackedVector2Array = []
var _room_bounds: Rect2
var _floor_data: Dictionary = {}
var current_beggar: DungeonBeggar = null
var current_shop_pedestal: ShopPedestal = null
var _spawned_miniboss_in_room: bool = false

# Control de economía y drops por sala (anti-inflación en partidas largas)
var _coins_dropped_in_room: int = 0
var _gold_fever_coins_awarded: int = 0
var _midas_coins_dropped_in_room: int = 0
var _miniboss_coins_dropped_in_room: int = 0

enum HazardType {
	NONE = 0,
	VOLCANO = 1,          # alerta de volcán
	GOLD_FEVER = 2,       # fiebre de oro
	TIME_INSTABILITY = 3, # inestabilidad temporal
	LAVA_FLOOR = 4        # suelo de lava
}

var active_hazard: HazardType = HazardType.NONE
var _hazard_cleared: bool = false

# Variables de Alerta de Volcán (meteoros cada 1s con 1s de aviso)
var _volcano_spawn_timer: float = 1.0
var _active_meteors: Array[Dictionary] = []

# Variables de Inestabilidad Temporal (+10% / -10% cada 5s)
var _time_instability_timer: float = 5.0
var _time_fast_phase: bool = true

# Variables de Suelo de Lava (charcos con calentamiento progresivo, humo y daño rápido tras 0.5s continuo)
const LAVA_BURN_INTERVAL: float = 0.5
var _lava_pools: Array[Dictionary] = []
var _lava_damage_timer: float = 0.0
var _player_lava_contact_time: float = 0.0
var _lava_smoke_particles: Array[Dictionary] = []
var _lava_smoke_spawn_timer: float = 0.0

# Bufos de combate
var time_stop_timer: float = 0.0
var _time_stop_active: bool = false
var _explosion_buff_radius: float = 0.0
var _explosion_buff_alpha: float = 0.0
var _explosion_buff_pos: Vector2 = Vector2.ZERO

@onready var puddles_container: Node2D = $PuddlesContainer
@onready var enemies_container: Node2D = $EnemiesContainer
@onready var walls_body: StaticBody2D = $Walls

var is_hard_mode: bool = false
var _floor_canvas: Node2D = null
var _platforms_container: Node2D = null
var _baked_floor: BakedFloor = null # solo en modo rendimiento
var _ao_canvas: Node2D = null
var _lava_container: Node2D = null
var _hazard_canvas: Node2D = null

func _ensure_room_layers() -> void:
	# Capa 1: FloorCanvas (z_index = 0, hijo 0) - Dibuja el suelo base y los tiles de suelo
	if not _floor_canvas or not is_instance_valid(_floor_canvas):
		_floor_canvas = get_node_or_null("FloorCanvas")
		if not _floor_canvas:
			_floor_canvas = Node2D.new()
			_floor_canvas.name = "FloorCanvas"
			_floor_canvas.z_index = 0
			_floor_canvas.z_as_relative = false
			add_child(_floor_canvas)
			_floor_canvas.draw.connect(_on_floor_canvas_draw)
		else:
			_floor_canvas.z_index = 0
			_floor_canvas.z_as_relative = false
	move_child(_floor_canvas, 0)
	
	# Capa 2: PlatformsContainer (z_index = 1, hijo 1) - Contiene las plataformas pisables 2x2
	if not _platforms_container or not is_instance_valid(_platforms_container):
		_platforms_container = get_node_or_null("PlatformsContainer")
		if not _platforms_container:
			_platforms_container = Node2D.new()
			_platforms_container.name = "PlatformsContainer"
			_platforms_container.z_index = 1
			_platforms_container.z_as_relative = false
			add_child(_platforms_container)
		else:
			_platforms_container.z_index = 1
			_platforms_container.z_as_relative = false
	move_child(_platforms_container, 1)

	# Capa 3: AOCanvas (z_index = 1, hijo 2) - Dibuja el degradado de oclusión ambiental perimetral
	# Al tener z_index = 1 y ser hijo posterior a PlatformsContainer, se dibuja POR ENCIMA de las plataformas
	# pero POR DEBAJO de enemigos y jugador (que tienen z_index = 2).
	if not _ao_canvas or not is_instance_valid(_ao_canvas):
		_ao_canvas = get_node_or_null("AOCanvas")
		if not _ao_canvas:
			_ao_canvas = Node2D.new()
			_ao_canvas.name = "AOCanvas"
			_ao_canvas.z_index = 1
			_ao_canvas.z_as_relative = false
			add_child(_ao_canvas)
			_ao_canvas.draw.connect(_on_ao_canvas_draw)
		else:
			_ao_canvas.z_index = 1
			_ao_canvas.z_as_relative = false
	move_child(_ao_canvas, 2)

	# Capa 4: LavaContainer (z_index = 1) - Sprites de charcos de lava con shader de contraste pulsante
	if not _lava_container or not is_instance_valid(_lava_container):
		_lava_container = get_node_or_null("LavaContainer")
		if not _lava_container:
			_lava_container = Node2D.new()
			_lava_container.name = "LavaContainer"
			_lava_container.z_index = 1
			_lava_container.z_as_relative = false
			add_child(_lava_container)
		else:
			_lava_container.z_index = 1
			_lava_container.z_as_relative = false

	# Capa 5: HazardCanvas (z_index = 1, hijo posterior) - Dibuja peligros ambientales (Meteoros),
	# muros de piedra y efectos de combate POR ENCIMA del suelo, plataformas y oclusión ambiental.
	if not _hazard_canvas or not is_instance_valid(_hazard_canvas):
		_hazard_canvas = get_node_or_null("HazardCanvas")
		if not _hazard_canvas:
			_hazard_canvas = Node2D.new()
			_hazard_canvas.name = "HazardCanvas"
			_hazard_canvas.z_index = 1
			_hazard_canvas.z_as_relative = false
			add_child(_hazard_canvas)
			_hazard_canvas.draw.connect(_on_hazard_canvas_draw)
		else:
			_hazard_canvas.z_index = 1
			_hazard_canvas.z_as_relative = false
	var target_lava_idx: int = 3
	if puddles_container and is_instance_valid(puddles_container):
		move_child(puddles_container, 3)
		target_lava_idx = 4
	move_child(_lava_container, target_lava_idx)
	move_child(_hazard_canvas, target_lava_idx + 1)

func _get_or_create_floor_canvas() -> Node2D:
	_ensure_room_layers()
	return _floor_canvas

func _queue_hazards_redraw() -> void:
	if _hazard_canvas and is_instance_valid(_hazard_canvas):
		_hazard_canvas.queue_redraw()

func _on_floor_canvas_draw() -> void:
	if _current_polygon.is_empty() or not _floor_canvas:
		return
	if is_instance_valid(_baked_floor) and _baked_floor.is_ready_to_draw:
		_baked_floor.draw_on(_floor_canvas)
	else:
		_paint_floor(_floor_canvas)

func _paint_floor(canvas: CanvasItem) -> void:
	# 1. Relleno base del suelo de la mazmorra: color #11211e solicitado
	canvas.draw_colored_polygon(_current_polygon, Color("11211e"))
	# 2. Suelo procedural por tiles: roca sin outline, pasto y rocas de transición
	if not _floor_data.is_empty():
		ProceduralFloorGenerator.draw_floor_tiles(canvas, _floor_data)

func _update_baked_floor(performance: bool) -> void:
	if is_instance_valid(_baked_floor):
		_baked_floor.queue_free()
	_baked_floor = null
	if performance and not _current_polygon.is_empty():
		_baked_floor = BakedFloor.create(_floor_canvas, _room_bounds.grow(24.0), _paint_floor, _update_floor_canvas)
	_update_floor_canvas()

func _on_ao_canvas_draw() -> void:
	# Oclusión ambiental perimetral omitida: paredes invisibles sin sombra de muro
	return

func _on_hazard_canvas_draw() -> void:
	if _current_polygon.is_empty() or not _hazard_canvas or not is_instance_valid(_hazard_canvas):
		return
		
	# 1. Peligro Ambiental: Suelo de Lava (los sprites con shader de contraste se gestionan en _lava_container;
	# se mantiene dibujo fallback únicamente si _lava_container no tuviera hijos)
	if active_hazard == HazardType.LAVA_FLOOR and not _lava_pools.is_empty() and (_lava_container == null or _lava_container.get_child_count() == 0):
		var t_sec: float = float(Time.get_ticks_msec()) * 0.003
		for pool in _lava_pools:
			var pos: Vector2 = pool["pos"]
			var rad: float = float(pool["radius"])
			var p_seed: float = float(pool.get("seed", 0.0))
			var p_rot: float = float(pool.get("rot", 0.0))
			var pulse: float = (sin(t_sec + p_seed) + 1.0) * 0.5
			var cur_scale: float = ((rad * 2.0) / 128.0) * (0.97 + pulse * 0.06)
			_hazard_canvas.draw_set_transform(pos, p_rot, Vector2(cur_scale, cur_scale))
			var lava_color := Color(1.0 + pulse * 0.15, 1.0 + pulse * 0.08, 1.0, 0.95)
			_hazard_canvas.draw_texture(LAVA_TEX, Vector2(-64.0, -64.0), lava_color)
		_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. Peligro Ambiental: Alerta de Volcán (indicador de impacto de rango y proyectil meteoro)
	if not _active_meteors.is_empty():
		for m in _active_meteors:
			var m_pos: Vector2 = m["pos"]
			var m_rad: float = float(m["radius"])
			var m_state: String = m["state"]
			if m_state == "warning":
				var m_timer: float = float(m["timer"])
				var prog: float = clampf(1.0 - (m_timer / 1.0), 0.0, 1.0)
				
				# A. Indicador de impacto en el suelo con "rango exp.png" (150x150)
				var base_scale: float = (m_rad * 2.0) / 150.0
				
				# 1. Anillo exterior fijo que delimita la zona de impacto
				_hazard_canvas.draw_set_transform(m_pos, 0.0, Vector2(base_scale, base_scale))
				var ring_alpha: float = 0.40 + prog * 0.45
				var ring_glow: float = 1.0 + prog * 0.85
				var ring_col := Color(ring_glow, 0.35 * ring_glow, 0.12 * ring_glow, ring_alpha)
				_hazard_canvas.draw_texture(RANGO_EXP_TEX, Vector2(-75.0, -75.0), ring_col)
				
				# 2. Indicador interior que se expande hacia el borde con prog (0.0 -> 1.0)
				if prog > 0.05:
					var fill_scale: float = base_scale * prog
					_hazard_canvas.draw_set_transform(m_pos, 0.0, Vector2(fill_scale, fill_scale))
					var fill_alpha: float = 0.55 + prog * 0.40
					var fill_glow: float = 1.0 + prog * 1.2
					var fill_col := Color(fill_glow, 0.85 * fill_glow, 0.25 * fill_glow, fill_alpha)
					_hazard_canvas.draw_texture(RANGO_EXP_TEX, Vector2(-75.0, -75.0), fill_col)
				_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				
				# B. Rescoldos y chispas desprendiéndose de la cola en el aire (Opción 4)
				var sparks: Array = m.get("sparks", [])
				for s in sparks:
					var s_life_ratio: float = clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
					var s_scale: float = float(s["scale"]) * (0.6 + s_life_ratio * 0.4)
					var s_pos: Vector2 = s["pos"]
					var s_rot: float = float(s["rot"])
					if bool(s.get("is_smoke", false)):
						var s_alpha: float = s_life_ratio * 0.38
						var s_col := Color(0.35, 0.16, 0.10, s_alpha)
						_hazard_canvas.draw_set_transform(s_pos, s_rot, Vector2(s_scale, s_scale))
						_hazard_canvas.draw_texture(SMOKE_TEX, Vector2(-32.0, -32.0), s_col)
					else:
						var s_alpha: float = s_life_ratio * 0.90
						var s_col := Color(2.5, 1.3 * s_life_ratio, 0.25, s_alpha)
						_hazard_canvas.draw_set_transform(s_pos, s_rot, Vector2(s_scale, s_scale))
						_hazard_canvas.draw_texture(GLITTER_TEX, Vector2(-75.0, -75.0), s_col)
				_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				
				# C. Física de aceleración en picada por gravedad (inicio lento en órbita y caída acelerada extrema)
				var fall_ratio: float = 1.0 - pow(prog, 2.2)
				var fall_vector := Vector2(85.0, -420.0) * fall_ratio
				var meteor_pos: Vector2 = m_pos + fall_vector
				var traj_vector := Vector2(-85.0, 420.0)
				var traj_dir := traj_vector.normalized()
				var base_angle: float = traj_vector.angle() - (PI * 0.5)
				
				# D. Turbulencia atmosférica y parpadeo de llamas / squash & stretch (Opción 2)
				var t: float = float(Time.get_ticks_msec()) / 1000.0
				var angle_jitter: float = sin(t * 38.0 + float(m_pos.x * 0.06)) * 0.045
				var final_angle: float = base_angle + angle_jitter
				
				var speed_stretch: float = 1.0 + pow(prog, 2.0) * 0.40
				var flame_flicker: float = sin(t * 28.0 + float(m_pos.y * 0.06)) * 0.045
				var scale_base: float = 0.44 * (0.65 + prog * 0.50)
				var scale_x: float = scale_base * (1.0 - flame_flicker * 0.45)
				var scale_y: float = scale_base * (speed_stretch + flame_flicker)
				
				var meteor_alpha: float = clampf(prog / 0.06, 0.0, 1.0)
				var brightness: float = lerpf(0.85, 3.0, prog * prog)
				var meteor_color := Color(
					brightness,
					brightness * (0.90 + prog * 0.10),
					brightness * (0.55 + prog * 0.40),
					meteor_alpha
				)
				
				# E. Estela ardiente continua (afterimages translúcidas) (Opción 3)
				for g_idx in range(1, 4):
					var ghost_dist: float = float(g_idx) * 26.0 * (0.35 + pow(prog, 2.0) * 0.85)
					var ghost_pos: Vector2 = meteor_pos - traj_dir * ghost_dist
					var ghost_scale_x: float = scale_x * (1.0 - float(g_idx) * 0.12)
					var ghost_scale_y: float = scale_y * (1.0 - float(g_idx) * 0.08)
					var ghost_alpha: float = meteor_alpha * (0.38 / float(g_idx))
					var ghost_col := Color(
						brightness * 0.90,
						brightness * (0.45 / float(g_idx)),
						brightness * 0.08,
						ghost_alpha
					)
					_hazard_canvas.draw_set_transform(ghost_pos, final_angle, Vector2(ghost_scale_x, ghost_scale_y))
					_hazard_canvas.draw_texture(METEOR_TEX, Vector2(-64.0, -235.0), ghost_col)
				
				# F. Proyectil principal del meteoro
				_hazard_canvas.draw_set_transform(meteor_pos, final_angle, Vector2(scale_x, scale_y))
				_hazard_canvas.draw_texture(METEOR_TEX, Vector2(-64.0, -235.0), meteor_color)
				_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				
			elif m_state == "impact":
				var imp_t: float = float(m["timer"]) / 0.28
				var imp_scale: float = ((m_rad * 2.0) / 150.0) * (1.0 + (1.0 - imp_t) * 0.35)
				_hazard_canvas.draw_set_transform(m_pos, 0.0, Vector2(imp_scale, imp_scale))
				_hazard_canvas.draw_texture(RANGO_EXP_TEX, Vector2(-75.0, -75.0), Color(1.8 * imp_t, 1.2 * imp_t, 0.4 * imp_t, imp_t * 0.85))
				_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		
	# 3. Línea perimetral delimitadora (paredes invisibles, solo línea de corte)
	var closed = _current_polygon.duplicate()
	closed.append(_current_polygon[0])
	var border_col: Color = Color("11211e").lightened(0.25)
	_hazard_canvas.draw_polyline(closed, border_col, 2.0)

	# 4. Efecto de onda de bufo Explosión (usando sprite rango exp.png)
	if _explosion_buff_alpha > 0.01:
		var exp_scale: float = (_explosion_buff_radius * 2.0) / 150.0
		_hazard_canvas.draw_set_transform(_explosion_buff_pos, 0.0, Vector2(exp_scale, exp_scale))
		_hazard_canvas.draw_texture(RANGO_EXP_TEX, Vector2(-75.0, -75.0), Color(1.0, 0.65, 0.15, _explosion_buff_alpha))
		_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. Efecto visual de bufo Time Stop en la arena
	if time_stop_timer > 0.0 and not _current_polygon.is_empty():
		var pulse = (sin(Time.get_ticks_msec() * 0.008) + 1.0) * 0.5
		_hazard_canvas.draw_colored_polygon(_current_polygon, Color(0.4, 0.15, 0.85, 0.12 + pulse * 0.08))
		_hazard_canvas.draw_polyline(closed, Color(0.75, 0.35, 1.0, 0.45 + pulse * 0.35), 6.0)

	# 6. Partículas de humo gris desprendiéndose del jugador al pisar lava
	if not _lava_smoke_particles.is_empty():
		for smk in _lava_smoke_particles:
			var s_life_ratio: float = clampf(float(smk["life"]) / float(smk["max_life"]), 0.0, 1.0)
			var s_scale: float = float(smk["scale"]) * (0.55 + (1.0 - s_life_ratio) * 0.65)
			var s_pos: Vector2 = smk["pos"]
			var s_rot: float = float(smk["rot"])
			var s_alpha: float = s_life_ratio * float(smk.get("alpha", 0.65))
			var s_col := Color(0.55, 0.55, 0.58, s_alpha)
			_hazard_canvas.draw_set_transform(s_pos, s_rot, Vector2(s_scale, s_scale))
			_hazard_canvas.draw_texture(SMOKE_TEX, Vector2(-32.0, -32.0), s_col)
		_hazard_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _update_floor_canvas() -> void:
	_ensure_room_layers()
	if _floor_canvas and is_instance_valid(_floor_canvas):
		_floor_canvas.queue_redraw()
	if _ao_canvas and is_instance_valid(_ao_canvas):
		_ao_canvas.queue_redraw()
	_queue_hazards_redraw()

func _ready() -> void:
	add_to_group("combat_room")
	GameSettings.performance_mode_changed.connect(_update_baked_floor)

func _reset_player_burn_color() -> void:
	if not is_inside_tree():
		return
	var p = get_tree().get_first_node_in_group("player") as Player
	if p and is_instance_valid(p) and p.sprite and p.invulnerable_timer <= 0.0:
		p.sprite.modulate = Color.WHITE

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_reset_player_burn_color()

func setup_room(level_num: int, p_is_hard_mode: bool = false, p_forced_hazard: HazardType = HazardType.NONE) -> void:
	room_number = level_num
	is_hard_mode = p_is_hard_mode
	_active_miniboss_count = 0
	_spawned_miniboss_in_room = false
	_hazard_cleared = false
	_coins_dropped_in_room = 0
	_gold_fever_coins_awarded = 0
	_midas_coins_dropped_in_room = 0
	_miniboss_coins_dropped_in_room = 0
	Engine.time_scale = 1.0
	
	var p = get_tree().get_first_node_in_group("player") as Player
	if p and is_instance_valid(p):
		p.codiciosa_gold_earned_in_room = 0
	
	# Seleccionar la forma estructural según el número de sala (5 estructuras distintas)
	var shape_index = 1 if is_boss_room() else (level_num - 1) % 5 # el jefe pelea siempre en el salón octogonal
	_current_polygon = _get_shape_polygon(shape_index)
	_room_bounds = _calculate_polygon_bounds(_current_polygon)
	
	# Suelo procedural por tiles (roca sin outline, pasto y rocas de transición con color según nivel/bioma)
	var floor_seed: int = level_num * 104729 + (500 if is_hard_mode else 0)
	var grass_col: Color = ProceduralFloorGenerator.get_grass_color_for_level(level_num)
	_floor_data = ProceduralFloorGenerator.generate_floor_data(_current_polygon, _room_bounds, floor_seed, grass_col, level_num)
	_ensure_room_layers()
	_update_baked_floor(GameSettings.is_performance_mode())
	if not has_node("AmbientMotes"):
		var motes := AmbientMotes.create(self, _room_bounds.size, grass_col.lightened(0.55), 34)
		motes.position = _room_bounds.get_center()
	
	# Construir paredes perimetrales
	_build_wall_colliders(_current_polygon)
	
	# Peligro Ambiental: 28% de probabilidad de manifestarse al azar, o forzado por comando debug
	_roll_environmental_hazard(p_forced_hazard)
	if is_boss_room():
		active_hazard = HazardType.NONE
		_lava_pools.clear()
		_clear_lava_sprites()
	
	# Plataformas pisables en la arena (0 a 2 plataformas 2x2 encajadas en la cuadrícula)
	_spawn_platforms()
	
	# Redibujar bordes y elementos dinámicos
	_queue_hazards_redraw()
	
	# Spawner de enemigos
	_spawn_enemies()

func _roll_environmental_hazard(p_forced_hazard: HazardType = HazardType.NONE) -> void:
	active_hazard = HazardType.NONE
	_active_meteors.clear()
	_lava_pools.clear()
	_clear_lava_sprites()
	_lava_damage_timer = 0.0
	_player_lava_contact_time = 0.0
	_lava_smoke_particles.clear()
	_lava_smoke_spawn_timer = 0.0
	_reset_player_burn_color()
	
	if p_forced_hazard != HazardType.NONE:
		active_hazard = p_forced_hazard
		_init_hazard_state()
		return
	
	if randf() < 0.28:
		var options: Array[HazardType] = [
			HazardType.VOLCANO,
			HazardType.GOLD_FEVER,
			HazardType.TIME_INSTABILITY,
			HazardType.LAVA_FLOOR
		]
		active_hazard = options.pick_random()
		_init_hazard_state()

func _init_hazard_state() -> void:
	match active_hazard:
		HazardType.VOLCANO:
			_volcano_spawn_timer = 1.0
		HazardType.TIME_INSTABILITY:
			_time_instability_timer = 5.0
			_time_fast_phase = true
			Engine.time_scale = 1.35
			time_hazard_phase_changed.emit(_time_fast_phase)
		HazardType.LAVA_FLOOR:
			_generate_lava_pools()

func get_active_hazard_name() -> String:
	match active_hazard:
		HazardType.VOLCANO:
			return "alerta de volcán"
		HazardType.GOLD_FEVER:
			return "fiebre de oro"
		HazardType.TIME_INSTABILITY:
			return "inestabilidad temporal"
		HazardType.LAVA_FLOOR:
			return "suelo de lava"
	return ""

func get_active_hazard_color() -> Color:
	match active_hazard:
		HazardType.VOLCANO:
			return Color(1.0, 0.35, 0.2, 1.0)
		HazardType.GOLD_FEVER:
			return Color(1.0, 0.88, 0.25, 1.0)
		HazardType.TIME_INSTABILITY:
			return Color(0.45, 0.85, 1.0, 1.0)
		HazardType.LAVA_FLOOR:
			return Color(1.0, 0.55, 0.15, 1.0)
	return Color.WHITE

func is_time_fast_phase() -> bool:
	return _time_fast_phase

func _generate_lava_pools() -> void:
	_clear_lava_sprites()
	var pool_count: int = randi_range(4, 6)
	for i in range(pool_count):
		for attempt in range(40):
			var rx: float = randf_range(_room_bounds.position.x + 85.0, _room_bounds.end.x - 85.0)
			var ry: float = randf_range(_room_bounds.position.y + 85.0, _room_bounds.end.y - 160.0)
			var pt := Vector2(rx, ry)
			# Evitar la zona de entrada inicial del jugador (0, 460..560)
			if pt.distance_to(Vector2(0, 480)) < 140.0:
				continue
			if _is_point_safe_from_walls(pt, 75.0):
				var too_close := false
				for existing in _lava_pools:
					var ex_pos: Vector2 = existing["pos"]
					if pt.distance_to(ex_pos) < 130.0:
						too_close = true
						break
				if not too_close:
					_lava_pools.append({
						"pos": pt,
						"radius": randf_range(58.0, 76.0),
						"seed": randf() * 10.0,
						"rot": randf() * TAU
					})
					break
	_spawn_lava_sprites()

func _spawn_lava_sprites() -> void:
	_clear_lava_sprites()
	_ensure_room_layers()
	if not _lava_container:
		return
	var is_perf: bool = GameSettings and GameSettings.is_performance_mode()
	for pool in _lava_pools:
		var pos: Vector2 = pool["pos"]
		var rad: float = float(pool["radius"])
		var p_seed: float = float(pool.get("seed", 0.0))
		var p_rot: float = float(pool.get("rot", 0.0))
		
		var spr := Sprite2D.new()
		spr.texture = LAVA_TEX
		spr.position = pos
		spr.rotation = p_rot
		var base_scale: float = (rad * 2.0) / 128.0
		spr.scale = Vector2(base_scale, base_scale)
		
		if not is_perf:
			var mat := ShaderMaterial.new()
			mat.shader = LAVA_SHADER
			mat.set_shader_parameter("phase_offset", p_seed)
			mat.set_shader_parameter("cycle_speed", 0.22)
			mat.set_shader_parameter("max_contrast", 2.4)
			mat.set_shader_parameter("max_brightness", 1.45)
			spr.material = mat
		else:
			# Sin shader: cada charco late con un cambio suave de brillo
			spr.modulate = Color(0.95, 0.85, 0.80, 0.95)
			var pulse := spr.create_tween().set_loops()
			pulse.tween_interval(fmod(p_seed, 1.0))
			pulse.tween_property(spr, "modulate", Color(1.45, 1.10, 0.90, 1.0), 1.1).set_trans(Tween.TRANS_SINE)
			pulse.tween_property(spr, "modulate", Color(0.95, 0.85, 0.80, 0.95), 1.1).set_trans(Tween.TRANS_SINE)
			
		_lava_container.add_child(spr)

func _clear_lava_sprites() -> void:
	if _lava_container and is_instance_valid(_lava_container):
		for c in _lava_container.get_children():
			c.queue_free()

func _fade_out_lava_sprites() -> void:
	if _lava_container and is_instance_valid(_lava_container) and _lava_container.get_child_count() > 0:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_lava_container, "modulate:a", 0.0, 0.8)
		tw.tween_callback(func():
			_clear_lava_sprites()
			if is_instance_valid(_lava_container):
				_lava_container.modulate.a = 1.0
		)

func _spawn_beggar_npc() -> void:
	if not beggar_scene:
		return
	var beggar: DungeonBeggar = beggar_scene.instantiate()
	# Si la tienda también aparece en esta sala (múltiplo de 4), colocar a los NPCs en lados opuestos
	var spawn_x = -160.0 if room_number % 2 == 0 else 0.0
	beggar.position = Vector2(spawn_x, -260)
	if not _is_point_safe_from_walls(beggar.position, 60.0):
		beggar.position = _get_valid_spawn_point()
	beggar.beggar_interaction_requested.connect(func(): beggar_encountered.emit(beggar))
	current_beggar = beggar
	add_child(beggar)

func _spawn_shop_pedestal() -> void:
	if not shop_pedestal_scene:
		return
	var shop_ped: ShopPedestal = shop_pedestal_scene.instantiate()
	# Si el mendigo también aparece (múltiplo de 4), ubicar a la derecha; sino en el centro
	var spawn_x = 160.0 if room_number % 4 == 0 else 0.0
	shop_ped.position = Vector2(spawn_x, -260)
	if not _is_point_safe_from_walls(shop_ped.position, 60.0):
		shop_ped.position = _get_valid_spawn_point()
	shop_ped.shop_pedestal_triggered.connect(func(): shop_encountered.emit())
	current_shop_pedestal = shop_ped
	add_child(shop_ped)

func _is_platform_safe_from_walls(rect: Rect2, min_wall_dist: float = 90.0) -> bool:
	if _current_polygon.is_empty():
		return true
	var corners = [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
		rect.get_center()
	]
	for c in corners:
		if not Geometry2D.is_point_in_polygon(c, _current_polygon):
			return false
	
	var count = _current_polygon.size()
	for i in range(count):
		var p1 = _current_polygon[i]
		var p2 = _current_polygon[(i + 1) % count]
		for c in corners:
			var closest = Geometry2D.get_closest_point_to_segment(c, p1, p2)
			if c.distance_to(closest) < min_wall_dist:
				return false
	return true

func _get_cardinal_direction_away_from_walls(center: Vector2) -> Vector2:
	if _current_polygon.is_empty():
		return Vector2.UP
	var count = _current_polygon.size()
	var min_dist: float = INF
	var closest_wall_point: Vector2 = center
	
	for i in range(count):
		var p1 = _current_polygon[i]
		var p2 = _current_polygon[(i + 1) % count]
		var closest = Geometry2D.get_closest_point_to_segment(center, p1, p2)
		var d = center.distance_to(closest)
		if d < min_dist:
			min_dist = d
			closest_wall_point = closest
			
	var away := (center - closest_wall_point).normalized()
	if away.is_zero_approx():
		return Vector2.UP
		
	# Clamping a dirección cardinal estricta (no diagonal)
	if absf(away.x) >= absf(away.y):
		return Vector2.RIGHT if away.x >= 0.0 else Vector2.LEFT
	else:
		return Vector2.DOWN if away.y >= 0.0 else Vector2.UP

func _spawn_platforms() -> void:
	_ensure_room_layers()
	if not _platforms_container:
		return
		
	# Limpiar plataformas anteriores de la sala
	for child in _platforms_container.get_children():
		child.queue_free()
		
	var platform_scene = load("res://scripts/environment/dungeon_platform.gd")
	if not platform_scene:
		return
		
	# Aparición entre 0 a 2 plataformas por nivel
	var platform_count: int = randi_range(0, 2)
	if platform_count <= 0:
		return
		
	var tile_size: float = ProceduralFloorGenerator.TILE_SIZE
	var bounds: Rect2 = _room_bounds
	var min_x: float = floor(bounds.position.x / tile_size) * tile_size
	var max_x: float = ceil(bounds.end.x / tile_size) * tile_size
	var min_y: float = floor(bounds.position.y / tile_size) * tile_size
	var max_y: float = ceil(bounds.end.y / tile_size) * tile_size
	
	var cols: int = int(round((max_x - min_x) / tile_size))
	var rows: int = int(round((max_y - min_y) / tile_size))
	
	# Recolectar todas las celdas 2x2 válidas y seguras de la cuadrícula de tiles
	var valid_slots: Array[Rect2] = []
	for gx in range(cols - 1):
		for gy in range(rows - 1):
			var rx: float = min_x + float(gx) * tile_size
			var ry: float = min_y + float(gy) * tile_size
			var rect := Rect2(rx, ry, tile_size * 2.0, tile_size * 2.0)
			var center := rect.get_center()
			
			# Evitar cercanía de paredes (mínimo 90px de distancia desde los bordes de la plataforma)
			if not _is_platform_safe_from_walls(rect, 90.0):
				continue
				
			# Evitar zona de entrada/spawn del jugador (0, 480)
			if center.distance_to(Vector2(0, 480)) < 130.0:
				continue
				
			# Evitar zonas de pedestales de NPC (mendigo y tienda)
			if center.distance_to(Vector2(0, -260)) < 110.0 or center.distance_to(Vector2(-160, -260)) < 100.0 or center.distance_to(Vector2(160, -260)) < 100.0:
				continue
				
			valid_slots.append(rect)
			
	if valid_slots.is_empty():
		return
		
	valid_slots.shuffle()
	
	# Tipos de plataformas disponibles
	var available_types: Array[int] = [
		DungeonPlatform.PlatformType.TUBO_PAD,
		DungeonPlatform.PlatformType.MINA,
		DungeonPlatform.PlatformType.TESORO,
		DungeonPlatform.PlatformType.SLIME_PAD
	]
	
	var spawned_centers: Array[Vector2] = []
	var spawned_count: int = 0
	
	for slot in valid_slots:
		if spawned_count >= platform_count:
			break
			
		var center := slot.get_center()
		var too_close := false
		for prev_center in spawned_centers:
			if center.distance_to(prev_center) < 150.0:
				too_close = true
				break
		if too_close:
			continue
			
		# Seleccionar tipo de plataforma
		var p_type: int = available_types.pick_random()
		var push_dir := Vector2.UP
		if p_type == DungeonPlatform.PlatformType.TUBO_PAD:
			push_dir = _get_cardinal_direction_away_from_walls(center)
			
		var platform: DungeonPlatform = platform_scene.new()
		platform.position = center
		_platforms_container.add_child(platform)
		platform.setup_platform(p_type, room_number, push_dir)
		
		spawned_centers.append(center)
		spawned_count += 1

func _get_shape_polygon(shape_idx: int) -> PackedVector2Array:
	match shape_idx:
		0:
			# Forma 0: Salón Rectangular Compacto
			return PackedVector2Array([
				Vector2(-370, -650),
				Vector2(370, -650),
				Vector2(370, 650),
				Vector2(-370, 650)
			])
		1:
			# Forma 1: Salón Octogonal / Diamante Compacto
			return PackedVector2Array([
				Vector2(-200, -660),
				Vector2(200, -660),
				Vector2(400, -420),
				Vector2(400, 420),
				Vector2(200, 660),
				Vector2(-200, 660),
				Vector2(-400, 420),
				Vector2(-400, -420)
			])
		2:
			# Forma 2: Salón Cruciforme con Alcovas Laterales Compacto
			return PackedVector2Array([
				Vector2(-260, -650),
				Vector2(260, -650),
				Vector2(260, -240),
				Vector2(460, -240),
				Vector2(460, 240),
				Vector2(260, 240),
				Vector2(260, 650),
				Vector2(-260, 650),
				Vector2(-260, 240),
				Vector2(-460, 240),
				Vector2(-460, -240),
				Vector2(-260, -240)
			])
		3:
			# Forma 3: Salón en T / Sala de Trono Compacto
			return PackedVector2Array([
				Vector2(-460, -650),
				Vector2(460, -650),
				Vector2(460, 50),
				Vector2(260, 50),
				Vector2(260, 650),
				Vector2(-260, 650),
				Vector2(-260, 50),
				Vector2(-460, 50)
			])
		4:
			# Forma 4: Reloj de Arena Compacto
			return PackedVector2Array([
				Vector2(-400, -650),
				Vector2(400, -650),
				Vector2(400, -260),
				Vector2(220, 0),
				Vector2(400, 260),
				Vector2(400, 650),
				Vector2(-400, 650),
				Vector2(-400, 260),
				Vector2(-220, 0),
				Vector2(-400, -260)
			])
		_:
			return PackedVector2Array([
				Vector2(-370, -650),
				Vector2(370, -650),
				Vector2(370, 650),
				Vector2(-370, 650)
			])

func _build_wall_colliders(polygon: PackedVector2Array) -> void:
	# Limpiar colisionadores anteriores
	for child in walls_body.get_children():
		child.queue_free()
		
	if polygon.is_empty():
		return
		
	# 1. Contorno perimetral continuo con segmentos (sin huecos, sin muescas y sin colisiones cruzadas en esquinas diagonales)
	var col_poly = CollisionPolygon2D.new()
	col_poly.polygon = polygon
	col_poly.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	walls_body.add_child(col_poly)
	
	# 2. Muros exteriores de respaldo colocados estrictamente hacia AFUERA de la habitación
	# Proporcionan masa impenetrable de 60px de grosor sin recortar ni encajar colisiones dentro del salón
	var count = polygon.size()
	for i in range(count):
		var p1 = polygon[i]
		var p2 = polygon[(i + 1) % count]
		
		var edge_vec = p2 - p1
		var edge_len = edge_vec.length()
		var angle = edge_vec.angle()
		# En polígonos horarios, la normal exterior perpendicular apunta hacia afuera de la sala
		var outward_normal = Vector2(edge_vec.y, -edge_vec.x).normalized()
		
		var wall_thickness = 60.0
		var mid_outer = (p1 + p2) / 2.0 + outward_normal * (wall_thickness * 0.5)
		
		var col_shape = CollisionShape2D.new()
		var box = RectangleShape2D.new()
		box.size = Vector2(edge_len + 16.0, wall_thickness)
		col_shape.shape = box
		col_shape.position = mid_outer
		col_shape.rotation = angle
		walls_body.add_child(col_shape)

func _is_entity_out_of_bounds(local_pos: Vector2) -> bool:
	if _current_polygon.is_empty():
		return false
	if Geometry2D.is_point_in_polygon(local_pos, _current_polygon):
		return false
	# Si está ligeramente fuera del polígono, comprobar si está a menos de 35px de la pared más cercana
	# (margen físico normal de roce y apoyo contra muros perimetrales)
	var count = _current_polygon.size()
	for i in range(count):
		var p1 = _current_polygon[i]
		var p2 = _current_polygon[(i + 1) % count]
		var closest = Geometry2D.get_closest_point_to_segment(local_pos, p1, p2)
		if local_pos.distance_to(closest) < 35.0:
			return false
	return true # Traspasó el muro y está en el vacío exterior


func _calculate_polygon_bounds(polygon: PackedVector2Array) -> Rect2:
	if polygon.is_empty():
		return Rect2()
	var min_x = polygon[0].x
	var max_x = polygon[0].x
	var min_y = polygon[0].y
	var max_y = polygon[0].y
	for pt in polygon:
		min_x = min(min_x, pt.x)
		max_x = max(max_x, pt.x)
		min_y = min(min_y, pt.y)
		max_y = max(max_y, pt.y)
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)

## Sala del jefe: solo él (los esbirros que invoca no cuentan)
func _spawn_boss() -> void:
	_remaining_enemies = 1
	_active_normal_count = 0
	_active_miniboss_count = 1
	_pending_normal = 0
	_pending_minibosses = 0
	_spawned_miniboss_in_room = true
	boss = boss_scene.instantiate()
	boss.setup_boss(room_number, not is_hard_mode)
	boss.set_room_shape(_room_bounds, _current_polygon)
	boss.position = Vector2(0, -60)
	boss.died.connect(_on_enemy_defeated)
	enemies_container.call_deferred("add_child", boss)
	enemy_count_changed.emit(_remaining_enemies)
	_emit_roster_update()

func _get_elite_chance() -> float:
	if room_number < ELITE_FIRST_ROOM:
		return 0.0
	return minf(0.30, 0.10 + 0.012 * float(room_number - ELITE_FIRST_ROOM)) + (0.08 if is_hard_mode else 0.0)

func _spawn_thief() -> void:
	var thief: LadronEnemy = ladron_scene.instantiate()
	thief.position = _get_valid_spawn_point()
	thief.set_room_shape(_room_bounds, _current_polygon)
	thief.set_evolution(_extra_hp, not is_hard_mode)
	enemies_container.add_child(thief)
	SmokeBurst.create_burst(self, thief.global_position, Color(0.55, 0.62, 0.75, 0.9), 1.2, 8)

func _spawn_enemies() -> void:
	_thief_timer = -1.0
	boss = null
	if is_boss_room():
		_spawn_boss()
		return
	if room_number >= THIEF_FIRST_ROOM and randf() < THIEF_CHANCE:
		_thief_timer = randf_range(4.0, 7.0)
	# Los enemigos a enfrentar ya no se reducen cíclicamente: incrementan 1 por cada nivel (Nivel 1: 3, Nivel 2: 4, Nivel 3: 5...)
	var total_enemies: int = 3 + (room_number - 1)

	_remaining_enemies = total_enemies
	enemy_count_changed.emit(_remaining_enemies)
	
	# Escalado de vida aumentado al pasar de niveles:
	# Los enemigos ganan vida de forma progresiva cada sala
	_extra_hp = int(round(float(room_number - 1) * 0.85))
	
	# Selección del grupo de enemigos según el avance de salas
	_available_scenes.clear()
	if room_number == 1:
		_available_scenes = [shooter_scene, explosive_scene, freezer_scene, slime_scene]
	elif room_number == 2:
		_available_scenes = [shooter_scene, explosive_scene, gunner_scene, freezer_scene, bull_scene, slime_scene]
	else:
		_available_scenes = [shooter_scene, explosive_scene, gunner_scene, freezer_scene, bull_scene, mage_scene, slime_scene]
	
	# Enemigos nuevos: se van sumando para que las salas avanzadas sigan sorprendiendo
	_debut_scene = null
	_active_by_scene.clear()
	for entry in [[ESCUDERO_ROOM, escudero_scene], [CURANDERA_ROOM, curandera_scene], [GEMELO_ROOM, gemelo_scene], [TOPO_ROOM, topo_scene], [INVOCADOR_ROOM, invocador_scene]]:
		if room_number >= entry[0]:
			_available_scenes.append(entry[1])
		if room_number == entry[0]:
			_debut_scene = entry[1]
	
	_active_normal_count = 0
	_active_miniboss_count = 0
	
	# Determinar cuántos minijefes habrá en total en esta sala
	var planned_minibosses: int = 0
	if is_dangerous_level():
		# En niveles peligrosos se garantiza al menos 1 minijefe (y 2 en difícil o salas avanzadas)
		if is_hard_mode:
			planned_minibosses = 2 if (room_number >= 12 or randf() < 0.60) else 1
		else:
			planned_minibosses = 2 if (room_number >= 12 and randf() < 0.35) else 1
	elif room_number <= 6:
		# Primeros 6 niveles normales: aparición con muy baja frecuencia (máximo 1 minijefe por sala)
		# Nivel 1: 0% minijefes. Niveles 2 al 6: 8% de probabilidad.
		if room_number >= 2 and randf() < 0.08:
			planned_minibosses = 1
	else:
		# A partir del nivel 7 (después de la primera sala de descanso): ritmo estándar con mayor desafío
		if room_number % 5 == 0:
			planned_minibosses = 1
			if total_enemies >= 6 and randf() < 0.40:
				planned_minibosses = 2
		elif randf() < 0.28:
			planned_minibosses = 1
			if room_number >= 8 and total_enemies >= 7 and randf() < 0.25:
				planned_minibosses = 2
				
	planned_minibosses = clampi(planned_minibosses, 0, maxi(0, total_enemies - 1))
	var planned_normal: int = total_enemies - planned_minibosses
	
	_pending_minibosses = planned_minibosses
	_pending_normal = planned_normal
	
	# Entrada escalonada de refuerzos:
	_reinforcement_timer = REINFORCEMENT_INTERVAL
	# En nivel peligroso, el lote inicial puebla la arena con mayor intensidad (5 en normal, 7 en difícil)
	var initial_batch: int = (7 if is_hard_mode else 5) if is_dangerous_level() else BATCH_SPAWN_COUNT
	_check_and_spawn_reinforcements(false, initial_batch)

## Máximo simultáneo de los enemigos que se volverían injustos si se juntan muchos
func _get_scene_limit(scene: PackedScene) -> int:
	if scene == curandera_scene or scene == invocador_scene:
		return 2 if is_hard_mode else 1
	if scene == escudero_scene or scene == gemelo_scene or scene == topo_scene:
		return 3 if is_hard_mode else 2
	return 99

func _pick_enemy_scene(is_miniboss_flag: bool) -> PackedScene:
	if _debut_scene and not is_miniboss_flag:
		var debut: PackedScene = _debut_scene
		_debut_scene = null
		return debut
	var options: Array = _available_scenes.filter(func(sc): return _active_by_scene.get(sc, 0) < _get_scene_limit(sc))
	return options.pick_random() if not options.is_empty() else _available_scenes.pick_random()

func _track_enemy_scene(enemy: Node2D, scene: PackedScene) -> void:
	enemy.set_meta("spawn_scene", scene)
	_active_by_scene[scene] = _active_by_scene.get(scene, 0) + 1

## Añade a la sala un enemigo nacido de otro (las mitades del Gemelo) y lo suma a los que faltan
func spawn_split_enemy(enemy: CharacterBody2D, global_pos: Vector2) -> void:
	var spawn_pos: Vector2 = to_local(global_pos)
	if not _is_point_safe_from_walls(spawn_pos, 30.0):
		spawn_pos = spawn_pos.move_toward(_room_bounds.get_center(), 50.0)
	enemy.position = spawn_pos
	enemy.set_room_shape(_room_bounds, _current_polygon)
	if active_hazard == HazardType.GOLD_FEVER:
		_apply_gold_fever_to_enemy(enemy)
	enemy.died.connect(_on_enemy_defeated)
	_remaining_enemies += 1
	_active_normal_count += 1
	enemies_container.call_deferred("add_child", enemy)

func _spawn_single_enemy(animated: bool = false, is_miniboss_flag: bool = false) -> void:
	if _available_scenes.is_empty():
		return
	var scene: PackedScene = _pick_enemy_scene(is_miniboss_flag)
	var enemy: CharacterBody2D = scene.instantiate()
	_track_enemy_scene(enemy, scene)
	var spawn_pos := _get_valid_spawn_point()
	enemy.position = spawn_pos
	enemy.set_room_shape(_room_bounds, _current_polygon)
	enemy.set_evolution(_extra_hp, not is_hard_mode)
	
	if is_miniboss_flag:
		_spawned_miniboss_in_room = true
		if enemy.has_method("set_miniboss"):
			enemy.set_miniboss(true)
			
	elif randf() < _get_elite_chance():
		EliteTrait.apply_random(enemy)
			
	if active_hazard == HazardType.GOLD_FEVER:
		_apply_gold_fever_to_enemy(enemy)
			
	enemy.died.connect(_on_enemy_defeated)
	enemies_container.call_deferred("add_child", enemy)
	
	if animated:
		enemy.scale = Vector2.ZERO
		var tw := enemy.create_tween()
		tw.tween_property(enemy, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _apply_gold_fever_to_enemy(enemy: CharacterBody2D) -> void:
	# +10% más vida (al menos +1 de vida para que siempre se note en enemigos pequeños)
	if "max_health" in enemy and "current_health" in enemy:
		var old_max: int = int(enemy.get("max_health"))
		var bonus_hp: int = maxi(1, int(ceil(float(old_max) * 0.10)))
		var new_max: int = old_max + bonus_hp
		enemy.set("max_health", new_max)
		enemy.set("current_health", new_max)
		var hp_bar: ProgressBar = enemy.get_node_or_null("HPBar")
		if hp_bar:
			hp_bar.max_value = new_max
			hp_bar.value = new_max
			
	# 10% más lentos
	if "move_speed" in enemy:
		enemy.set("move_speed", float(enemy.get("move_speed")) * 0.90)
	if "charge_speed" in enemy:
		enemy.set("charge_speed", float(enemy.get("charge_speed")) * 0.90)
	if "beam_rotation_speed" in enemy:
		enemy.set("beam_rotation_speed", float(enemy.get("beam_rotation_speed")) * 0.90)
		
	# Filtro dorado y apariencia más resistente (escala robusta +12% y brillo áureo)
	enemy.modulate = Color(1.35, 1.12, 0.28, 1.0)
	if "_base_scale" in enemy:
		var bs: Vector2 = enemy.get("_base_scale")
		enemy.set("_base_scale", bs * 1.12)
	var spr: Sprite2D = enemy.get_node_or_null("Sprite2D")
	if spr:
		spr.scale *= 1.12

func _is_point_safe_from_walls(pt: Vector2, min_wall_dist: float = 65.0) -> bool:
	if _current_polygon.is_empty():
		return true
	if not Geometry2D.is_point_in_polygon(pt, _current_polygon):
		return false
	var count = _current_polygon.size()
	for i in range(count):
		var p1 = _current_polygon[i]
		var p2 = _current_polygon[(i + 1) % count]
		var closest = Geometry2D.get_closest_point_to_segment(pt, p1, p2)
		if pt.distance_to(closest) < min_wall_dist:
			return false
	return true

func _is_point_clear_of_enemies(pt: Vector2, min_dist: float = 50.0) -> bool:
	if not enemies_container:
		return true
	for enemy in enemies_container.get_children():
		if is_instance_valid(enemy) and enemy is Node2D:
			if pt.distance_to(enemy.position) < min_dist:
				return false
	return true

func _get_valid_spawn_point() -> Vector2:
	if _current_polygon.is_empty() or _room_bounds.size == Vector2.ZERO:
		return Vector2(0, -200.0)
		
	var player = get_tree().get_first_node_in_group("player") as Node2D
	var has_player: bool = player != null and is_instance_valid(player)
	var player_pos: Vector2 = to_local(player.global_position) if has_player else Vector2(0, 560.0)
	
	var min_x = _room_bounds.position.x + 65.0
	var max_x = _room_bounds.end.x - 65.0
	var min_y = _room_bounds.position.y + 65.0
	var max_y = _room_bounds.end.y - 65.0
	
	var best_candidate: Vector2 = Vector2.ZERO
	var max_player_dist_found: float = -1.0
	
	# Etapa 1: Distancia óptima al jugador (>= 320px) y margen generoso de muros (65px)
	for attempt in range(60):
		var rx = randf_range(min_x, max_x)
		var ry = randf_range(min_y, max_y)
		var pt = Vector2(rx, ry)
		if _is_point_safe_from_walls(pt, 65.0):
			var d = pt.distance_to(player_pos)
			if d > max_player_dist_found:
				max_player_dist_found = d
				best_candidate = pt
			if d >= 320.0 and _is_point_clear_of_enemies(pt, 50.0):
				return pt
				
	# Si en Etapa 1 encontramos puntos >= 320px aunque estuvieran algo cerca de otro enemigo recién nacido
	if max_player_dist_found >= 320.0:
		return best_candidate
		
	# Etapa 2: Distancia segura al jugador (>= 250px) y margen medio de muros (50px)
	for attempt in range(40):
		var rx = randf_range(min_x, max_x)
		var ry = randf_range(min_y, max_y)
		var pt = Vector2(rx, ry)
		if _is_point_safe_from_walls(pt, 50.0):
			var d = pt.distance_to(player_pos)
			if d > max_player_dist_found:
				max_player_dist_found = d
				best_candidate = pt
			if d >= 250.0:
				return pt
				
	# Etapa 3: Distancia mínima aceptable al jugador (>= 190px) y margen de muros (40px)
	for attempt in range(25):
		var rx = randf_range(min_x, max_x)
		var ry = randf_range(min_y, max_y)
		var pt = Vector2(rx, ry)
		if _is_point_safe_from_walls(pt, 40.0):
			var d = pt.distance_to(player_pos)
			if d > max_player_dist_found:
				max_player_dist_found = d
				best_candidate = pt
			if d >= 190.0:
				return pt
				
	# Si se encontró algún punto válido dentro del mapa en las etapas anteriores, usar el más alejado del jugador
	if max_player_dist_found > 0.0:
		return best_candidate
		
	# Etapa 4: Anclas estructurales fijas garantizadas dentro de la geometría de la sala
	var anchors: Array[Vector2] = [
		Vector2(0, -380),
		Vector2(0, 380),
		Vector2(-220, -200),
		Vector2(220, -200),
		Vector2(-220, 200),
		Vector2(220, 200),
		Vector2(0, -180),
		Vector2(0, 180),
		Vector2(0, 0)
	]
	
	var best_anchor: Vector2 = Vector2.ZERO
	var best_anchor_dist: float = -1.0
	for anchor in anchors:
		if _is_point_safe_from_walls(anchor, 40.0):
			var d = anchor.distance_to(player_pos)
			if d > best_anchor_dist:
				best_anchor_dist = d
				best_anchor = anchor
				
	if best_anchor_dist > 0.0:
		return best_anchor
		
	# Respaldo absoluto: centro de la sala
	return Vector2.ZERO

func _draw() -> void:
	pass

func _on_enemy_defeated(enemy: Node2D) -> void:
	enemy_defeated.emit(enemy)
	if enemy.has_meta("spawn_scene"):
		var spawn_scene: PackedScene = enemy.get_meta("spawn_scene")
		_active_by_scene[spawn_scene] = maxi(0, _active_by_scene.get(spawn_scene, 0) - 1)
	_remaining_enemies -= 1
	enemy_count_changed.emit(_remaining_enemies)
	
	if enemy.get("is_miniboss") == true:
		_active_miniboss_count = max(0, _active_miniboss_count - 1)
		total_bosses_killed_run += 1
		if total_bosses_killed_run % 7 == 0:
			_spawn_ficha_drop(enemy.global_position)
	else:
		_active_normal_count = max(0, _active_normal_count - 1)
		
	# Efecto visual: cruz roja de muerte, y explosión/humo al derrotar al enemigo
	if is_instance_valid(enemy):
		var is_mb: bool = enemy.get("is_miniboss") == true
		var enemy_px_size: float = 75.0 if is_mb else 50.0
		DeathCrossEffect.create_cross(self, enemy.global_position, enemy_px_size)
		if is_mb:
			ExplosionEffect.create_explosion(self, enemy.global_position, 1.5, false)
		else:
			var smoke_col: Color = Color(1.0, 0.96, 0.88, 0.85)
			SmokeBurst.create_burst(self, enemy.global_position, smoke_col, 0.85, 5)
		
	# Peligro Ambiental: Fiebre de Oro (+1 de oro al morir cada enemigo, limitado a 5 por sala)
	if active_hazard == HazardType.GOLD_FEVER and _gold_fever_coins_awarded < 5:
		var player = get_tree().get_first_node_in_group("player") as Player
		if player and is_instance_valid(player):
			_gold_fever_coins_awarded += 1
			player.add_gold(1)
	
	# Soltar monedas en el suelo con probabilidad rara mejorada por "Codiciosa" (o botín garantizado por Midas/Minijefe)
	_try_drop_coin(enemy)
	
	# Carta Vampiresa: los enemigos sueltan corazones de vida recogibles en el suelo al morir
	_try_drop_vampiresa_heart(enemy)
	
	# Soltar bufos recogibles (70% en minijefes, 2% en normales)
	_try_drop_buff(enemy)
	
	# Los élite siempre sueltan una moneda; el jefe, un botín grande
	if enemy.has_meta("elite"):
		_drop_reward(enemy.global_position, PickupItem.RewardType.ONE_COIN)
	if enemy == boss:
		for i in range(5):
			_drop_reward(enemy.global_position + Vector2.from_angle(TAU * float(i) / 5.0) * 60.0, PickupItem.RewardType.THREE_COINS)
		for i in range(3 if is_hard_mode else 2):
			_drop_reward(enemy.global_position + Vector2(-30.0 + 30.0 * float(i), 0.0), PickupItem.RewardType.CHIP)
	
	# Drop especial de fichas por Pacto de Oro activo (cada 6 bajas suelta 1-2 fichas no succionables)
	_try_drop_pact_chip(enemy)
	
	# Si ya no queda ningún enemigo activo en el campo y aún quedan en cola,
	# adelantar inmediatamente la siguiente oleada de 2 para no dejar la sala vacía
	if _active_normal_count == 0 and _active_miniboss_count == 0 and (_pending_minibosses > 0 or _pending_normal > 0):
		_reinforcement_timer = REINFORCEMENT_INTERVAL
		_check_and_spawn_reinforcements(true, BATCH_SPAWN_COUNT)
	else:
		_emit_roster_update()
	
	if _remaining_enemies <= 0:
		_hazard_cleared = true
		_thief_timer = -1.0
		for e in enemies_container.get_children():
			if e is LadronEnemy:
				e.on_room_cleared()
			elif e is EsbirroEnemy:
				e.vanish()
		_active_meteors.clear()
		_fade_out_lava_sprites()
		Engine.time_scale = 1.0
		_queue_hazards_redraw()
		if _time_stop_active:
			_unfreeze_all()
		_active_normal_count = 0
		_active_miniboss_count = 0
		_pending_normal = 0
		_pending_minibosses = 0
		_emit_roster_update()
		all_enemies_cleared.emit()

func _drop_reward(pos: Vector2, type: PickupItem.RewardType) -> void:
	var pickup: PickupItem = pickup_scene.instantiate()
	pickup.global_position = pos
	pickup.set_reward_type(type)
	call_deferred("add_child", pickup)

func _check_and_spawn_reinforcements(animated: bool = true, max_batch: int = BATCH_SPAWN_COUNT) -> void:
	var max_slots = get_max_active_slots()
	var occupied_slots = _active_normal_count + (_active_miniboss_count * 2)
	var available_slots = max_slots - occupied_slots
	var spawned_in_batch: int = 0
	
	while spawned_in_batch < max_batch and available_slots > 0 and (_pending_minibosses > 0 or _pending_normal > 0):
		# En modo normal, el límite simultáneo es 5 en salas estándar y 9 en salas peligrosas
		var total_active = _active_normal_count + _active_miniboss_count
		var normal_limit = DANGEROUS_ACTIVE_SLOTS_NORMAL if is_dangerous_level() else MAX_ACTIVE_SLOTS_NORMAL
		if not is_hard_mode and total_active >= normal_limit:
			break
		if _pending_minibosses > 0 and available_slots >= 2:
			_pending_minibosses -= 1
			_active_miniboss_count += 1
			available_slots -= 2
			spawned_in_batch += 1
			_spawn_single_enemy(animated, true)
		elif _pending_normal > 0 and available_slots >= 1:
			_pending_normal -= 1
			_active_normal_count += 1
			available_slots -= 1
			spawned_in_batch += 1
			_spawn_single_enemy(animated, false)
		else:
			break
			
	_emit_roster_update()

func _emit_roster_update() -> void:
	enemy_roster_updated.emit(_active_normal_count, _active_miniboss_count, _pending_normal, _pending_minibosses)

func _try_drop_coin(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or not pickup_scene:
		return
		
	var drop_pos = enemy.global_position
	
	# Si es Minijefe:
	# En Modo Difícil: suelta 3 monedas + 1 Ficha de Poker garantizada (los siguientes sueltan 2 monedas + 50% de ficha)
	# En Modo Normal: suelta 3 monedas el primero, 1 moneda los siguientes
	if enemy.get("is_miniboss") == true:
		var boss_pickup: PickupItem = pickup_scene.instantiate()
		boss_pickup.global_position = drop_pos
		if _miniboss_coins_dropped_in_room == 0:
			boss_pickup.set_reward_type(PickupItem.RewardType.THREE_COINS)
			if is_hard_mode:
				# Drop extra de ficha arcana para el minijefe en modo difícil
				var chip_pickup: PickupItem = pickup_scene.instantiate()
				chip_pickup.global_position = drop_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
				chip_pickup.set_reward_type(PickupItem.RewardType.CHIP)
				call_deferred("add_child", chip_pickup)
		else:
			if is_hard_mode:
				boss_pickup.set_reward_type(PickupItem.RewardType.TWO_COINS)
				if randf() < 0.50:
					var chip_pickup: PickupItem = pickup_scene.instantiate()
					chip_pickup.global_position = drop_pos + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
					chip_pickup.set_reward_type(PickupItem.RewardType.CHIP)
					call_deferred("add_child", chip_pickup)
			else:
				boss_pickup.set_reward_type(PickupItem.RewardType.ONE_COIN)
		_miniboss_coins_dropped_in_room += 1
		call_deferred("add_child", boss_pickup)
		return
		
	# Límite anti-inflación: más permisivo en modo difícil (hasta 7 monedas vs 4 en normal)
	var max_coins_limit = 7 if is_hard_mode else 4
	if _coins_dropped_in_room >= max_coins_limit:
		return
		
	var player = get_tree().get_first_node_in_group("player") as Player
	
	# Bufo Midas: garantiza drop mientras esté activo, con tope según dificultad
	var midas_active = (player and is_instance_valid(player) and player.midas_buff_timer > 0.0)
	if midas_active and _midas_coins_dropped_in_room >= max_coins_limit:
		midas_active = false
	
	# Probabilidad base de soltar moneda: 9% en difícil, 5% en normal
	var base_drop_chance = 0.09 if is_hard_mode else 0.05
	
	# Factor de partida larga: a partir de la sala 6, se modera el drop un 2.5% por sala (mínimo 45% de eficacia)
	var long_run_factor: float = clamp(1.0 - float(max(0, room_number - 6)) * 0.025, 0.45, 1.0)
	var total_drop_chance = base_drop_chance * long_run_factor
	
	# Rendimiento decreciente si ya cayó al menos 3 monedas en esta misma sala
	var diminishing_threshold = 3 if is_hard_mode else 2
	if _coins_dropped_in_room >= diminishing_threshold:
		total_drop_chance *= 0.55 if is_hard_mode else 0.45
	
	# En Modo Difícil: 5% de probabilidad de que cualquier enemigo común suelte una Ficha de Poker
	if is_hard_mode and randf() < 0.05:
		var chip_drop: PickupItem = pickup_scene.instantiate()
		chip_drop.global_position = drop_pos
		chip_drop.set_reward_type(PickupItem.RewardType.CHIP)
		call_deferred("add_child", chip_drop)
	
	if midas_active or randf() < total_drop_chance:
		_coins_dropped_in_room += 1
		if midas_active:
			_midas_coins_dropped_in_room += 1
			
		var pickup: PickupItem = pickup_scene.instantiate()
		pickup.global_position = drop_pos
		
		# En modo difícil: generosas recompensas con alta probabilidad de monedas dobles o triples
		if is_hard_mode:
			var roll_val = randf()
			if roll_val < 0.15:
				pickup.set_reward_type(PickupItem.RewardType.THREE_COINS)
			elif roll_val < 0.60:
				pickup.set_reward_type(PickupItem.RewardType.TWO_COINS)
			else:
				pickup.set_reward_type(PickupItem.RewardType.ONE_COIN)
		else:
			var two_coin_chance = 0.15 if room_number < 6 else 0.06
			if randf() < two_coin_chance:
				pickup.set_reward_type(PickupItem.RewardType.TWO_COINS)
			else:
				pickup.set_reward_type(PickupItem.RewardType.ONE_COIN)
		call_deferred("add_child", pickup)

func _try_drop_vampiresa_heart(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or not pickup_scene:
		return
	var player = get_tree().get_first_node_in_group("player") as Player
	if not player or not is_instance_valid(player):
		return
	# Si el jugador tiene la carta Vampiresa, cada baja tiene probabilidad de soltar un corazón recogible
	if player.vampiresa_chance > 0.0 and randf() < player.vampiresa_chance:
		var heart_pickup: PickupItem = pickup_scene.instantiate()
		var offset = Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		heart_pickup.global_position = enemy.global_position + offset
		heart_pickup.set_reward_type(PickupItem.RewardType.GREEN_HEART)
		call_deferred("add_child", heart_pickup)

func _try_drop_buff(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or not buff_pickup_scene:
		return
		
	var is_mini = (enemy.get("is_miniboss") == true)
	# Normales: extremadamente raro (2%). Minijefes: casi comunes (70%).
	var buff_chance = 0.70 if is_mini else 0.02
	
	if randf() < buff_chance:
		var buff: BuffPickup = buff_pickup_scene.instantiate()
		var offset = Vector2(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))
		buff.global_position = enemy.global_position + offset
		
		# Selección aleatoria de los 6 tipos de bufos disponibles
		var buff_options = [
			BuffPickup.BuffType.VIDA,
			BuffPickup.BuffType.ESCUDO,
			BuffPickup.BuffType.EXPLOSION,
			BuffPickup.BuffType.MIDAS,
			BuffPickup.BuffType.ACELERON,
			BuffPickup.BuffType.TIME_STOP
		]
		buff.set_buff_type(buff_options.pick_random())
		call_deferred("add_child", buff)

func _spawn_ficha_drop(pos: Vector2) -> void:
	if not buff_pickup_scene:
		return
	var ficha_drop: BuffPickup = buff_pickup_scene.instantiate()
	ficha_drop.global_position = pos + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
	ficha_drop.set_buff_type(BuffPickup.BuffType.FICHA)
	call_deferred("add_child", ficha_drop)

func _try_drop_pact_chip(enemy: Node2D) -> void:
	if not is_instance_valid(enemy) or not pickup_scene:
		return
	var player = get_tree().get_first_node_in_group("player") as Player
	if not player or not is_instance_valid(player) or not player.is_pact_active:
		return
	player.pact_kills_count += 1
	
	# El pacto de oro da fichas cada 7 enemigos eliminados
	if player.pact_kills_count >= 7:
		player.pact_kills_count = 0
		# En los primeros 6 niveles solo sueltan 1 ficha; a partir del nivel 7 sueltan entre 2 y 3 fichas
		var drop_count: int = 1 if room_number <= 6 else randi_range(2, 3)
		for i in range(drop_count):
			var chip: PickupItem = pickup_scene.instantiate()
			var offset = Vector2((float(i) - float(drop_count - 1) * 0.5) * 24.0, randf_range(-8.0, 8.0))
			chip.global_position = enemy.global_position + offset
			chip.can_vacuum = false
			chip.set_reward_type(PickupItem.RewardType.PACT_CHIP)
			call_deferred("add_child", chip)

func activate_time_stop(duration: float = 4.0) -> void:
	time_stop_timer = max(time_stop_timer, duration)
	_time_stop_active = true
	_freeze_all()
	_queue_hazards_redraw()
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("activate_time_stop"):
		player.activate_time_stop(duration)

func _freeze_all() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.set_physics_process(false)
			enemy.set_process(false)
	for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(proj):
			proj.set_physics_process(false)
			proj.set_process(false)

func _unfreeze_all() -> void:
	_time_stop_active = false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.set_physics_process(true)
			enemy.set_process(true)
	for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(proj):
			proj.set_physics_process(true)
			proj.set_process(true)

func trigger_explosion_buff(origin: Vector2) -> void:
	_explosion_buff_pos = to_local(origin)
	_explosion_buff_radius = 20.0
	_explosion_buff_alpha = 1.0
	ExplosionEffect.create_explosion(self, origin, 2.0, false)
	
	var tw := create_tween()
	tw.parallel().tween_property(self, "_explosion_buff_radius", 1400.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_explosion_buff_alpha", 0.0, 0.55)
	
	# Onda expansiva causa 10% de daño a todos los enemigos vivos
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.has_method("take_damage"):
			var max_hp = enemy.get("max_health") if "max_health" in enemy else 10
			var dmg = max(1, int(ceil(float(max_hp) * 0.10)))
			enemy.take_damage(dmg)

func on_player_revived() -> void:
	_active_meteors.clear()
	_lava_damage_timer = 4.0
	_queue_hazards_redraw()

func _physics_process(delta: float) -> void:
	# Redibujar efecto de onda de choque de explosión si está activo
	if _explosion_buff_alpha > 0.001:
		_queue_hazards_redraw()

	# Gestión del efecto Time Stop
	if time_stop_timer > 0.0:
		time_stop_timer -= delta
		_freeze_all()
		_queue_hazards_redraw()
		if time_stop_timer <= 0.0:
			_unfreeze_all()
			_queue_hazards_redraw()
	elif _time_stop_active:
		_unfreeze_all()
		_queue_hazards_redraw()

	# Oleadas de refuerzos: entran escalonadamente sin saturar la pantalla
	if not _hazard_cleared and _remaining_enemies > 0 and time_stop_timer <= 0.0:
		if _pending_minibosses > 0 or _pending_normal > 0:
			var max_slots = get_max_active_slots()
			var occupied_slots = _active_normal_count + (_active_miniboss_count * 2)
			var total_active = _active_normal_count + _active_miniboss_count
			var normal_limit = DANGEROUS_ACTIVE_SLOTS_NORMAL if is_dangerous_level() else MAX_ACTIVE_SLOTS_NORMAL
			var can_spawn = (occupied_slots < max_slots) and (is_hard_mode or total_active < normal_limit)
			if can_spawn:
				_reinforcement_timer -= delta
				if _reinforcement_timer <= 0.0:
					_reinforcement_timer = REINFORCEMENT_INTERVAL
					var batch_to_spawn = (3 if is_dangerous_level() else BATCH_SPAWN_COUNT)
					_check_and_spawn_reinforcements(true, batch_to_spawn)

	if _thief_timer > 0.0 and not _hazard_cleared and time_stop_timer <= 0.0:
		_thief_timer -= delta
		if _thief_timer <= 0.0 and _remaining_enemies >= 2:
			_spawn_thief()

	if _current_polygon.is_empty():
		return
		
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if not _hazard_cleared and active_hazard != HazardType.NONE:
		_update_environmental_hazards(delta, player)
		
	# 1. Comprobar enemigos fuera de la habitación y Y-Sort dinámico con el Jugador
	var p_y: float = player.global_position.y if (player and is_instance_valid(player)) else 0.0
	for enemy in enemies_container.get_children():
		if not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
			
		# Y-Sort: Si el enemigo está más abajo que el jugador en Y se dibuja al frente (z=3), si está más arriba se dibuja detrás (z=2)
		if player and is_instance_valid(player):
			enemy.z_as_relative = false
			enemy.z_index = 3 if enemy.global_position.y > p_y else 2
			
		if enemy is CharacterBody2D:
			var local_pos: Vector2 = to_local(enemy.global_position)
			if _is_entity_out_of_bounds(local_pos):
				_teleport_entity_back(enemy, false)
			
	# 2. Comprobar jugador fuera de la habitación
	if player and is_instance_valid(player):
		var player_local: Vector2 = to_local(player.global_position)
		if _is_entity_out_of_bounds(player_local):
			_teleport_entity_back(player, true)

func _update_environmental_hazards(delta: float, player: Node2D) -> void:
	match active_hazard:
		HazardType.VOLCANO:
			_volcano_spawn_timer -= delta
			if _volcano_spawn_timer <= 0.0:
				_volcano_spawn_timer = 1.0
				_spawn_volcano_meteor()
				
			var idx: int = _active_meteors.size() - 1
			while idx >= 0:
				var m: Dictionary = _active_meteors[idx]
				var m_timer: float = float(m["timer"]) - delta
				m["timer"] = m_timer
				var m_state: String = m["state"]
				var m_pos: Vector2 = m["pos"]
				var m_rad: float = float(m["radius"])
				
				# Actualización de rescoldos y humo desprendiéndose (Opción 4)
				if m_state == "warning":
					var prog: float = clampf(1.0 - (m_timer / 1.0), 0.0, 1.0)
					if not m.has("sparks"):
						m["sparks"] = []
					var sparks: Array = m["sparks"]
					
					if prog > 0.04 and prog < 0.98 and sparks.size() < 14:
						var fall_ratio: float = 1.0 - pow(prog, 2.2)
						var fall_vector := Vector2(85.0, -420.0) * fall_ratio
						var cur_pos := m_pos + fall_vector
						var traj_dir := Vector2(-85.0, 420.0).normalized()
						
						var spawn_cnt: int = 1 if randf() < 0.60 else 2
						for _s in range(spawn_cnt):
							var tail_dist: float = randf_range(40.0, 95.0)
							var lateral: Vector2 = Vector2(-traj_dir.y, traj_dir.x) * randf_range(-14.0, 14.0)
							var s_pos: Vector2 = cur_pos - traj_dir * tail_dist + lateral
							var s_vel: Vector2 = -traj_dir * randf_range(30.0, 75.0) + lateral * randf_range(1.5, 3.5)
							var is_smoke: bool = randf() < 0.35
							sparks.append({
								"pos": s_pos,
								"vel": s_vel,
								"life": randf_range(0.20, 0.40),
								"max_life": 0.35,
								"rot": randf() * TAU,
								"rot_speed": randf_range(-5.0, 5.0),
								"scale": randf_range(0.12, 0.20) if not is_smoke else randf_range(0.22, 0.42),
								"is_smoke": is_smoke
							})
							
					var s_idx: int = sparks.size() - 1
					while s_idx >= 0:
						var s: Dictionary = sparks[s_idx]
						var s_life: float = float(s["life"]) - delta
						s["life"] = s_life
						if s_life <= 0.0:
							sparks.remove_at(s_idx)
						else:
							s["pos"] = Vector2(s["pos"]) + Vector2(s["vel"]) * delta
							s["rot"] = float(s["rot"]) + float(s["rot_speed"]) * delta
						s_idx -= 1
				
				if m_state == "warning" and m_timer <= 0.0:
					# Impacto del meteoro tras 1 seg de advertencia
					m["state"] = "impact"
					m["timer"] = 0.28
					ExplosionEffect.create_explosion(self, m_pos, 1.35, false)
					if SoundManager:
						SoundManager.play_meteor()
					if player and is_instance_valid(player):
						var p_local: Vector2 = to_local(player.global_position)
						if p_local.distance_to(m_pos) <= m_rad:
							if player.has_method("take_damage"):
								player.take_damage(1, self)
						elif player.has_method("apply_screen_shake"):
							player.apply_screen_shake(2.5, 0.14)
				elif m_state == "impact" and m_timer <= 0.0:
					_active_meteors.remove_at(idx)
				idx -= 1
			_queue_hazards_redraw()
			
		HazardType.TIME_INSTABILITY:
			# Usamos tiempo real (sin escalar) para que cada fase dure exactamente 5 segundos reales
			var current_scale: float = Engine.time_scale if Engine.time_scale > 0.0 else 1.0
			var unscaled_delta: float = delta / current_scale
			_time_instability_timer -= unscaled_delta
			if _time_instability_timer <= 0.0:
				_time_instability_timer = 5.0
				_time_fast_phase = not _time_fast_phase
				Engine.time_scale = 1.35 if _time_fast_phase else 0.65
				time_hazard_phase_changed.emit(_time_fast_phase)
				
		HazardType.LAVA_FLOOR:
			var is_on_lava: bool = false
			if player and is_instance_valid(player) and not player.is_dead:
				var p_local: Vector2 = to_local(player.global_position)
				for pool in _lava_pools:
					var pos: Vector2 = pool["pos"]
					var rad: float = float(pool["radius"])
					if p_local.distance_to(pos) <= rad:
						is_on_lava = true
						break
			
			if is_on_lava:
				_player_lava_contact_time += delta
				var heat: float = clampf(_player_lava_contact_time / LAVA_BURN_INTERVAL, 0.0, 1.0)
				
				# El jugador se enrojece progresivamente mientras está en contacto con la lava
				if player.sprite and player.invulnerable_timer <= 0.0:
					var r_val: float = lerpf(1.0, 2.7, heat)
					var gb_val: float = lerpf(1.0, 0.22, heat)
					player.sprite.modulate = Color(r_val, gb_val, gb_val, 1.0)
				
				# Expulsa partículas de humo grises continuamente mientras toca la lava
				_lava_smoke_spawn_timer -= delta
				if _lava_smoke_spawn_timer <= 0.0:
					_lava_smoke_spawn_timer = 0.055
					var p_local_pos: Vector2 = to_local(player.global_position)
					var foot_pos: Vector2 = p_local_pos + Vector2(randf_range(-10.0, 10.0), randf_range(6.0, 14.0))
					var smoke_life: float = randf_range(0.45, 0.65)
					_lava_smoke_particles.append({
						"pos": foot_pos,
						"vel": Vector2(randf_range(-15.0, 15.0), -randf_range(35.0, 70.0)),
						"rot": randf() * TAU,
						"rot_speed": randf_range(-3.0, 3.0),
						"scale": randf_range(0.25, 0.45),
						"alpha": randf_range(0.55, 0.75),
						"life": smoke_life,
						"max_life": smoke_life
					})
				
				# Tras 0.5s continuos sobre la lava, recibe daño y reinicia el ciclo de enrojecimiento
				if _player_lava_contact_time >= LAVA_BURN_INTERVAL:
					_player_lava_contact_time = 0.0
					if player.has_method("take_damage"):
						player.take_damage(1, self)
			else:
				# Si se deja de tocar la lava, se enfría y el jugador regresa a su color suavemente
				if _player_lava_contact_time > 0.0:
					_player_lava_contact_time = maxf(0.0, _player_lava_contact_time - delta * 3.0)
				if player and is_instance_valid(player) and player.sprite and player.invulnerable_timer <= 0.0:
					player.sprite.modulate = player.sprite.modulate.lerp(Color.WHITE, clampf(delta * 7.0, 0.0, 1.0))
			
			# Actualizar físicas y desvanecimiento de las partículas de humo
			if not _lava_smoke_particles.is_empty():
				var smk_idx: int = _lava_smoke_particles.size() - 1
				while smk_idx >= 0:
					var smk: Dictionary = _lava_smoke_particles[smk_idx]
					var smk_life: float = float(smk["life"]) - delta
					smk["life"] = smk_life
					if smk_life <= 0.0:
						_lava_smoke_particles.remove_at(smk_idx)
					else:
						smk["pos"] = Vector2(smk["pos"]) + Vector2(smk["vel"]) * delta
						smk["vel"] = Vector2(smk["vel"]) + Vector2(0.0, -12.0) * delta
						smk["rot"] = float(smk["rot"]) + float(smk["rot_speed"]) * delta
					smk_idx -= 1
				_queue_hazards_redraw()

func _spawn_volcano_meteor() -> void:
	for attempt in range(30):
		var rx: float = randf_range(_room_bounds.position.x + 75.0, _room_bounds.end.x - 75.0)
		var ry: float = randf_range(_room_bounds.position.y + 75.0, _room_bounds.end.y - 75.0)
		var pt := Vector2(rx, ry)
		if _is_point_safe_from_walls(pt, 60.0):
			_active_meteors.append({
				"pos": pt,
				"radius": 68.0,
				"timer": 1.0,
				"state": "warning",
				"sparks": []
			})
			return

func _teleport_entity_back(entity: Node2D, is_player: bool) -> void:
	var safe_local: Vector2
	if is_player:
		safe_local = Vector2(0, min(120.0, _room_bounds.end.y - 120.0))
		if not _is_point_safe_from_walls(safe_local, 70.0):
			safe_local = _get_valid_spawn_point()
	else:
		safe_local = _get_valid_spawn_point()
		
	entity.global_position = to_global(safe_local)
	if "velocity" in entity:
		entity.velocity = Vector2.ZERO
		
	# Pequeño flash visual de reubicación
	var tween = create_tween()
	tween.tween_property(entity, "modulate:a", 0.3, 0.08)
	tween.tween_property(entity, "modulate:a", 1.0, 0.12)

## Comando Debug: Genera un enemigo al azar cerca de la posición del jugador
func debug_spawn_enemy_near(local_target_pos: Vector2) -> void:
	if _available_scenes.is_empty():
		_available_scenes = [shooter_scene, explosive_scene, gunner_scene, freezer_scene, bull_scene, mage_scene, slime_scene, escudero_scene, curandera_scene, gemelo_scene, topo_scene, invocador_scene]
	var scene: PackedScene = _available_scenes.pick_random()
	var enemy: CharacterBody2D = scene.instantiate()
	
	var spawn_pos := local_target_pos
	var found_valid := false
	for attempt in range(20):
		var angle = randf() * TAU
		var dist = randf_range(140.0, 240.0)
		var test_pos = local_target_pos + Vector2(cos(angle), sin(angle)) * dist
		if _current_polygon.is_empty() or (_is_point_safe_from_walls(test_pos, 45.0) and Geometry2D.is_point_in_polygon(test_pos, _current_polygon)):
			spawn_pos = test_pos
			found_valid = true
			break
			
	if not found_valid:
		spawn_pos = _get_valid_spawn_point()
		
	enemy.position = spawn_pos
	enemy.set_room_shape(_room_bounds, _current_polygon)
	enemy.set_evolution(_extra_hp, not is_hard_mode)
	enemy.died.connect(_on_enemy_defeated)
	enemies_container.call_deferred("add_child", enemy)
	
	_remaining_enemies += 1
	_active_normal_count += 1
	enemy_count_changed.emit(_remaining_enemies)
	_emit_roster_update()
	
	enemy.scale = Vector2.ZERO
	var tw := enemy.create_tween()
	tw.tween_property(enemy, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
