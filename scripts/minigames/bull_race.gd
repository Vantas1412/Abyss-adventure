extends Control
class_name BullRace

signal race_finished

enum State {
	BETTING,
	RACING,
	RESULTS
}

const SHADOW_TEXTURE: Texture2D = preload("res://sprites/particles/shadow.svg")
const TICKET_TEXTURE: Texture2D = preload("res://sprites/ui/ticket.png")
const COIN_TEXTURE: Texture2D = preload("res://sprites/ui/Coin.png")
const FICHA_TEXTURE: Texture2D = preload("res://sprites/ui/ficha.png")
const FICHA_NEGRA_TEXTURE: Texture2D = preload("res://sprites/ui/ficha_negra.png")
const CARD_BACK_TEX: Texture2D = preload("res://sprites/ui/cards/backcardcarta.png")
const SMOKE_TEXTURE: Texture2D = preload("res://sprites/particles/part_smoke.png")
const GLITTER_TEXTURE: Texture2D = preload("res://sprites/particles/glitter.png")
const STAR_TEXTURE: Texture2D = preload("res://sprites/particles/star.png")
const GRASS_RACE_TEXTURE: Texture2D = preload("res://sprites/environment/grass/grass_race.svg")
const AD_NPC_TEXTURE: Texture2D = preload("res://sprites/characters/ad_npc.png")

const BULLS_DATA: Array[Dictionary] = [
	{
		"name": "Carmesí",
		"theme_color": Color(0.95, 0.28, 0.28),
		"texture_path": "res://sprites/characters/toro_red.png",
		"badge": "1"
	},
	{
		"name": "Zafiro",
		"theme_color": Color(0.28, 0.65, 1.0),
		"texture_path": "res://sprites/characters/toro_blue.png",
		"badge": "2"
	},
	{
		"name": "Esmeralda",
		"theme_color": Color(0.32, 0.88, 0.42),
		"texture_path": "res://sprites/characters/toro_green.png",
		"badge": "3"
	},
	{
		"name": "Sombrío",
		"theme_color": Color(0.85, 0.62, 0.32),
		"texture_path": "res://sprites/characters/toro.png",
		"badge": "4"
	}
]

var current_state: State = State.BETTING
var player: Player = null
var card_manager: CardManager = null
var save_manager: SaveManager = null

var selected_bull: int = -1 # 0..3

# Simulación de Carrera
var race_duration: float = 5.0
var race_timer: float = 0.0
var finish_line_crossed: bool = false
var winner_bull_index: int = -1
var scroll_offset: float = 0.0

# Estructura de cada toro en carrera
var race_bulls: Array[Dictionary] = []

# Nodos de UI
@onready var betting_panel: Control = $BettingPanel
@onready var race_panel: Control = $RacePanel
@onready var results_panel: Control = $ResultsPanel

# Elementos del Panel de Apuesta
@onready var tickets_label: Label = $BettingPanel/Header/TicketsContainer/TicketsLabel
@onready var btn_close: Button = $BettingPanel/Header/BtnClose
@onready var bull_cards_container: HBoxContainer = $BettingPanel/Content/VBox/BullsSection/BullsHBox
@onready var btn_bet: Button = $BettingPanel/Footer/BtnBet

# Elementos del Panel de Carrera
@onready var track_surface: Control = $RacePanel/TVFrame/TrackViewport/TrackSurface
@onready var finish_line_rect: Control = $RacePanel/TVFrame/TrackViewport/TrackSurface/FinishLine
@onready var tv_info_label: Label = $RacePanel/TVFrame/TVHeader/YourHorseLabel
@onready var race_timer_label: Label = $RacePanel/TVFrame/TVHeader/TimerLabel
@onready var finish_banner: Label = $RacePanel/TVFrame/FinishBanner

# Elementos del Panel de Resultados
@onready var result_title_label: Label = $ResultsPanel/ResultCard/VBox/TitleLabel
@onready var result_desc_label: Label = $ResultsPanel/ResultCard/VBox/DescLabel
@onready var result_reward_box: HBoxContainer = $ResultsPanel/ResultCard/VBox/RewardBox
@onready var result_cards_scroll: ScrollContainer = $ResultsPanel/ResultCard/VBox/CardsScroll
@onready var result_cards_box: HBoxContainer = $ResultsPanel/ResultCard/VBox/CardsScroll/CardsHBox
@onready var btn_continue: Button = $ResultsPanel/ResultCard/VBox/BtnContinue

