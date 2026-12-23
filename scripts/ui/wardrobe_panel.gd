extends Control
class_name WardrobePanel

## WardrobePanel
## Panel de vestuario y personalización del jugador:
## - Panel izquierdo (35% de ancho): Vista previa dinámica del personaje caminando,
##   con su mascota flotando, estela de estrellas y disparando proyectiles periódicamente.
## - Panel derecho (65% de ancho): Pestañas de equipamiento (Skin, Drone, Stela, Proyectil).
##   Las tarjetas de objetos muestran únicamente su título e icono (sin descripciones).

signal skin_selected(skin_id: String)
signal skin_equipped(skin_id: String)
signal drone_equipped(drone_id: String)
signal stela_equipped(stela_id: String)
signal projectile_equipped(proj_id: String)
signal closed

@onready var title_label: Label = $VBox/HeaderHBox/TitleVBox/Title
@onready var close_btn: Button = $VBox/HeaderHBox/CloseButton
@onready var body_box: BoxContainer = $VBox/BodyBox

# Panel izquierdo (35%)
@onready var preview_card: PanelContainer = $VBox/BodyBox/PreviewCard
@onready var preview_arena: Control = $VBox/BodyBox/PreviewCard/PreviewVBox/PreviewArena
@onready var equip_btn: Button = $VBox/BodyBox/PreviewCard/PreviewVBox/EquipButton

# Panel derecho (65%)
@onready var right_content: PanelContainer = $VBox/BodyBox/RightContent
@onready var tab_skin_btn: Button = $VBox/BodyBox/RightContent/ContentVBox/TabsHBox/TabSkinBtn
@onready var tab_drone_btn: Button = $VBox/BodyBox/RightContent/ContentVBox/TabsHBox/TabDroneBtn
@onready var tab_stela_btn: Button = $VBox/BodyBox/RightContent/ContentVBox/TabsHBox/TabStelaBtn
@onready var tab_proj_btn: Button = $VBox/BodyBox/RightContent/ContentVBox/TabsHBox/TabProjBtn
@onready var items_scroll: ScrollContainer = $VBox/BodyBox/RightContent/ContentVBox/ItemsScroll
@onready var items_grid: GridContainer = $VBox/BodyBox/RightContent/ContentVBox/ItemsScroll/ItemsGrid

# Constantes de texturas
const TEX_DRONE: Texture2D = preload("res://sprites/characters/tirador.png")
const TEX_BULL: Texture2D = preload("res://sprites/characters/toro.png")
const TEX_MAGE: Texture2D = preload("res://sprites/characters/mago.png")
const TEX_GUNNER: Texture2D = preload("res://sprites/characters/artillero.png")
const TEX_FREEZER: Texture2D = preload("res://sprites/characters/congelador.png")
const TEX_EXPLOSIVE: Texture2D = preload("res://sprites/characters/explosivo.png")
const TEX_SHADOW: Texture2D = preload("res://sprites/particles/shadow.svg")
const TEX_STAR: Texture2D = preload("res://sprites/particles/star.png")
const TEX_PROJ_BLUE: Texture2D = preload("res://sprites/ui/proyectil azul.png")
const TEX_PROJ_RED: Texture2D = preload("res://sprites/ui/proyectil rojo.png")

# Tarjetas de objetos: mismo tamaño en todas las pestañas
const CARD_SIZE: Vector2 = Vector2(168, 184)

var _save_manager: SaveManager = null
var _player: Player = null

# Estado de pestaña activa y selecciones actuales
var _active_tab: String = "skin" # "skin", "drone", "stela", "projectile"
var _selected_skin_id: String = "spr_player_00"
var _selected_drone_id: String = "drone_mini_shooter"
var _selected_stela_id: String = "stela_none"
var _selected_projectile_id: String = "proj_default"

# Elementos visuales dinámicos de la vista previa (basados en Node2D y Sprite2D a escala real de juego)
const PREVIEW_ZOOM: float = 1.85
var _preview_stage: Node2D = null
var _stage_shadow: Sprite2D = null
var _stage_drone_shadow: Sprite2D = null
var _stage_player: Sprite2D = null
var _stage_drone: Sprite2D = null
var _stage_stela_holder: Node2D = null
var _stage_stela_line: Line2D = null
var _stage_proj_holder: Node2D = null
var _preview_stela_points: Array[Vector2] = []

# Tiempos de animación de la vista previa
var _anim_time: float = 0.0
var _shoot_timer: float = 1.8
var _stela_sparkle_timer: float = 0.0
var _player_recoil: Vector2 = Vector2.ONE
var _drone_recoil: Vector2 = Vector2.ONE
var _bull_offset_x: float = 0.0

var _motion: UIMotion = null

func _ready() -> void:
	UIStyle.button(close_btn, UIStyle.DARK, 28)
	UIStyle.button(equip_btn, UIStyle.GREEN, 36)
	if close_btn:
		close_btn.pressed.connect(_on_close_pressed)
	if equip_btn:
		equip_btn.pressed.connect(_on_equip_pressed)
		
	if tab_skin_btn:
		tab_skin_btn.pressed.connect(func(): _set_active_tab("skin"))
	if tab_drone_btn:
		tab_drone_btn.pressed.connect(func(): _set_active_tab("drone"))
	if tab_stela_btn:
		tab_stela_btn.pressed.connect(func(): _set_active_tab("stela"))
	if tab_proj_btn:
		tab_proj_btn.pressed.connect(func(): _set_active_tab("projectile"))
		
	resized.connect(_on_panel_resized)
	if items_scroll:
		items_scroll.resized.connect(_on_scroll_resized)
		
	_motion = UIMotion.new()
	add_child(_motion)
	_setup_preview_arena_nodes()
	_update_responsive_layout()
	_update_tab_buttons_style()

func _setup_preview_arena_nodes() -> void:
	if not preview_arena:
		return
		
	# Limpiar elementos previos no deseados (conservando únicamente ArenaBg)
	for child in preview_arena.get_children():
		if child.name != "ArenaBg":
			child.queue_free()

	# Stage 2D que contiene los sprites con las escalas y proporciones idénticas a las del juego
	_preview_stage = Node2D.new()
	_preview_stage.name = "PreviewStage"
	_preview_stage.scale = Vector2(PREVIEW_ZOOM, PREVIEW_ZOOM)
	preview_arena.add_child(_preview_stage)

	# 1. Contenedor de estrellas / estela (detrás de todo)
	_stage_stela_holder = Node2D.new()
	_stage_stela_holder.name = "StelaHolder"
	_stage_stela_holder.z_index = 0
	_preview_stage.add_child(_stage_stela_holder)

	# 1.1 Línea de estela dorada continua (idéntica a la estela del juego pero visiblemente alargada)
	_stage_stela_line = Line2D.new()
	_stage_stela_line.name = "StelaLine"
	_stage_stela_line.z_index = 0
	_stage_stela_line.width = 16.0
	_stage_stela_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_stage_stela_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_stage_stela_line.joint_mode = Line2D.LINE_JOINT_ROUND

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	_stage_stela_line.width_curve = curve

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.90, 0.35, 0.95))
	grad.set_color(1, Color(1.0, 0.45, 0.1, 0.0))
	_stage_stela_line.gradient = grad
	_preview_stage.add_child(_stage_stela_line)

	# 2. Sombra del personaje (shadow.svg a escala de juego 0.22 x 0.23, z_index = 0)
	_stage_shadow = Sprite2D.new()
	_stage_shadow.name = "PlayerShadow"
	_stage_shadow.texture = TEX_SHADOW
	_stage_shadow.modulate = Color(1.0, 1.0, 1.0, 0.65)
	_stage_shadow.scale = Vector2(0.22, 0.23)
	_stage_shadow.position = Vector2(0.0, 38.0)
	_stage_shadow.z_index = 0
	_preview_stage.add_child(_stage_shadow)

	# 3. Sombra del drone mascota (shadow.svg mini a escala de juego 0.11 x 0.11, z_index = 0)
	_stage_drone_shadow = Sprite2D.new()
	_stage_drone_shadow.name = "DroneShadow"
	_stage_drone_shadow.texture = TEX_SHADOW
	_stage_drone_shadow.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_stage_drone_shadow.scale = Vector2(0.11, 0.11)
	_stage_drone_shadow.position = Vector2(-52.0, 38.0)
	_stage_drone_shadow.z_index = 0
	_preview_stage.add_child(_stage_drone_shadow)

	# 4. Drone / Mascota (tirador.png a escala de juego 0.24, z_index = 1 detrás del jugador)
	_stage_drone = Sprite2D.new()
	_stage_drone.name = "DronePreview"
	_stage_drone.texture = TEX_DRONE
	_stage_drone.scale = Vector2(-0.24, 0.24)
	_stage_drone.position = Vector2(-52.0, -32.0)
	_stage_drone.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage_drone.z_index = 1
	_preview_stage.add_child(_stage_drone)

	# 5. Jugador (spr_player o skin seleccionada a escala de juego 96.0/tex_width ~ 0.32, z_index = 2)
	_stage_player = Sprite2D.new()
	_stage_player.name = "PlayerPreview"
	var p_tex: Texture2D = SkinManager.get_skin_texture(_selected_skin_id)
	_stage_player.texture = p_tex
	var tex_w: float = 300.0
	if p_tex:
		tex_w = float(p_tex.get_width())
	var base_p_scale: float = 96.0 / maxf(1.0, tex_w)
	_stage_player.scale = Vector2(-base_p_scale, base_p_scale)
	_stage_player.position = Vector2.ZERO
	_stage_player.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stage_player.z_index = 2
	_preview_stage.add_child(_stage_player)

	# 6. Contenedor de proyectiles (capa superior z_index = 3)
	_stage_proj_holder = Node2D.new()
	_stage_proj_holder.name = "ProjHolder"
	_stage_proj_holder.z_index = 3
	_preview_stage.add_child(_stage_proj_holder)

func _process(delta: float) -> void:
	if not visible:
		return
		
	_anim_time += delta
	_update_dynamic_preview_animation(delta)