var _motion: UIMotion = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_motion = UIMotion.new()
	add_child(_motion)
	_setup_betting_ui()
	_setup_race_visuals()
	_update_texts()
	_update_betting_state()
	_show_panel(State.BETTING)
	UIMotion.ambience(betting_panel.get_node("Backdrop"), Color(0.6, 1.0, 0.6))
	UIMotion.ambience(results_panel.get_node("Dimmer"), Color(1.0, 0.85, 0.4))
	UIMotion.enter($BettingPanel/Header, 0.0, Vector2(0, -50), 1.0)
	UIMotion.enter($BettingPanel/Content/VBox/PrizePanel, 0.06, Vector2(0, -30), 0.8)
	UIMotion.enter_all(bull_cards_container.get_children(), 0.10, 0.07, Vector2(0, 140), 0.8)
	UIMotion.enter($BettingPanel/Footer, 0.35, Vector2(0, 60), 0.9)
	_motion.loop($BettingPanel/Header/TicketsContainer/TicketIcon, UIMotion.Loop.BOB, 0.6)
	var phase: float = 0.0
	for item in ["GoldItem", "ChipsItem", "BlackChipsItem"]:
		_motion.loop(get_node("BettingPanel/Content/VBox/PrizePanel/HBox/%s/Icon" % item), UIMotion.Loop.FLIP, 1.0, phase)
		phase += 0.5
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l):
			_update_texts()
			_update_betting_state()
		)

func _update_texts() -> void:
	($BettingPanel/Header/TitleLabel as Label).text = tr("CARRERA")
	($BettingPanel/Content/VBox/PrizePanel/HBox/PrizeHeader as Label).text = tr("PREMIO")
	($RacePanel/TVFrame/TrackViewport/TrackSurface/FinishLine/MetaLabel as Label).text = tr("META")
	btn_close.text = tr("Cerrar")
	btn_continue.text = tr("Continuar")
	for i in range(mini(BULLS_DATA.size(), bull_cards_container.get_child_count())):
		(bull_cards_container.get_child(i).get_node("VBox/NameLabel") as Label).text = tr(BULLS_DATA[i]["name"])

func setup(p_player: Player, p_card_manager: CardManager, p_save_manager: SaveManager) -> void:
	player = p_player
	card_manager = p_card_manager
	save_manager = p_save_manager
	_update_betting_state()

func _show_panel(state: State) -> void:
	current_state = state
	betting_panel.visible = (state == State.BETTING)
	race_panel.visible = (state == State.RACING)
	results_panel.visible = (state == State.RESULTS)

func _setup_betting_ui() -> void:
	UIStyle.button(btn_close, UIStyle.DARK, 28)
	UIStyle.button(btn_bet, UIStyle.GREEN, 42)
	UIStyle.button(btn_continue, UIStyle.GREEN, 36)
	if btn_close:
		btn_close.pressed.connect(_on_close_pressed)
	if btn_bet:
		btn_bet.pressed.connect(_on_bet_pressed)
	if btn_continue:
		btn_continue.pressed.connect(_on_continue_pressed)

	# Configurar botones de toros
	for i in range(BULLS_DATA.size()):
		if i < bull_cards_container.get_child_count():
			var bull_card = bull_cards_container.get_child(i) as Button
			if bull_card:
				var idx = i
				bull_card.pressed.connect(func():
					_on_bull_selected(idx)
				)