func _update_dynamic_preview_animation(delta: float) -> void:
	if not preview_arena or not is_instance_valid(_preview_stage):
		return
		
	var arena_size: Vector2 = preview_arena.size
	if arena_size.x <= 0.0 or arena_size.y <= 0.0:
		return

	var has_drone: bool = (_selected_drone_id != "drone_none")

	# Centrado equilibrado de la cámara en el preview arena:
	# La mascota está a x = -52.0 y el jugador a x = 0.0, punto medio en -26.0.
	# Si la mascota está activa, compensamos hacia la derecha para centrar a ambos.
	var center_offset_x: float = (26.0 * PREVIEW_ZOOM) if has_drone else 0.0
	_preview_stage.position = Vector2(arena_size.x * 0.5 + center_offset_x, arena_size.y * 0.52)
	_preview_stage.scale = Vector2(PREVIEW_ZOOM, PREVIEW_ZOOM)

	# 1. Animación de carrera rápida y dinámica del personaje (frecuencia 11.0 rad/s igual a sprint máximo)
	var walk_bob: float = sin(_anim_time * 11.0) * 4.2
	var walk_lean: float = 0.06 + sin(_anim_time * 11.0) * 0.035

	if is_instance_valid(_stage_player):
		var tex: Texture2D = _stage_player.texture
		var tex_w: float = 300.0
		if tex:
			tex_w = float(tex.get_width())
		var base_p_scale: float = 96.0 / maxf(1.0, tex_w)
		_stage_player.position = Vector2(0.0, walk_bob)
		_stage_player.rotation = walk_lean
		# Orientación hacia la derecha (-X en sprite nativo) con efecto de retroceso al disparar
		_stage_player.scale = Vector2(-base_p_scale * _player_recoil.x, base_p_scale * _player_recoil.y)

	if is_instance_valid(_stage_shadow):
		_stage_shadow.position = Vector2(0.0, 38.0)

	# 2. Animación de flotación de la mascota
	var drone_float: float = sin(_anim_time * 3.6) * 5.0
	if is_instance_valid(_stage_drone):
		_stage_drone.visible = has_drone
		if has_drone:
			var d_scale_base: float = 0.22 if (_selected_drone_id == "drone_mini_bull" or _selected_drone_id == "drone_mini_freezer" or _selected_drone_id == "drone_mini_explosive") else (0.23 if (_selected_drone_id == "drone_mini_mage" or _selected_drone_id == "drone_mini_gunner") else 0.24)
			var d_y: float = -28.0 if _selected_drone_id == "drone_mini_bull" else (-30.0 if (_selected_drone_id == "drone_mini_mage" or _selected_drone_id == "drone_mini_gunner" or _selected_drone_id == "drone_mini_freezer" or _selected_drone_id == "drone_mini_explosive") else -32.0)
			_stage_drone.position = Vector2(-52.0 + _bull_offset_x, d_y + drone_float)
			_stage_drone.scale = Vector2(-d_scale_base * _drone_recoil.x, d_scale_base * _drone_recoil.y)

	if is_instance_valid(_stage_drone_shadow):
		_stage_drone_shadow.visible = has_drone
		if has_drone:
			_stage_drone_shadow.position = Vector2(-52.0 + _bull_offset_x, 38.0)

	# 3. Estela de cinta continua (Line2D) y ráfagas de partículas estilizadas
	var has_stela: bool = (_selected_stela_id != "stela_none")
	if has_stela:
		var stela_def: Dictionary = StelaManager.get_stela_def(_selected_stela_id)
		if is_instance_valid(_stage_stela_line):
			_stage_stela_line.visible = true
			var emitter_pos := Vector2(-12.0, 24.0 + walk_bob)
			# Desplazamiento hacia atrás de los puntos existentes (avance continuo a 200 px/s)
			var conveyor_speed: float = 200.0
			for i in range(_preview_stela_points.size()):
				_preview_stela_points[i].x -= conveyor_speed * delta

			# Agregar nuevo punto en el emisor de los pies cuando se distancie
			if _preview_stela_points.is_empty() or _preview_stela_points[0].distance_to(emitter_pos) >= 7.0:
				_preview_stela_points.push_front(emitter_pos)

			# Mantener la estela ligeramente más corta (hasta 18 puntos o -140px)
			while _preview_stela_points.size() > 18 or (_preview_stela_points.size() > 0 and _preview_stela_points.back().x < -140.0):
				_preview_stela_points.pop_back()

			_stage_stela_line.clear_points()
			for pt in _preview_stela_points:
				_stage_stela_line.add_point(pt)

		if is_instance_valid(_stage_stela_holder):
			_stela_sparkle_timer += delta
			if _stela_sparkle_timer >= 0.08:
				_stela_sparkle_timer = 0.0
				_spawn_preview_stela_particle(walk_bob, stela_def)
	else:
		if is_instance_valid(_stage_stela_line):
			_stage_stela_line.visible = false
			_stage_stela_line.clear_points()
		_preview_stela_points.clear()

	# 4. Disparo periódico en la vista previa (cada 2.6 segundos)
	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_shoot_timer = 2.6
		_trigger_preview_shoot(drone_float)

func _spawn_preview_stela_particle(walk_bob: float, stela_def: Dictionary) -> void:
	if not is_instance_valid(_stage_stela_holder):
		return
	var part_tex: Texture2D = StelaManager.get_stela_texture(_selected_stela_id)
	if not part_tex:
		return
	var part := Sprite2D.new()
	part.texture = part_tex
	var base_s: float = stela_def.get("particle_scale", 0.11)
	var s_scale: float = randf_range(base_s * 0.9, base_s * 1.25)
	part.scale = Vector2(s_scale, s_scale)
	part.modulate = stela_def.get("color_particle", Color.WHITE)
	part.position = Vector2(-12.0 + randf_range(-6.0, 4.0), 22.0 + walk_bob + randf_range(-4.0, 4.0))
	_stage_stela_holder.add_child(part)

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var drift_dist: float = randf_range(70.0, 110.0)
	var target_x: float = part.position.x - drift_dist
	var target_y: float = part.position.y + randf_range(-7.0, 7.0)
	var rot: float = randf_range(-3.0, 3.0)
	var dur: float = randf_range(0.55, 0.70)
	tw.parallel().tween_property(part, "position", Vector2(target_x, target_y), dur)
	tw.parallel().tween_property(part, "rotation", rot, dur)
	tw.parallel().tween_property(part, "scale", Vector2.ZERO, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(part, "modulate:a", 0.0, dur)
	tw.tween_callback(part.queue_free)

func _trigger_preview_shoot(drone_float: float) -> void:
	if not is_instance_valid(_stage_proj_holder) or not is_instance_valid(_preview_stage):
		return

	var arena_w: float = preview_arena.size.x
	var stage_x: float = _preview_stage.position.x
	var target_stage_x: float = ((arena_w - stage_x) / PREVIEW_ZOOM) + 30.0

	# Retroceso visual del personaje
	_player_recoil = Vector2(1.22, 0.78)
	var tw_p := create_tween()
	tw_p.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_p.tween_property(self, "_player_recoil", Vector2.ONE, 0.14)

	# Determinar textura del proyectil
	var proj_tex: Texture2D = TEX_PROJ_BLUE
	if _selected_projectile_id == "proj_red":
		proj_tex = TEX_PROJ_RED

	# Proyectil del héroe (escala exacta del juego: 0.45 de player_projectile.tscn)
	var p_sprite := Sprite2D.new()
	p_sprite.texture = proj_tex
	p_sprite.scale = Vector2(0.45, 0.45)
	p_sprite.position = Vector2(22.0, -6.0)
	_stage_proj_holder.add_child(p_sprite)

	var dist_p: float = target_stage_x - p_sprite.position.x
	var dur_p: float = clampf(dist_p / 380.0, 0.28, 0.6)

	var tw_proj := create_tween()
	tw_proj.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_proj.tween_property(p_sprite, "position:x", target_stage_x, dur_p)
	tw_proj.parallel().tween_property(p_sprite, "modulate:a", 0.0, dur_p).set_delay(dur_p * 0.5)
	tw_proj.tween_callback(p_sprite.queue_free)

	# Acción de la mascota (si está equipada)
	if _selected_drone_id == "drone_mini_shooter":
		_drone_recoil = Vector2(1.28, 0.74)
		var tw_d := create_tween()
		tw_d.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_d.tween_property(self, "_drone_recoil", Vector2.ONE, 0.14)

		var d_sprite := Sprite2D.new()
		d_sprite.texture = proj_tex
		d_sprite.scale = Vector2(0.207, 0.207)
		d_sprite.position = Vector2(-36.0, -32.0 + drone_float)
		d_sprite.modulate = Color(1.0, 1.0, 1.0, 0.9)
		_stage_proj_holder.add_child(d_sprite)

		var dist_d: float = target_stage_x - d_sprite.position.x
		var dur_d: float = clampf(dist_d / 380.0, 0.28, 0.6)

		var tw_dproj := create_tween()
		tw_dproj.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_dproj.tween_property(d_sprite, "position:x", target_stage_x, dur_d)
		tw_dproj.parallel().tween_property(d_sprite, "modulate:a", 0.0, dur_d).set_delay(dur_d * 0.5)
		tw_dproj.tween_callback(d_sprite.queue_free)
	elif _selected_drone_id == "drone_mini_bull" and is_instance_valid(_stage_drone):
		var tw_bull := create_tween()
		tw_bull.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_bull.tween_property(self, "_bull_offset_x", 46.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_bull.tween_callback(func():
			if not is_instance_valid(_stage_drone) or not is_instance_valid(_stage_proj_holder):
				return
			if SoundManager:
				SoundManager.play_robot_action(false, 2)
			var lbl := Label.new()
			lbl.text = "¡Bonk!"
			lbl.position = _stage_drone.position + Vector2(-15, -20)
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.25))
			_stage_proj_holder.add_child(lbl)
			var tw_lbl := create_tween()
			tw_lbl.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_lbl.parallel().tween_property(lbl, "position:y", lbl.position.y - 14.0, 0.4)
			tw_lbl.parallel().tween_property(lbl, "modulate:a", 0.0, 0.4)
			tw_lbl.tween_callback(lbl.queue_free)
		)
		tw_bull.tween_property(self, "_bull_offset_x", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	elif _selected_drone_id == "drone_mini_mage" and is_instance_valid(_stage_drone) and is_instance_valid(_stage_proj_holder):
		if visible and SoundManager:
			SoundManager.play_laser(false)
		var laser := Line2D.new()
		laser.width = 6.0
		laser.default_color = Color(0.9, 0.35, 1.0, 0.95)
		laser.begin_cap_mode = Line2D.LINE_CAP_ROUND
		laser.end_cap_mode = Line2D.LINE_CAP_ROUND
		var start_p := _stage_drone.position + Vector2(10, -2)
		var end_p := Vector2(target_stage_x, start_p.y + randf_range(-14, 14))
		laser.add_point(start_p)
		laser.add_point(end_p)
		_stage_proj_holder.add_child(laser)

		var tw_las := create_tween()
		tw_las.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_las.tween_property(laser, "width", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_las.parallel().tween_property(laser, "modulate:a", 0.0, 0.35)
		tw_las.tween_callback(laser.queue_free)
	elif _selected_drone_id == "drone_mini_gunner" and is_instance_valid(_stage_drone) and is_instance_valid(_stage_proj_holder):
		for burst_idx in range(3):
			var delay_t: float = float(burst_idx) * 0.11
			var tw_burst := create_tween()
			tw_burst.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_burst.tween_interval(delay_t)
			tw_burst.tween_callback(func():
				if not is_instance_valid(_stage_drone) or not is_instance_valid(_stage_proj_holder):
					return
				_drone_recoil = Vector2(1.24, 0.78)
				var tw_rec := create_tween()
				tw_rec.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw_rec.tween_property(self, "_drone_recoil", Vector2.ONE, 0.09)

				var g_proj := Sprite2D.new()
				g_proj.texture = proj_tex
				g_proj.scale = Vector2(0.19, 0.19)
				g_proj.position = Vector2(-36.0, -30.0 + drone_float + randf_range(-3, 3))
				_stage_proj_holder.add_child(g_proj)

				if visible and SoundManager:
					SoundManager.play_robot_action(false, 2)

				var dist_g: float = target_stage_x - g_proj.position.x
				var dur_g: float = clampf(dist_g / 420.0, 0.24, 0.5)

				var tw_gp := create_tween()
				tw_gp.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw_gp.tween_property(g_proj, "position:x", target_stage_x, dur_g)
				tw_gp.parallel().tween_property(g_proj, "modulate:a", 0.0, dur_g).set_delay(dur_g * 0.5)
				tw_gp.tween_callback(g_proj.queue_free)
			)
	elif _selected_drone_id == "drone_mini_freezer" and is_instance_valid(_stage_drone) and is_instance_valid(_stage_proj_holder):
		var tw_fz := create_tween()
		tw_fz.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_fz.tween_property(_stage_drone, "rotation", deg_to_rad(8.0), 0.04)
		tw_fz.tween_property(_stage_drone, "rotation", deg_to_rad(-8.0), 0.04)
		tw_fz.tween_property(_stage_drone, "rotation", 0.0, 0.04)
		tw_fz.tween_callback(func():
			if not is_instance_valid(_stage_drone) or not is_instance_valid(_stage_proj_holder):
				return
			if SoundManager:
				SoundManager.play_robot_action(false, 1)
			var lbl := Label.new()
			lbl.text = "achoo"
			lbl.position = _stage_drone.position + Vector2(-15, -20)
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", Color(0.7, 0.95, 1.0))
			lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.16, 0.35))
			lbl.add_theme_constant_override("outline_size", 4)
			_stage_proj_holder.add_child(lbl)
			var tw_lbl := create_tween()
			tw_lbl.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_lbl.parallel().tween_property(lbl, "position:y", lbl.position.y - 14.0, 0.45)
			tw_lbl.parallel().tween_property(lbl, "modulate:a", 0.0, 0.45)
			tw_lbl.tween_callback(lbl.queue_free)
		)
	elif _selected_drone_id == "drone_mini_explosive" and is_instance_valid(_stage_drone) and is_instance_valid(_stage_proj_holder):
		if SoundManager:
			SoundManager.play_fuse_beep(1)
		var tw_exp := create_tween()
		tw_exp.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_exp.tween_property(_stage_drone, "modulate", Color(1.8, 0.4, 0.3), 0.08)
		tw_exp.tween_property(_stage_drone, "modulate", Color.WHITE, 0.12)
		tw_exp.tween_callback(func():
			if not is_instance_valid(_stage_drone) or not is_instance_valid(_stage_proj_holder):
				return
			if SoundManager:
				SoundManager.play_robot_action(false, 2)
			var lbl := Label.new()
			lbl.text = "¡BUM!"
			lbl.position = _stage_drone.position + Vector2(-12, -22)
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
			lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.05, 0.02))
			lbl.add_theme_constant_override("outline_size", 4)
			_stage_proj_holder.add_child(lbl)
			var tw_lbl := create_tween()
			tw_lbl.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_lbl.parallel().tween_property(lbl, "position:y", lbl.position.y - 14.0, 0.45)
			tw_lbl.parallel().tween_property(lbl, "modulate:a", 0.0, 0.45)
			tw_lbl.tween_callback(lbl.queue_free)
		)

	# Efecto de sonido suave de disparo si el panel está en pantalla
	if visible and SoundManager:
		SoundManager.play_shoot()