func _setup_race_visuals() -> void:
	# Asegurar recorte estricto para evitar desbordamiento fuera del televisor
	if track_surface:
		track_surface.clip_contents = true
	var track_vp = get_node_or_null("RacePanel/TVFrame/TrackViewport") as Control
	if track_vp:
		track_vp.clip_contents = true
	var tv_fr = get_node_or_null("RacePanel/TVFrame") as Control
	if tv_fr:
		tv_fr.clip_contents = true

	# Ocultar vallas y divisores estáticos si existen
	for div_name in ["LaneDivider1", "LaneDivider2", "LaneDivider3", "TopFence", "BottomFence"]:
		var d = get_node_or_null("RacePanel/TVFrame/TrackViewport/" + div_name)
		if d:
			d.visible = false

	var checkered_bar = get_node_or_null("RacePanel/TVFrame/TrackViewport/TrackSurface/FinishLine/CheckeredBar") as ColorRect
	if checkered_bar:
		checkered_bar.visible = false

	if track_surface and not track_surface.draw.is_connected(_on_track_surface_draw):
		track_surface.draw.connect(_on_track_surface_draw)

	if finish_line_rect and not finish_line_rect.draw.is_connected(_on_finish_line_draw):
		finish_line_rect.draw.connect(_on_finish_line_draw)


func _on_bull_selected(idx: int) -> void:
	selected_bull = idx
	if SoundManager:
		SoundManager.play_click()
	_update_betting_state()

func _update_betting_state() -> void:
	var t_count: int = player.tickets if player else 0
	if tickets_label:
		tickets_label.text = str(t_count)

	# Actualizar aspecto botones de toros
	for i in range(BULLS_DATA.size()):
		if i < bull_cards_container.get_child_count():
			var btn = bull_cards_container.get_child(i) as Button
			if btn:
				var is_sel = (i == selected_bull)
				btn.modulate = Color.WHITE if is_sel or selected_bull == -1 else Color(0.6, 0.6, 0.66)
				# El toro elegido trota; los demás solo respiran
				_motion.loop(btn.get_node("VBox/Sprite"), UIMotion.Loop.GALLOP if is_sel else UIMotion.Loop.BOB, 1.0 if is_sel else 0.5, float(i) * 0.7)
				var border = btn.get_node_or_null("SelectionBorder") as Control
				if border:
					border.visible = is_sel

	# El propio botón dice qué falta: ticket, toro o nada
	if btn_bet:
		var has_ticket: bool = t_count >= 1
		btn_bet.disabled = not has_ticket or selected_bull == -1
		btn_bet.icon = null if btn_bet.disabled else TICKET_TEXTURE
		if not has_ticket:
			btn_bet.text = tr("Sin tickets")
		elif selected_bull == -1:
			btn_bet.text = tr("Elige un toro")
		else:
			btn_bet.text = tr("Apostar 1")
		if btn_bet.disabled:
			_motion.stop(btn_bet)
		else:
			_motion.loop(btn_bet, UIMotion.Loop.PULSE)

func _on_close_pressed() -> void:
	if current_state != State.BETTING:
		return
	if SoundManager:
		SoundManager.play_click()
	race_finished.emit()
	queue_free()

func _on_bet_pressed() -> void:
	if current_state != State.BETTING:
		return
	if not player or player.tickets < 1 or selected_bull == -1:
		return

	# Deducir 1 ticket
	player.spend_tickets(1)
	if save_manager:
		save_manager.save_tickets(player.tickets)

	if SoundManager:
		SoundManager.play_coin()

	_start_race()

# ==============================================================================
# FASE DE CARRERA (5 SEGUNDOS)
# ==============================================================================

func _start_race() -> void:
	if race_panel:
		race_panel.modulate.a = 1.0
	if results_panel:
		results_panel.modulate.a = 1.0
	_show_panel(State.RACING)
	race_timer = 0.0
	finish_line_crossed = false
	winner_bull_index = -1
	scroll_offset = 0.0

	if finish_banner:
		finish_banner.visible = false

	if tv_info_label and selected_bull >= 0 and selected_bull < BULLS_DATA.size():
		var b_info = BULLS_DATA[selected_bull]
		tv_info_label.text = tr("Tu toro: %s") % tr(b_info["name"])
		tv_info_label.modulate = b_info["theme_color"]

	# Inicializar los 4 toros en la pista
	_init_race_bulls()