func _on_panel_resized() -> void:
	_update_responsive_layout()

func _on_scroll_resized() -> void:
	_update_grid_columns()

func _update_responsive_layout() -> void:
	if not is_inside_tree():
		return
		
	var cur_width: float = size.x
	if cur_width <= 0.0:
		cur_width = get_viewport_rect().size.x
		
	var is_portrait: bool = (cur_width > 0.0 and cur_width < 650.0)
	
	if body_box:
		body_box.vertical = is_portrait
	
	if is_portrait:
		if preview_card:
			preview_card.custom_minimum_size = Vector2(0, 220)
			preview_card.size_flags_stretch_ratio = 1.0
		if right_content:
			right_content.size_flags_stretch_ratio = 1.0
	else:
		if preview_card:
			preview_card.custom_minimum_size = Vector2(230, 0)
			preview_card.size_flags_stretch_ratio = 0.35
		if right_content:
			right_content.size_flags_stretch_ratio = 0.65
			
	_update_grid_columns()

func _update_grid_columns() -> void:
	if not items_grid or not items_scroll:
		return
	var scroll_w: float = items_scroll.size.x
	if scroll_w <= 0.0:
		scroll_w = items_scroll.get_rect().size.x
	if scroll_w <= 0.0:
		items_grid.columns = 3
		return
		
	var card_w: float = CARD_SIZE.x
	var gap: float = 14.0
	var cols: int = int((scroll_w - gap) / (card_w + gap))
	cols = clamp(cols, 1, 8)
	if items_grid.columns != cols:
		items_grid.columns = cols

func open_wardrobe(save_mgr: SaveManager, player_node: Player) -> void:
	_save_manager = save_mgr
	_player = player_node
	
	if _save_manager:
		_selected_skin_id = _save_manager.get_equipped_skin()
		_selected_drone_id = _save_manager.get_equipped_drone()
		_selected_stela_id = _save_manager.get_equipped_stela()
		_selected_projectile_id = _save_manager.get_equipped_projectile()
	elif _player:
		_selected_skin_id = _player.current_skin_id
		_selected_drone_id = _player.equipped_drone
		_selected_stela_id = _player.equipped_stela
		_selected_projectile_id = _player.equipped_projectile
	else:
		_selected_skin_id = "spr_player_00"
		_selected_drone_id = "drone_mini_shooter"
		_selected_stela_id = "stela_none"
		_selected_projectile_id = "proj_default"

	_refresh_ui()
	_update_responsive_layout()
	
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	UIMotion.enter($VBox/HeaderHBox, 0.0, Vector2(0, -50), 1.0)
	UIMotion.enter(preview_card, 0.05, Vector2(-120, 0), 0.95)
	UIMotion.enter(right_content, 0.10, Vector2(120, 0), 0.95)
	UIMotion.enter_all(_live_item_cards(), 0.18, 0.03, Vector2(0, 40), 0.7)
	
	if SoundManager:
		SoundManager.play_card()

func close_wardrobe() -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func():
		visible = false
		closed.emit()
	)

func _on_close_pressed() -> void:
	close_wardrobe()