func _init_race_bulls() -> void:
	race_bulls.clear()

	# Limpiar nodos previos en la pista
	for child in track_surface.get_children():
		if child != finish_line_rect:
			child.queue_free()

	if finish_line_rect:
		finish_line_rect.position.x = 2400.0 # Fuera de vista inicial a la derecha
		finish_line_rect.visible = true

	var track_h: float = track_surface.size.y if (track_surface and track_surface.size.y > 0.0) else 320.0
	var lane_height: float = track_h / 4.0
	var bull_visual_h: float = 92.0

	for i in range(BULLS_DATA.size()):
		var b_data = BULLS_DATA[i]
		var lane_top: float = float(i) * lane_height
		var lane_y: float = lane_top + (lane_height - bull_visual_h) * 0.5

		# Contenedor raíz del toro
		var bull_root = Control.new()
		bull_root.name = "Bull_%d" % i
		bull_root.custom_minimum_size = Vector2(118, 92)
		bull_root.position = Vector2(160.0 + randf_range(-15.0, 15.0), lane_y)
		track_surface.add_child(bull_root)

		# Sombra rectangular
		var shadow := TextureRect.new()
		shadow.texture = SHADOW_TEXTURE
		shadow.custom_minimum_size = Vector2(98, 28)
		shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shadow.stretch_mode = TextureRect.STRETCH_SCALE
		shadow.position = Vector2(10, 64)
		shadow.modulate = Color(0, 0, 0, 0.45)
		bull_root.add_child(shadow)

		# Sprite del toro
		var sprite := TextureRect.new()
		if ResourceLoader.exists(b_data["texture_path"]):
			sprite.texture = load(b_data["texture_path"])
		sprite.custom_minimum_size = Vector2(118, 92)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.position = Vector2(0, 0)
		sprite.flip_h = true
		bull_root.add_child(sprite)

		# Etiqueta indicadora mejorada si es el toro del jugador
		var marker: Label = null
		if i == selected_bull:
			marker = Label.new()
			marker.text = tr("TU TORO")
			marker.add_theme_font_size_override("font_size", 24)
			marker.add_theme_color_override("font_color", Color(1.0, 0.92, 0.25))
			marker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1.0))
			marker.add_theme_constant_override("outline_size", 8)
			marker.z_index = 5
			marker.position = Vector2(12, -20)
			bull_root.add_child(marker)
			# Sombra dorada brillante distintiva
			shadow.modulate = Color(1.4, 1.15, 0.25, 0.85)

		# Guardar registro para física
		var bull_entry = {
			"index": i,
			"node": bull_root,
			"sprite": sprite,
			"shadow": shadow,
			"marker": marker,
			"base_y": lane_y,
			"x_pos": bull_root.position.x,
			"current_speed": randf_range(300.0, 360.0),
			"target_speed": randf_range(300.0, 360.0),
			"speed_timer": randf_range(0.1, 0.4),
			"bob_offset": randf() * TAU,
			"dust_timer": 0.0
		}
		race_bulls.append(bull_entry)

func _physics_process(delta: float) -> void:
	if current_state != State.RACING:
		return

	race_timer += delta
	var remaining: float = maxf(0.0, race_duration - race_timer)
	if race_timer_label:
		race_timer_label.text = "%.1f" % remaining

	# Desplazamiento global del fondo de pista a velocidad dinámica
	scroll_offset += 380.0 * delta
	track_surface.queue_redraw()
	if finish_line_rect:
		finish_line_rect.queue_redraw()

	# Calcular posición del Finish Line
	# Aparece deslizándose a la izquierda al acercarse los 5.0 segundos
	if finish_line_rect:
		var finish_start_time: float = 3.6
		if race_timer >= finish_start_time:
			var finish_progress: float = (race_timer - finish_start_time) / (race_duration - finish_start_time)
			finish_line_rect.position.x = lerpf(1280.0, 720.0, finish_progress)
		else:
			finish_line_rect.position.x = 2400.0

	# Actualizar velocidades dinámicas y posiciones de cada toro
	for b in race_bulls:
		b["speed_timer"] -= delta
		if b["speed_timer"] <= 0.0:
			# Cambiar constantemente de velocidad (fluctuación pura y azarosa)
			b["speed_timer"] = randf_range(0.25, 0.65)
			b["target_speed"] = randf_range(240.0, 430.0)

		# Suavizar transición de velocidad
		b["current_speed"] = lerpf(b["current_speed"], b["target_speed"], delta * 5.0)

		# Avance horizontal
		var relative_speed = (b["current_speed"] - 320.0) * 0.95
		b["x_pos"] += relative_speed * delta
		b["x_pos"] = clampf(b["x_pos"], 60.0, 820.0)
		b["node"].position.x = b["x_pos"]

		# Animación de galope y rebote (squash & stretch)
		var bob_t = (Time.get_ticks_msec() / 1000.0) * 14.0 + b["bob_offset"]
		var bob_val = sin(bob_t)
		b["sprite"].position.y = abs(bob_val) * -6.0
		b["sprite"].scale = Vector2(1.0 + bob_val * 0.06, 1.0 - bob_val * 0.06)

		if b["marker"]:
			b["marker"].position.y = -20.0 + sin(bob_t * 0.6) * 4.0

		# Generar partículas de polvo detrás de los cascos con textura real de humo
		b["dust_timer"] += delta
		if b["dust_timer"] >= 0.12:
			b["dust_timer"] = 0.0
			_spawn_dust_puff(b["node"].position + Vector2(16.0, 70.0))

	# Fin de la carrera a los 5.0 segundos
	if race_timer >= race_duration and not finish_line_crossed:
		finish_line_crossed = true
		_on_race_finished()

func _spawn_dust_puff(pos: Vector2) -> void:
	var puff := TextureRect.new()
	puff.texture = SMOKE_TEXTURE
	puff.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	puff.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var base_s: float = randf_range(16.0, 24.0)
	puff.size = Vector2(base_s, base_s)
	puff.pivot_offset = Vector2(base_s * 0.5, base_s * 0.5)
	puff.position = pos - (puff.size * 0.5) + Vector2(randf_range(-4, 4), randf_range(-3, 3))
	puff.rotation = randf_range(-PI, PI)
	puff.modulate = Color(0.92, 0.86, 0.74, 0.65)
	puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track_surface.add_child(puff)

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.parallel().tween_property(puff, "position:x", puff.position.x - randf_range(35.0, 60.0), 0.38)
	tw.parallel().tween_property(puff, "position:y", puff.position.y - randf_range(4.0, 10.0), 0.38)
	tw.parallel().tween_property(puff, "scale", Vector2(1.8, 1.8), 0.38)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.38)
	tw.tween_callback(puff.queue_free)