func _set_active_tab(tab_name: String) -> void:
	_active_tab = tab_name
	_update_tab_buttons_style()
	_refresh_ui()
	UIMotion.enter_all(_live_item_cards(), 0.0, 0.03, Vector2(0, 40), 0.7)
	if SoundManager:
		SoundManager.play_card()

func _live_item_cards() -> Array:
	return items_grid.get_children().filter(func(c): return not c.is_queued_for_deletion())

## Solo se mueve el icono del objeto elegido.
func _animate_selected_icon() -> void:
	var selected_id: String = _get_selected_id(_active_tab)
	for card in _live_item_cards():
		var icon: Control = card.find_children("*", "TextureRect", true, false)[0]
		if card.name == "ItemCard_" + selected_id:
			_motion.loop(icon, UIMotion.Loop.BOB, 0.9)
		else:
			_motion.stop(icon)

func _update_tab_buttons_style() -> void:
	var tabs := [
		{"btn": tab_skin_btn, "id": "skin"},
		{"btn": tab_drone_btn, "id": "drone"},
		{"btn": tab_stela_btn, "id": "stela"},
		{"btn": tab_proj_btn, "id": "projectile"}
	]
	
	for t in tabs:
		var btn: Button = t["btn"]
		if not btn:
			continue
		var is_active: bool = (t["id"] == _active_tab)
		
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.border_width_bottom = 6 if is_active else 2
		
		if is_active:
			style.bg_color = Color(0.24, 0.16, 0.38, 0.98)
			style.border_color = Color(1.0, 0.85, 0.3, 1.0)
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.4))
		else:
			style.bg_color = Color(0.10, 0.09, 0.16, 0.85)
			style.border_color = Color(0.35, 0.3, 0.5, 0.5)
			btn.add_theme_color_override("font_color", Color(0.84, 0.86, 0.94))
			
		btn.add_theme_stylebox_override("normal", style)
		btn.add_theme_stylebox_override("hover", style)
		btn.add_theme_stylebox_override("pressed", style)

func _on_equip_pressed() -> void:
	match _active_tab:
		"skin":
			if not _is_item_unlocked("skin", _selected_skin_id):
				return
			if _save_manager:
				_save_manager.set_equipped_skin(_selected_skin_id)
			if _player:
				_player.set_skin(_selected_skin_id)
			skin_equipped.emit(_selected_skin_id)
		"drone":
			if not _is_item_unlocked("drone", _selected_drone_id):
				return
			if _save_manager:
				_save_manager.set_equipped_drone(_selected_drone_id)
			if _player:
				_player.set_drone(_selected_drone_id)
			drone_equipped.emit(_selected_drone_id)
		"stela":
			if not _is_item_unlocked("stela", _selected_stela_id):
				return
			if _save_manager:
				_save_manager.set_equipped_stela(_selected_stela_id)
			if _player:
				_player.set_stela(_selected_stela_id)
			stela_equipped.emit(_selected_stela_id)
		"projectile":
			if not _is_item_unlocked("projectile", _selected_projectile_id):
				return
			if _save_manager:
				_save_manager.set_equipped_projectile(_selected_projectile_id)
			if _player:
				_player.set_projectile_variant(_selected_projectile_id)
			projectile_equipped.emit(_selected_projectile_id)

	if SoundManager:
		SoundManager.play_card()
		SoundManager.vibrate_light()
		
	_refresh_ui()

func _refresh_ui() -> void:
	_populate_items_grid()
	_update_preview()
	_animate_selected_icon()

func refresh_cosmetics_state() -> void:
	if _save_manager:
		if not _is_item_unlocked("skin", _selected_skin_id):
			_selected_skin_id = _save_manager.get_equipped_skin()
		if not _is_item_unlocked("drone", _selected_drone_id):
			_selected_drone_id = _save_manager.get_equipped_drone()
		if not _is_item_unlocked("stela", _selected_stela_id):
			_selected_stela_id = _save_manager.get_equipped_stela()
		if not _is_item_unlocked("projectile", _selected_projectile_id):
			_selected_projectile_id = _save_manager.get_equipped_projectile()
	_refresh_ui()

func _get_items_for_active_tab() -> Array[Dictionary]:
	match _active_tab:
		"skin":
			var skins = SkinManager.get_all_skins()
			var list: Array[Dictionary] = []
			for s in skins:
				list.append({
					"id": s["id"],
					"name": s["name"],
					"texture": SkinManager.get_skin_texture(s["id"]),
					"category": "skin"
				})
			return list
		"drone":
			return [
				{
					"id": "drone_none",
					"name": tr("Sin Mascota"),
					"texture": null,
					"category": "drone"
				},
				{
					"id": "drone_mini_shooter",
					"name": tr("Mini Tirador"),
					"texture": TEX_DRONE,
					"category": "drone"
				},
				{
					"id": "drone_mini_bull",
					"name": tr("Mini Toro"),
					"texture": TEX_BULL,
					"category": "drone"
				},
				{
					"id": "drone_mini_mage",
					"name": tr("Mini Mago"),
					"texture": TEX_MAGE,
					"category": "drone"
				},
				{
					"id": "drone_mini_gunner",
					"name": tr("Mini Artillero"),
					"texture": TEX_GUNNER,
					"category": "drone"
				},
				{
					"id": "drone_mini_freezer",
					"name": tr("Mini Congelador"),
					"texture": TEX_FREEZER,
					"category": "drone"
				},
				{
					"id": "drone_mini_explosive",
					"name": tr("Mini Explosivo"),
					"texture": TEX_EXPLOSIVE,
					"category": "drone"
				}
			]
		"stela":
			return StelaManager.get_all_stelas()
		"projectile":
			return [
				{
					"id": "proj_default",
					"name": tr("Proyectil Clásico"),
					"texture": TEX_PROJ_BLUE,
					"category": "projectile"
				},
				{
					"id": "proj_red",
					"name": tr("Proyectil Carmesí"),
					"texture": TEX_PROJ_RED,
					"category": "projectile"
				}
			]
	return []

func _is_item_unlocked(category: String, item_id: String) -> bool:
	match category:
		"skin":
			if item_id == "spr_player_00":
				return true
			if _save_manager:
				return _save_manager.is_skin_unlocked(item_id)
			return false
		"drone":
			if item_id == "drone_none" or item_id == "drone_mini_shooter" or item_id == "drone_mini_bull" or item_id == "drone_mini_mage" or item_id == "drone_mini_gunner" or item_id == "drone_mini_freezer" or item_id == "drone_mini_explosive":
				return true
			if _save_manager:
				return _save_manager.is_drone_unlocked(item_id)
			return false
		"stela":
			if item_id == "stela_none":
				return true
			if _save_manager:
				return _save_manager.is_stela_unlocked(item_id)
			return false
		"projectile":
			if item_id == "proj_default":
				return true
			if _save_manager:
				return _save_manager.is_projectile_unlocked(item_id)
			return false
	return false

func _get_equipped_id(category: String) -> String:
	match category:
		"skin":
			if _save_manager:
				return _save_manager.get_equipped_skin()
			if _player:
				return _player.current_skin_id
			return "spr_player_00"
		"drone":
			if _save_manager:
				return _save_manager.get_equipped_drone()
			if _player:
				return _player.equipped_drone
			return "drone_mini_shooter"
		"stela":
			if _save_manager:
				return _save_manager.get_equipped_stela()
			if _player:
				return _player.equipped_stela
			return "stela_stars"
		"projectile":
			if _save_manager:
				return _save_manager.get_equipped_projectile()
			if _player:
				return _player.equipped_projectile
			return "proj_default"
	return ""

func _get_selected_id(category: String) -> String:
	match category:
		"skin": return _selected_skin_id
		"drone": return _selected_drone_id
		"stela": return _selected_stela_id
		"projectile": return _selected_projectile_id
	return ""

func _select_item(category: String, item_id: String) -> void:
	match category:
		"skin":
			_selected_skin_id = item_id
			skin_selected.emit(item_id)
		"drone":
			_selected_drone_id = item_id
		"stela":
			_selected_stela_id = item_id
		"projectile":
			_selected_projectile_id = item_id

	if SoundManager:
		SoundManager.play_card()
		
	_update_preview()
	_update_grid_selection_visuals()
	_animate_selected_icon()

func _update_preview() -> void:
	# 1. Actualizar apariencia del jugador en la arena (usando la textura de la skin seleccionada)
	if is_instance_valid(_stage_player):
		var tex: Texture2D = SkinManager.get_skin_texture(_selected_skin_id)
		_stage_player.texture = tex
		var tex_w: float = 300.0
		if tex:
			tex_w = float(tex.get_width())
		var base_p_scale: float = 96.0 / maxf(1.0, tex_w)
		_stage_player.scale = Vector2(-base_p_scale * _player_recoil.x, base_p_scale * _player_recoil.y)

	# 2. Actualizar visibilidad de la mascota y su sombra en la arena
	var has_drone: bool = (_selected_drone_id != "drone_none")
	if is_instance_valid(_stage_drone):
		_stage_drone.visible = has_drone
		if _selected_drone_id == "drone_mini_bull":
			_stage_drone.texture = TEX_BULL
			_stage_drone.scale = Vector2(-0.22, 0.22)
		elif _selected_drone_id == "drone_mini_mage":
			_stage_drone.texture = TEX_MAGE
			_stage_drone.scale = Vector2(-0.23, 0.23)
		elif _selected_drone_id == "drone_mini_gunner":
			_stage_drone.texture = TEX_GUNNER
			_stage_drone.scale = Vector2(-0.23, 0.23)
		elif _selected_drone_id == "drone_mini_freezer":
			_stage_drone.texture = TEX_FREEZER
			_stage_drone.scale = Vector2(-0.22, 0.22)
		elif _selected_drone_id == "drone_mini_explosive":
			_stage_drone.texture = TEX_EXPLOSIVE
			_stage_drone.scale = Vector2(-0.22, 0.22)
		else:
			_stage_drone.texture = TEX_DRONE
			_stage_drone.scale = Vector2(-0.24, 0.24)
	if is_instance_valid(_stage_drone_shadow):
		_stage_drone_shadow.visible = has_drone

	# 3. Actualizar visibilidad y puntos de la estela en la arena
	var has_stela: bool = (_selected_stela_id != "stela_none")
	if not has_stela:
		_preview_stela_points.clear()
		if is_instance_valid(_stage_stela_line):
			_stage_stela_line.clear_points()
			_stage_stela_line.visible = false
		if is_instance_valid(_stage_stela_holder):
			for child in _stage_stela_holder.get_children():
				child.queue_free()
	elif is_instance_valid(_stage_stela_line):
		_stage_stela_line.visible = true
		var s_def: Dictionary = StelaManager.get_stela_def(_selected_stela_id)
		var grad := Gradient.new()
		grad.set_color(0, s_def.get("color_primary", Color(1.0, 0.90, 0.35, 0.95)))
		grad.set_color(1, s_def.get("color_secondary", Color(1.0, 0.45, 0.1, 0.0)))
		_stage_stela_line.gradient = grad

	# 4. Estado del botón de equipar para el objeto seleccionado
	var cur_selected_id: String = _get_selected_id(_active_tab)
	var cur_equipped_id: String = _get_equipped_id(_active_tab)
	var is_unlocked: bool = _is_item_unlocked(_active_tab, cur_selected_id)
	var is_equipped: bool = (cur_selected_id == cur_equipped_id)

	if equip_btn:
		_motion.stop(equip_btn)
		if is_equipped:
			equip_btn.disabled = true
			equip_btn.text = tr("Equipado")
			equip_btn.add_theme_color_override("font_disabled_color", Color(0.55, 1.0, 0.68))
		elif is_unlocked:
			equip_btn.disabled = false
			equip_btn.text = tr("Equipar")
			_motion.loop(equip_btn, UIMotion.Loop.PULSE)
		else:
			equip_btn.disabled = true
			equip_btn.text = tr("Bloqueado")
			equip_btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.66, 0.76))