func _on_race_finished() -> void:
	# Determinar ganador: el toro con la mayor posición X acumulada
	var max_x: float = -99999.0
	winner_bull_index = 0

	for b in race_bulls:
		if b["x_pos"] > max_x:
			max_x = b["x_pos"]
			winner_bull_index = b["index"]

	# Efecto visual en la meta
	if finish_banner:
		var w_name = BULLS_DATA[winner_bull_index]["name"]
		finish_banner.text = tr("¡Gana %s!") % tr(w_name)
		finish_banner.pivot_offset = finish_banner.size * 0.5
		finish_banner.modulate = BULLS_DATA[winner_bull_index]["theme_color"]
		finish_banner.visible = true
		finish_banner.scale = Vector2(0.5, 0.5)
		var btw := create_tween()
		btw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		btw.tween_property(finish_banner, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var delay_timer := get_tree().create_timer(1.2)
	delay_timer.timeout.connect(_show_race_results)

# ==============================================================================
# FASE DE RESULTADOS
# ==============================================================================

func _show_race_results() -> void:
	if not race_panel or not results_panel:
		_activate_results_view()
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(race_panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_activate_results_view)

func _activate_results_view() -> void:
	_show_panel(State.RESULTS)
	results_panel.modulate.a = 0.0
	var in_tw := create_tween()
	in_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	in_tw.tween_property(results_panel, "modulate:a", 1.0, 0.25)

	var player_won: bool = (winner_bull_index == selected_bull)
	var win_bull_data = BULLS_DATA[winner_bull_index]

	# Limpiar recompensas previas
	for child in result_reward_box.get_children():
		child.queue_free()
	for child in result_cards_box.get_children():
		child.queue_free()

	# Quitar avatar previo de ganador si existe
	var old_winner = results_panel.get_node_or_null("ResultCard/VBox/WinnerBullDisplay")
	if old_winner:
		old_winner.queue_free()

	# Avatar del toro ganador (si ganaste, ese espacio lo usan las cartas del premio)
	result_desc_label.visible = not player_won
	if not player_won:
		var winner_display := _create_winner_bull_display(win_bull_data)
		var card_vbox = results_panel.get_node_or_null("ResultCard/VBox")
		if card_vbox:
			card_vbox.add_child(winner_display)
			card_vbox.move_child(winner_display, 2)
			_motion.loop(winner_display.get_child(0), UIMotion.Loop.GALLOP)

	if player_won:
		if SoundManager:
			SoundManager.play_victory()

		result_title_label.text = tr("¡GANASTE!")
		result_title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
		result_desc_label.text = tr("Ganó %s") % tr(win_bull_data["name"])

		_spawn_victory_confetti()
		# Otorgar todas las recompensas juntas (Oro + Fichas + Cartas)
		_award_player_prize()
	else:
		if SoundManager:
			SoundManager.play_hit()

		result_title_label.text = tr("PERDISTE")
		result_title_label.add_theme_color_override("font_color", Color(0.95, 0.35, 0.35))
		result_desc_label.text = tr("Ganó %s") % tr(win_bull_data["name"])

		# Recompensa de consolación: 30 Oro
		_award_consolation_prize()

	UIMotion.enter(results_panel.get_node("ResultCard"), 0.0, Vector2(0, 60), 0.85)
	UIMotion.enter(result_title_label, 0.12, Vector2(0, -30), 0.5)
	UIMotion.enter_all(result_reward_box.get_children(), 0.25, 0.09, Vector2(0, 40), 0.5)
	UIMotion.enter_all(result_cards_box.get_children(), 0.45, 0.10, Vector2(0, 90), 0.6)
	_motion.loop(btn_continue, UIMotion.Loop.PULSE, 0.8)

func _create_winner_bull_display(win_bull_data: Dictionary) -> Control:
	var container := HBoxContainer.new()
	container.name = "WinnerBullDisplay"
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	container.add_theme_constant_override("separation", 16)

	var bull_box := Control.new()
	bull_box.custom_minimum_size = Vector2(130, 92)

	var shadow := TextureRect.new()
	shadow.texture = SHADOW_TEXTURE
	shadow.custom_minimum_size = Vector2(104, 26)
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_SCALE
	shadow.position = Vector2(13, 70)
	shadow.modulate = Color(0, 0, 0, 0.5)
	bull_box.add_child(shadow)

	var sprite := TextureRect.new()
	if ResourceLoader.exists(win_bull_data["texture_path"]):
		sprite.texture = load(win_bull_data["texture_path"])
	sprite.custom_minimum_size = Vector2(130, 92)
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.flip_h = true
	bull_box.add_child(sprite)

	container.add_child(bull_box)
	return container

func _spawn_victory_confetti() -> void:
	if not results_panel:
		return
	var center = results_panel.size * 0.5
	for i in range(24):
		var particle := TextureRect.new()
		particle.texture = STAR_TEXTURE if (i % 2 == 0) else GLITTER_TEXTURE
		var p_size: float = randf_range(16.0, 28.0)
		# expand_mode va antes que size; al revés la estrella toma el tamaño completo de la textura
		particle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		particle.size = Vector2(p_size, p_size)
		particle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		particle.pivot_offset = Vector2(p_size * 0.5, p_size * 0.5)
		particle.position = center + Vector2(randf_range(-220.0, 220.0), randf_range(-120.0, 40.0))
		particle.rotation = randf_range(0.0, TAU)

		var colors = [Color(1.0, 0.85, 0.25), Color(0.3, 0.85, 1.0), Color(0.4, 1.0, 0.5), Color(1.0, 0.4, 0.55), Color(0.9, 0.45, 1.0)]
		particle.modulate = colors[i % colors.size()]
		particle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		results_panel.add_child(particle)

		var end_pos = particle.position + Vector2(randf_range(-150.0, 150.0), randf_range(160.0, 380.0))
		var duration = randf_range(1.2, 2.2)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.parallel().tween_property(particle, "position", end_pos, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(particle, "rotation", particle.rotation + randf_range(-PI * 3.0, PI * 3.0), duration)
		tw.parallel().tween_property(particle, "scale", Vector2(0.2, 0.2), duration)
		tw.parallel().tween_property(particle, "modulate:a", 0.0, duration).set_delay(duration * 0.5)
		tw.tween_callback(particle.queue_free)

func _on_track_surface_draw() -> void:
	if not track_surface:
		return
	var sz := track_surface.size
	if sz.x <= 0 or sz.y <= 0:
		return

	# 1. Cuatro carriles de carrera con suelo de hierba repetido horizontalmente usando grass_race.svg
	var lane_h: float = sz.y / 4.0
	var tile_size: float = lane_h
	var off_x: float = -fmod(scroll_offset, tile_size)

	for l in range(4):
		var lane_top: float = float(l) * lane_h
		var x: float = off_x
		while x < sz.x + tile_size:
			if GRASS_RACE_TEXTURE:
				track_surface.draw_texture_rect(GRASS_RACE_TEXTURE, Rect2(x, lane_top, tile_size, tile_size), false)
			x += tile_size

	# 2. Líneas divisorias de carriles con marcas discontinuas en movimiento
	var dash_len: float = 34.0
	var dash_gap: float = 24.0
	var cycle: float = dash_len + dash_gap
	var line_offset: float = -fmod(scroll_offset, cycle)
	for l in range(1, 4):
		var ly: float = float(l) * lane_h
		var lx: float = line_offset
		while lx < sz.x:
			var x1: float = maxf(0.0, lx)
			var x2: float = minf(sz.x, lx + dash_len)
			if x2 > x1:
				track_surface.draw_line(Vector2(x1, ly), Vector2(x2, ly), Color(1.0, 1.0, 1.0, 0.45), 2.5)
			lx += cycle

	# 3. Vallas de madera en bordes superior e inferior con postes pasando limpiamente
	track_surface.draw_rect(Rect2(0, 0, sz.x, 6), Color(0.85, 0.78, 0.65, 0.95), true)
	track_surface.draw_rect(Rect2(0, 0, sz.x, 6), Color(0.35, 0.25, 0.15, 0.9), false, 1.0)
	track_surface.draw_rect(Rect2(0, sz.y - 6, sz.x, 6), Color(0.85, 0.78, 0.65, 0.95), true)
	track_surface.draw_rect(Rect2(0, sz.y - 6, sz.x, 6), Color(0.35, 0.25, 0.15, 0.9), false, 1.0)

	var post_w: float = 8.0
	var post_h: float = 12.0
	var post_gap: float = 110.0
	var post_offset: float = -fmod(scroll_offset * 0.95, post_gap)
	var px: float = post_offset
	while px < sz.x + 30.0:
		if px >= -post_w:
			var col_fill = Color(0.68, 0.52, 0.35, 0.95)
			var col_border = Color(0.28, 0.18, 0.1, 0.9)
			track_surface.draw_rect(Rect2(px, 0, post_w, post_h), col_fill, true)
			track_surface.draw_rect(Rect2(px, 0, post_w, post_h), col_border, false, 1.0)
			track_surface.draw_rect(Rect2(px, sz.y - post_h, post_w, post_h), col_fill, true)
			track_surface.draw_rect(Rect2(px, sz.y - post_h, post_w, post_h), col_border, false, 1.0)
		px += post_gap

func _on_finish_line_draw() -> void:
	if not finish_line_rect:
		return
	var h: float = track_surface.size.y if track_surface else 320.0
	var sq_size: float = 16.0
	var cols: int = 2

	# Tablero ajedrezado blanco y negro
	for c in range(cols):
		var y: float = 0.0
		var row: int = 0
		while y < h:
			var is_white = ((row + c) % 2 == 0)
			var col = Color(0.98, 0.98, 0.98, 0.95) if is_white else Color(0.12, 0.12, 0.15, 0.95)
			finish_line_rect.draw_rect(Rect2(c * sq_size, y, sq_size, sq_size), col, true)
			y += sq_size
			row += 1

	# Barra dorada delimitadora
	finish_line_rect.draw_line(Vector2(cols * sq_size, 0), Vector2(cols * sq_size, h), Color(1.0, 0.88, 0.25, 0.95), 3.0)

func _award_player_prize() -> void:
	result_cards_scroll.visible = false

	# 1. 100 Oro
	if player:
		player.add_gold(100)
	if save_manager and player:
		save_manager.save_gold(player.gold)
	_create_reward_display(COIN_TEXTURE, "+100", Color(1.0, 0.85, 0.2))

	# 2. 20 Fichas
	if player:
		player.add_chips(20)
	if save_manager and player:
		save_manager.save_chips(player.chips)
	_create_reward_display(FICHA_TEXTURE, "+20", Color(0.85, 0.55, 1.0))

	# 3. 5 Cartas aleatorias comunes o raras (sin bonos)
	var won_cards: Array[Dictionary] = _grant_5_random_cards()
	if not won_cards.is_empty():
		result_cards_scroll.visible = true
		for c_data in won_cards:
			_create_card_slot(c_data)
	else:
		_create_reward_display(CARD_BACK_TEX, "+5", Color(0.35, 0.75, 1.0))

	# 4. 1 Ficha Negra
	if player and player.has_method("add_black_chips"):
		player.add_black_chips(1)
	if save_manager and player and save_manager.has_method("save_black_chips"):
		save_manager.save_black_chips(player.black_chips)
	_create_reward_display(FICHA_NEGRA_TEXTURE, "+1", Color(0.85, 0.78, 1.0))

func _award_consolation_prize() -> void:
	result_cards_scroll.visible = false
	if player:
		player.add_gold(30)
	if save_manager and player:
		save_manager.save_gold(player.gold)
	_create_reward_display(COIN_TEXTURE, "+30", Color(0.95, 0.80, 0.35))

func _grant_5_random_cards() -> Array[Dictionary]:
	var cm: CardManager = card_manager if card_manager != null else CardManager.new()
	var pool: Array[String] = []

	for id in cm.card_defs.keys():
		if id.begins_with("bono_"):
			continue
		var def = cm.card_defs[id]
		var rarity = def.get("rarity", "")
		if rarity == "Común" or rarity == "RARA":
			pool.append(id)

	var results: Array[Dictionary] = []
	if pool.is_empty():
		return results

	for i in range(5):
		var chosen_id = pool[randi() % pool.size()]
		var def = cm.card_defs[chosen_id].duplicate(true)
		def["id"] = chosen_id
		results.append(def)
		if player:
			cm.apply_card(chosen_id, player, 1)

	return results

func _create_reward_display(tex: Texture2D, text: String, col: Color) -> void:
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 0)

	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(60, 60)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(icon)

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 34)
	label.add_theme_color_override("font_color", col)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1.0))
	label.add_theme_constant_override("outline_size", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(label)

	result_reward_box.add_child(vbox)

func _create_card_slot(card_data: Dictionary) -> void:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(168, 224)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.14, 0.20, 0.95)
	style.border_color = card_data.get("color", Color(0.35, 0.75, 1.0))
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	slot.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	slot.add_child(vbox)

	var card_icon := TextureRect.new()
	var c_id = card_data.get("id", "")
	if CardManager.CARD_TEXTURES.has(c_id) and ResourceLoader.exists(CardManager.CARD_TEXTURES[c_id]):
		card_icon.texture = load(CardManager.CARD_TEXTURES[c_id])
	else:
		card_icon.texture = CARD_BACK_TEX
	card_icon.custom_minimum_size = Vector2(144, 166)
	card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(card_icon)

	var name_lbl := Label.new()
	var raw_name = card_data.get("name", "Carta")
	name_lbl.text = LocalizationManager.get_card_name(c_id, raw_name) if LocalizationManager else raw_name
	name_lbl.add_theme_font_size_override("font_size", 26)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	result_cards_box.add_child(slot)

func _on_continue_pressed() -> void:
	if SoundManager:
		SoundManager.play_click()
	race_finished.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if current_state == State.RESULTS:
		if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_on_continue_pressed()