func _populate_items_grid() -> void:
	if not items_grid:
		return
		
	for c in items_grid.get_children():
		c.queue_free()
		
	var items: Array[Dictionary] = _get_items_for_active_tab()
	var equipped_id: String = _get_equipped_id(_active_tab)
	var selected_id: String = _get_selected_id(_active_tab)

	for item in items:
		var item_id: String = item["id"]
		var is_unlocked: bool = _is_item_unlocked(_active_tab, item_id)
		var is_equipped: bool = (item_id == equipped_id)
		var is_selected: bool = (item_id == selected_id)

		var card_btn := Button.new()
		card_btn.focus_mode = Control.FOCUS_NONE
		card_btn.name = "ItemCard_" + item_id

		# Estilo de la tarjeta
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(14)
		style.set_border_width_all(2)

		if is_selected:
			style.bg_color = Color(0.22, 0.16, 0.34, 0.98)
			style.border_color = Color(1.0, 0.84, 0.3, 1.0)
			style.set_border_width_all(3)
		elif is_equipped:
			style.bg_color = Color(0.12, 0.18, 0.14, 0.95)
			style.border_color = Color(0.4, 0.95, 0.55, 0.9)
		elif is_unlocked:
			style.bg_color = Color(0.12, 0.10, 0.20, 0.95)
			style.border_color = Color(0.65, 0.50, 0.90, 0.8)
		else:
			style.bg_color = Color(0.08, 0.08, 0.12, 0.9)
			style.border_color = Color(0.35, 0.30, 0.45, 0.5)

		card_btn.add_theme_stylebox_override("normal", style)
		card_btn.add_theme_stylebox_override("hover", style)
		card_btn.add_theme_stylebox_override("pressed", style)

		if _active_tab == "skin":
			# Pestaña Skins: SOLO la miniatura de la apariencia (sin nombre ni textos)
			card_btn.custom_minimum_size = CARD_SIZE

			var center_box := CenterContainer.new()
			center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_btn.add_child(center_box)
			center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

			var tex_rect := TextureRect.new()
			tex_rect.custom_minimum_size = Vector2(136, 136)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture = item["texture"]
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if not is_unlocked:
				tex_rect.modulate = Color(0.35, 0.35, 0.45, 0.65)
			center_box.add_child(tex_rect)
		else:
			# Otras pestañas (Drone, Stela, Proyectil): Icono y título únicamente
			card_btn.custom_minimum_size = CARD_SIZE

			var vbox := VBoxContainer.new()
			vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.alignment = BoxContainer.ALIGNMENT_CENTER
			vbox.add_theme_constant_override("separation", 6)
			card_btn.add_child(vbox)
			vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			vbox.offset_left = 6
			vbox.offset_top = 6
			vbox.offset_right = -6
			vbox.offset_bottom = -6

			var tex_rect := TextureRect.new()
			tex_rect.custom_minimum_size = Vector2(92, 92)
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture = item["texture"]
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _active_tab == "stela" and item.has("color_particle") and item["color_particle"].a > 0.1:
				if is_unlocked:
					tex_rect.modulate = item["color_particle"]
				else:
					var locked_col: Color = item["color_particle"].darkened(0.4)
					locked_col.a = 0.65
					tex_rect.modulate = locked_col
			elif not is_unlocked:
				tex_rect.modulate = Color(0.35, 0.35, 0.45, 0.7)
			vbox.add_child(tex_rect)

			var lbl_name := Label.new()
			lbl_name.text = item["name"]
			lbl_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl_name.add_theme_font_size_override("font_size", 22)
			if is_unlocked:
				lbl_name.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
			else:
				lbl_name.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
			vbox.add_child(lbl_name)

		var captured_cat: String = _active_tab
		var captured_id: String = item_id
		card_btn.pressed.connect(func(): _select_item(captured_cat, captured_id))
		items_grid.add_child(card_btn)

func _update_grid_selection_visuals() -> void:
	if not items_grid:
		return
	var equipped_id: String = _get_equipped_id(_active_tab)
	var selected_id: String = _get_selected_id(_active_tab)

	for child in items_grid.get_children():
		if child is Button:
			var item_id: String = child.name.replace("ItemCard_", "")
			var is_selected: bool = (item_id == selected_id)
			var is_equipped: bool = (item_id == equipped_id)
			var is_unlocked: bool = _is_item_unlocked(_active_tab, item_id)

			var style := StyleBoxFlat.new()
			style.set_corner_radius_all(14)
			style.set_border_width_all(2)

			if is_selected:
				style.bg_color = Color(0.22, 0.16, 0.34, 0.98)
				style.border_color = Color(1.0, 0.84, 0.3, 1.0)
				style.set_border_width_all(3)
			elif is_equipped:
				style.bg_color = Color(0.12, 0.18, 0.14, 0.95)
				style.border_color = Color(0.4, 0.95, 0.55, 0.9)
			elif is_unlocked:
				style.bg_color = Color(0.12, 0.10, 0.20, 0.95)
				style.border_color = Color(0.65, 0.50, 0.90, 0.8)
			else:
				style.bg_color = Color(0.08, 0.08, 0.12, 0.9)
				style.border_color = Color(0.35, 0.30, 0.45, 0.5)

			child.add_theme_stylebox_override("normal", style)
			child.add_theme_stylebox_override("hover", style)
			child.add_theme_stylebox_override("pressed", style)
