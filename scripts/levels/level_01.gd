extends Node2D

@onready var player: Player = $Player
@onready var hud: GameHUD = $HUD
@onready var room_container: Node2D = $RoomContainer

var lobby_scene = preload("res://scenes/levels/lobby_room.tscn")
var combat_scene = preload("res://scenes/levels/combat_room.tscn")
var rest_room_scene = preload("res://scenes/levels/rest_room.tscn")
var poker_scene = preload("res://scenes/minigames/arcane_poker.tscn")
var bull_race_scene = preload("res://scenes/minigames/bull_race.tscn")
var chest_modal_scene = preload("res://scenes/ui/chest_modal.tscn")
var start_screen_scene = preload("res://scenes/ui/start_screen.tscn")

const DEFAULT_CAMERA_ZOOM: Vector2 = Vector2(1.38, 1.38)
const START_CAMERA_ZOOM: Vector2 = Vector2(3.5, 3.5)
const START_CAMERA_OFFSET: Vector2 = Vector2(0.0, -22.0) # Ajuste moderado de elevación para centrar al personaje armónicamente

var card_manager: CardManager = CardManager.new()
const SaveManagerClass = preload("res://scripts/utils/save_manager.gd")
var save_manager: SaveManager = null
var _gold_before_run: int = 0

var current_lobby: LobbyRoom = null
var current_combat_room: CombatRoom = null
var current_rest_room: RestRoom = null
var _active_poker_table: PokerTable = null
var _poker_instance: ArcanePoker = null
var _poker_canvas: CanvasLayer = null
var _bull_race_instance: BullRace = null
var _bull_race_canvas: CanvasLayer = null
var _chest_modal_instance: ChestModal = null
var _chest_modal_canvas: CanvasLayer = null
var current_room_index: int = 1
var is_transitioning: bool = false

var _has_free_shop_rerun: bool = true
var _current_shop_offers: Array[Dictionary] = []
var _was_physics_processing_before_shop: bool = true
var _lobby_ad_card_claimed: bool = false
var _lobby_shield_claimed: bool = false
var _lobby_dangerous_gold_uses: int = 0
var _has_revived_this_run: bool = false
var _enemies_killed_this_run: int = 0
var _gold_for_next_run: int = 0
var current_is_hard_mode: bool = false
var _pending_shop_mystery_ui: CardUI = null
var _pending_mini_reward: bool = false
var _cam_zoom_tween: Tween = null

func _ready() -> void:
	# Conexión del proveedor de cartas activas para el menú de pausa
	hud.active_cards_provider = func() -> Array[Dictionary]: return card_manager.get_active_cards()
	
	# Conexión de controles de HUD al Jugador
	hud.joystick_moved.connect(player.set_joystick_vector)
	hud.dash_requested.connect(player.try_dash)
	hud.connect_player_widgets(player)
	hud.restart_requested.connect(_on_restart_game)
	hud.player_revived.connect(_on_player_revived)
	hud.card_chosen.connect(_on_card_chosen)
	hud.rerun_cards_requested.connect(_on_rerun_requested)
	
	# Conexión de la Tienda de Cartas
	hud.menu_button_pressed.connect(_on_shop_menu_button_pressed)
	hud.shop_card_purchased.connect(_on_shop_card_purchased)
	hud.shop_mystery_ad_requested.connect(_on_shop_mystery_ad_requested)
	hud.shop_rerun_requested.connect(_on_shop_rerun_requested)
	hud.shop_closed.connect(_on_shop_closed)
	
	# Conexión del Bazar de Booster Packs
	hud.bazaar_pack_purchased.connect(_on_bazaar_pack_purchased)
	hud.bazaar_rewards_claimed.connect(_on_bazaar_rewards_claimed)
	hud.bazaar_closed.connect(_on_bazaar_closed)
	hud.wardrobe_closed.connect(_on_wardrobe_closed)
	
	# Conexión del Anuncio de Carta Rara en Lobby
	hud.lobby_ad_requested.connect(_on_lobby_ad_requested)
	hud.ad_card_awarded.connect(_on_ad_card_awarded)
	hud.ad_prompt_closed.connect(_on_ad_prompt_closed)
	
	# Eventos de salud, escudos y oro del Jugador
	player.health_changed.connect(_on_player_health_changed)
	player.shields_changed.connect(_on_player_shields_changed)
	player.gold_changed.connect(_on_player_gold_changed)
	player.chips_changed.connect(_on_player_chips_changed)
	player.tickets_changed.connect(_on_player_tickets_changed)
	player.black_chips_changed.connect(_on_player_black_chips_changed)
	player.player_died.connect(_on_player_died)
	
	# Sistema de guardado persistente (YouTube Playables / Web / Local)
	save_manager = SaveManagerClass.new()
	add_child(save_manager)
	save_manager.save_loaded.connect(_on_save_data_loaded)
	
	hud.save_manager = save_manager
	hud.card_manager = card_manager
	hud.player_ref = player
	
	var initial_gold: int = save_manager.load_saved_gold()
	var initial_chips: int = save_manager.load_saved_chips()
	var initial_tickets: int = save_manager.load_saved_tickets()
	var initial_black_chips: int = save_manager.load_saved_black_chips()
	var initial_skin: String = save_manager.get_equipped_skin()
	player.set_skin(initial_skin)
	player.set_drone(save_manager.get_equipped_drone())
	player.set_stela(save_manager.get_equipped_stela())
	player.set_projectile_variant(save_manager.get_equipped_projectile())
	player.set_gold(initial_gold)
	player.set_chips(initial_chips)
	player.set_tickets(initial_tickets)
	player.set_black_chips(initial_black_chips)
	_gold_before_run = initial_gold
	hud.update_gold(initial_gold)
	hud.update_chips(initial_chips)
	hud.update_tickets(initial_tickets)
	hud.update_black_chips(initial_black_chips)
	CombatRoom.total_bosses_killed_run = 0
	
	# Iniciar en el Lobby vacío
	_spawn_lobby()
	_update_shop_glow()
	_setup_start_screen()

func _on_save_data_loaded(cloud_gold: int) -> void:
	# Si la sincronización en la nube de YouTube Playables resuelve mientras estamos en el lobby, actualizar oro y fichas
	if current_lobby != null and not is_transitioning and current_combat_room == null:
		player.set_gold(cloud_gold)
		_gold_before_run = cloud_gold
		hud.update_gold(cloud_gold)
		if save_manager:
			var cloud_chips = save_manager.get_saved_chips()
			player.set_chips(cloud_chips)
			hud.update_chips(cloud_chips)
			var cloud_tickets = save_manager.get_saved_tickets()
			player.set_tickets(cloud_tickets)
			hud.update_tickets(cloud_tickets)
			var cloud_black_chips = save_manager.get_saved_black_chips()
			player.set_black_chips(cloud_black_chips)
			hud.update_black_chips(cloud_black_chips)
			player.set_skin(save_manager.get_equipped_skin())
			player.set_drone(save_manager.get_equipped_drone())
			player.set_stela(save_manager.get_equipped_stela())
			player.set_projectile_variant(save_manager.get_equipped_projectile())
		_update_shop_glow()

func _spawn_lobby() -> void:
	if current_combat_room and is_instance_valid(current_combat_room):
		current_combat_room.queue_free()
		current_combat_room = null
	if current_rest_room and is_instance_valid(current_rest_room):
		current_rest_room.queue_free()
		current_rest_room = null
	_active_poker_table = null
		
	current_lobby = lobby_scene.instantiate()
	current_lobby.exit_door_entered.connect(_on_lobby_exit_entered)
	if current_lobby.has_signal("chest_pedestal_triggered"):
		current_lobby.chest_pedestal_triggered.connect(_open_chest_modal)
	current_lobby.shield_pedestal_triggered.connect(_on_shield_pedestal_requested)
	current_lobby.race_pedestal_triggered.connect(_open_bull_race)
	current_lobby.shop_pedestal_triggered.connect(_open_shop)
	current_lobby.dangerous_gold_triggered.connect(_on_dangerous_gold_triggered)
	current_lobby.wardrobe_pedestal_triggered.connect(_on_wardrobe_pedestal_triggered)
	current_lobby.bazaar_pedestal_triggered.connect(_open_bazaar)
	room_container.add_child(current_lobby)
	current_lobby.set_ad_claimed(_lobby_ad_card_claimed)
	current_lobby.set_shield_claimed(_lobby_shield_claimed)
	current_lobby.set_pact_active(player.is_pact_active if is_instance_valid(player) else false)
	hud.set_lobby_ad_button_visible(false)
	hud.hide_hazard_warning()
	hud.clear_enemy_tracker(true)
	
	# Posicionar al jugador en el lobby
	player.is_in_safe_zone = true
	player.global_position = Vector2(0, 150)
	if player.has_method("set_room_transition_grace_period"):
		player.set_room_transition_grace_period(1.5)
	if player.has_method("reset_camera_lookahead"):
		player.reset_camera_lookahead()
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	if camera:
		camera.top_level = false
		camera.position = Vector2.ZERO
		camera.reset_smoothing()
		
	hud.update_room(tr("Lobby Inicial"), 0)
	hud.update_health(player.current_health, player.max_health)
	hud.update_shields(player.shields)
	if save_manager:
		save_manager.notify_game_ready()
	if SoundManager:
		SoundManager.play_normal_music(true)

func _setup_start_screen() -> void:
	# 0. Limpiar cualquier tween de cámara previo y pantalla de inicio previa por seguridad
	if _cam_zoom_tween and is_instance_valid(_cam_zoom_tween):
		_cam_zoom_tween.kill()
		_cam_zoom_tween = null

	for child in get_children():
		if child is StartScreen:
			child.name = "StartScreen_old"
			child.queue_free()

	# 1. Bloquear controles del jugador y ocultar HUD de juego
	player.set_controls_enabled(false)
	player.invulnerable_timer = 0.0
	player.is_room_transitioning = false
	if player.sprite:
		player.sprite.visible = true
		player.sprite.modulate.a = 1.0
	hud.set_gameplay_hud_visible(false)
	
	# 2. Zoom cercano centrado con elevación para que el logo no tape al personaje
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	if camera:
		camera.top_level = false
		camera.position = START_CAMERA_OFFSET
		camera.zoom = START_CAMERA_ZOOM
		camera.position_smoothing_enabled = false
		camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
		
	# 3. Instanciar pantalla de inicio
	var start_screen = start_screen_scene.instantiate()
	start_screen.name = "StartScreen"
	add_child(start_screen)
	start_screen.start_requested.connect(_on_start_screen_requested)

func _on_start_screen_requested() -> void:
	# 1. Mostrar HUD con suave fundido
	hud.set_gameplay_hud_visible(true, true)
	
	# 2. Alejar la cámara suavemente hasta su zoom por defecto y centrarla
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	if camera:
		if _cam_zoom_tween and is_instance_valid(_cam_zoom_tween):
			_cam_zoom_tween.kill()
		_cam_zoom_tween = create_tween()
		_cam_zoom_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_cam_zoom_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_cam_zoom_tween.tween_property(camera, "zoom", DEFAULT_CAMERA_ZOOM, 0.75)
		_cam_zoom_tween.parallel().tween_property(camera, "position", Vector2.ZERO, 0.75)
		_cam_zoom_tween.tween_callback(func(): player.set_controls_enabled(true))
	else:
		player.set_controls_enabled(true)

func _on_dangerous_gold_triggered(uses_count: int) -> void:
	_lobby_dangerous_gold_uses = uses_count
	if is_instance_valid(player):
		hud.update_health(player.current_health, player.max_health)

func _on_wardrobe_pedestal_triggered() -> void:
	get_tree().paused = true
	hud.open_wardrobe(save_manager, player)

func _on_wardrobe_closed() -> void:
	if not hud.is_card_selection_open() and not hud.is_shop_open() and not hud.is_bazaar_open():
		get_tree().paused = false

func _on_lobby_exit_entered(is_hard_mode: bool = false) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	_gold_before_run = player.gold # Fijamos el oro previo al inicio de la run
	if is_instance_valid(player) and player.has_method("set_room_transition_grace_period"):
		player.set_room_transition_grace_period(1.8)
	hud.set_lobby_ad_button_visible(false)
	
	current_is_hard_mode = is_hard_mode
	
	var start_room: int = 1
	var mode_name: String = tr("Modo Difícil") if current_is_hard_mode else tr("Modo Normal")
	var banner_text: String = tr("Nivel %d (%s)") % [start_room, mode_name]
	
	# Transición suave con cortina oscura y banner al entrar a la sala inicial
	hud.play_room_transition(banner_text,
		func():
			if current_lobby and is_instance_valid(current_lobby):
				current_lobby.queue_free()
				current_lobby = null
				
			current_room_index = start_room
			_spawn_combat_room(current_room_index)
			is_transitioning = false
	)

func _spawn_combat_room(room_num: int) -> void:
	if current_combat_room and is_instance_valid(current_combat_room):
		current_combat_room.queue_free()
		current_combat_room = null
	if current_rest_room and is_instance_valid(current_rest_room):
		current_rest_room.queue_free()
		current_rest_room = null
	_active_poker_table = null
		
	# Reposicionar al jugador a la entrada inferior ANTES de agregar la nueva sala al árbol
	if is_instance_valid(player):
		player.is_in_safe_zone = false
		player.velocity = Vector2.ZERO
		player.global_position = Vector2(0, 560)
		if player.has_method("set_room_transition_grace_period"):
			player.set_room_transition_grace_period(1.5)
		else:
			player.invulnerable_timer = 1.5
		if player.has_method("reset_camera_lookahead"):
			player.reset_camera_lookahead()
		var camera: Camera2D = player.get_node_or_null("Camera2D")
		if camera:
			camera.reset_smoothing()

	current_combat_room = combat_scene.instantiate()
	current_combat_room.all_enemies_cleared.connect(_on_all_enemies_cleared)
	current_combat_room.enemy_count_changed.connect(_on_enemy_count_changed)
	current_combat_room.enemy_roster_updated.connect(_on_enemy_roster_updated)
	current_combat_room.enemy_defeated.connect(_on_enemy_defeated_in_combat)
	current_combat_room.beggar_encountered.connect(_on_beggar_encountered)
	current_combat_room.shop_encountered.connect(_open_shop)
	current_combat_room.time_hazard_phase_changed.connect(_on_time_hazard_phase_changed)
	room_container.add_child(current_combat_room)
	
	current_combat_room.setup_room(room_num, current_is_hard_mode, _debug_forced_hazard)
	if _debug_forced_hazard != CombatRoom.HazardType.NONE:
		print("[DEBUG] Sala %d generada con peligro ambiental forzado: %s" % [room_num, _get_hazard_debug_name(_debug_forced_hazard)])
		_debug_forced_hazard = CombatRoom.HazardType.NONE
	
	if current_combat_room.boss:
		hud.boss_bar.show_boss(current_combat_room.boss)
		if SoundManager:
			SoundManager.play_hazard_warning()
	else:
		hud.boss_bar.hide_boss()
	
	# Pequeña animación de entrada caminando hacia el centro
	if is_instance_valid(player):
		var tween := create_tween()
		tween.tween_property(player, "global_position", Vector2(0, 460), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	# Tiempo de gracia de invulnerabilidad e interacción al entrar a la habitación (1.5s)
	if is_instance_valid(player) and player.has_method("set_room_transition_grace_period"):
		player.set_room_transition_grace_period(1.5)
	
	var initial_enemies = current_combat_room.get_remaining_enemies()
	var mode_tag = tr("Difícil") if current_is_hard_mode else tr("Normal")
	var is_danger = current_combat_room.is_dangerous_level()
	if is_danger:
		hud.update_room("%s | %s | %s" % [tr("Habitación %d") % room_num, tr("⚠️ PELIGRO"), mode_tag], initial_enemies)
	else:
		hud.update_room("%s | %s" % [tr("Habitación %d") % room_num, mode_tag], initial_enemies)
	
	# Aviso de Peligro Ambiental y Selección de Música BGM (volumen normal en niveles)
	var hazard_name: String = current_combat_room.get_active_hazard_name()
	if not hazard_name.is_empty():
		hud.show_hazard_warning(hazard_name, current_combat_room.get_active_hazard_color())
		if current_combat_room.active_hazard == CombatRoom.HazardType.TIME_INSTABILITY:
			hud.set_time_vignette_phase(current_combat_room.is_time_fast_phase())
		if SoundManager:
			SoundManager.play_hazard_warning()
			SoundManager.play_normal_music(false)
	else:
		hud.hide_hazard_warning()
		if SoundManager:
			SoundManager.play_normal_music(false)
	
	# Comprobar intensidad inicial según enemigos restantes
	if SoundManager:
		SoundManager.set_remaining_enemies_music(initial_enemies)
	
	# Carta Defensiva: probabilidad de obtener 1 carga de escudo al iniciar nivel (máximo 1)
	if player.defensiva_stacks > 0 and player.shields < 1:
		var chance = min(1.0, float(player.defensiva_stacks) * 0.25)
		if randf() < chance:
			player.add_shields(1)

func _on_enemy_count_changed(remaining: int) -> void:
	var mode_tag = tr("Difícil") if current_is_hard_mode else tr("Normal")
	var is_danger = current_combat_room.is_dangerous_level() if is_instance_valid(current_combat_room) else false
	if is_danger:
		hud.update_room("%s | %s | %s" % [tr("Habitación %d") % current_room_index, tr("⚠️ PELIGRO"), mode_tag], remaining)
	else:
		hud.update_room("%s | %s" % [tr("Habitación %d") % current_room_index, mode_tag], remaining)
	if SoundManager:
		SoundManager.set_remaining_enemies_music(remaining)

func _on_enemy_roster_updated(active_norm: int, active_mb: int, queue_norm: int, queue_mb: int) -> void:
	hud.update_enemy_tracker(active_norm, active_mb, queue_norm, queue_mb)

func _on_enemy_defeated_in_combat(enemy: Node2D) -> void:
	_enemies_killed_this_run += 1
	var is_mb: bool = false
	if is_instance_valid(enemy) and enemy.get("is_miniboss") == true:
		is_mb = true
	hud.animate_enemy_defeat(is_mb)

func _on_time_hazard_phase_changed(is_fast: bool) -> void:
	if hud and hud.has_method("set_time_vignette_phase"):
		hud.set_time_vignette_phase(is_fast)

func _on_all_enemies_cleared() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	if is_instance_valid(player) and player.has_method("set_room_transition_grace_period"):
		player.set_room_transition_grace_period(1.8)
	
	hud.clear_enemy_tracker()
	hud.hide_hazard_warning()
	hud.boss_bar.hide_boss()
	
	# Limpiar todas las balas enemigas residuales en la sala para que no dañen al jugador
	var stray_projs = get_tree().get_nodes_in_group("enemy_projectiles")
	for p in stray_projs:
		if is_instance_valid(p):
			p.queue_free()
	
	# Notificar en el HUD
	hud.update_room(tr("¡SALA DESPEJADA!"), 0)
	if SoundManager:
		SoundManager.play_victory()
	
	# Esperar 1 frame para que cualquier drop del último enemigo entre al árbol
	await get_tree().process_frame
	
	# Efecto imán ultra-rápido hacia el jugador para no demorar la transición
	if is_instance_valid(player):
		for p in get_tree().get_nodes_in_group("pickups"):
			if is_instance_valid(p) and p.has_method("magnetize_to"):
				if p.get("can_vacuum") != false:
					p.magnetize_to(player, 1600.0)
				
	# Breve intervalo mínimo para absorber monedas/corazones cercanos
	# (tras el jefe se espera más, para celebrar y recoger todo su botín)
	var beat_boss: bool = is_instance_valid(current_combat_room) and current_combat_room.is_boss_room()
	await get_tree().create_timer(1.7 if beat_boss else 0.25).timeout
	
	_finish_room_and_advance()

func _finish_room_and_advance() -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
		
	# Marcar mini-recompensa pendiente para ejecutar 1 segundo después de iniciar el siguiente nivel
	_pending_mini_reward = true
	
	# En Modo Difícil: bono garantizado de +2 de oro por cada sala despejada
	if current_is_hard_mode and is_instance_valid(player):
		player.add_gold(2)
	
	# Tras completar 3 niveles (nivel 3, 6, 9...), ofrecer 3 comodines a escoger y dar rerun gratis en la tienda
	if current_room_index % 3 == 0:
		_has_free_shop_rerun = true
		# En Modo Difícil: +1 Ficha garantizada cada 3 niveles completados
		if current_is_hard_mode and is_instance_valid(player):
			player.add_chips(1)
		_prompt_card_draft()
	else:
		_advance_to_next_room()

func _trigger_pending_mini_reward_delayed() -> void:
	if not _pending_mini_reward:
		return
	_pending_mini_reward = false
	
	# Esperar 1 segundo tras iniciar el siguiente nivel (sin avanzar durante pausas)
	await get_tree().create_timer(1.0, false).timeout
	
	if not is_instance_valid(player) or player.is_dead or not is_inside_tree():
		return
	if is_transitioning:
		return
	if hud and hud.is_shop_open():
		await hud.shop_closed
		if not is_instance_valid(player) or player.is_dead or not is_inside_tree():
			return
	if hud and hud.is_card_selection_open():
		return
		
	if hud and is_instance_valid(player) and not player.is_dead:
		hud.play_top_mini_reward(
			player.current_health,
			player.max_health,
			_on_top_mini_reward_granted,
			player.suertuda_chance,
			player.cuidadosa_stacks
		)

func _on_top_mini_reward_granted(reward: Dictionary) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
	if reward.has("type"):
		var mult = reward.get("multiplier", (2 if reward.get("is_doubled", false) else 1))
		# En Modo Difícil: bono multiplicador del 100% de oro extra (+2x)
		var hard_gold_mult = 2 if current_is_hard_mode else 1
		match reward["type"]:
			"heart":
				var amt = reward.get("heal_amount", 1) * mult
				player.heal(amt)
			"one_coin":
				player.add_gold(1 * mult * hard_gold_mult)
			"two_coins":
				player.add_gold(2 * mult * hard_gold_mult)
			"five_coins":
				player.add_gold(5 * mult * hard_gold_mult)
			"ten_coins":
				player.add_gold(10 * mult * hard_gold_mult)
				
		# En Modo Difícil: 35% de probabilidad de ganar +1 Ficha al superar una sala
		if current_is_hard_mode and randf() < 0.35:
			player.add_chips(1)
				
	hud.update_gold(player.gold)
	hud.update_health(player.current_health, player.max_health)
	_update_shop_glow()

func _prompt_card_draft() -> void:
	get_tree().paused = true
	if is_instance_valid(player):
		player.set_physics_process(false)
		player.velocity = Vector2.ZERO
		player.set_joystick_vector(Vector2.ZERO)
	# Carta Sabia aumenta las cartas elegibles
	var draft_count = 3 + player.sabia_stacks
	var beat_boss: bool = current_room_index % CombatRoom.BOSS_EVERY == 0
	var draft = card_manager.get_rare_draft(draft_count, current_room_index) if beat_boss else card_manager.get_random_draft(draft_count, current_room_index)
	hud.show_card_selection(draft, current_room_index)
	if beat_boss:
		hud.card_title_label.text = tr("¡JEFE DERROTADO!")
		var subtitle: Label = hud.card_selection_panel.get_node_or_null("VBox/Subtitle")
		if subtitle:
			subtitle.text = tr("Elige tu carta rara de premio")

func _on_rerun_requested() -> void:
	_prompt_card_draft()

func _on_card_chosen(card_id: String) -> void:
	if SoundManager:
		SoundManager.vibrate_success()
	get_tree().paused = false
	if is_instance_valid(player):
		player.velocity = Vector2.ZERO
		player.set_physics_process(true)
		if player.has_method("set_room_transition_grace_period"):
			player.set_room_transition_grace_period(1.5)
	card_manager.apply_card(card_id, player, current_room_index)
	# Cada 6 niveles completados (Habitación 6, 12, 18...) se entra a la Zona de Descanso
	if current_room_index % 6 == 0:
		_spawn_rest_room()
	else:
		_advance_to_next_room()

func _spawn_rest_room() -> void:
	is_transitioning = true
	var on_midpoint := func():
		if current_combat_room and is_instance_valid(current_combat_room):
			current_combat_room.queue_free()
			current_combat_room = null
		if current_lobby and is_instance_valid(current_lobby):
			current_lobby.queue_free()
			current_lobby = null
		if current_rest_room and is_instance_valid(current_rest_room):
			current_rest_room.queue_free()
			current_rest_room = null
			
		# 1. Reposicionar al jugador a la entrada inferior ANTES de agregar la nueva sala al árbol
		if is_instance_valid(player):
			player.velocity = Vector2.ZERO
			player.global_position = Vector2(0, 360)
			if player.has_method("set_room_transition_grace_period"):
				player.set_room_transition_grace_period(1.5)
			else:
				player.invulnerable_timer = 1.5
			if player.has_method("reset_camera_lookahead"):
				player.reset_camera_lookahead()
			var camera: Camera2D = player.get_node_or_null("Camera2D")
			if camera:
				camera.reset_smoothing()
			
		current_rest_room = rest_room_scene.instantiate()
		current_rest_room.exit_door_entered.connect(_on_rest_room_exit_entered)
		current_rest_room.shop_encountered.connect(_open_shop)
		current_rest_room.beggar_encountered.connect(_on_beggar_encountered)
		current_rest_room.poker_triggered.connect(_on_rest_poker_triggered)
		room_container.add_child(current_rest_room)
		
		# Animación de entrada caminando hacia el centro
		if is_instance_valid(player):
			player.is_in_safe_zone = true
			var tween := create_tween()
			tween.tween_property(player, "global_position", Vector2(0, 240), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		
		hud.update_room(tr("Zona de Descanso"), 0)
		hud.clear_enemy_tracker()
		hud.hide_hazard_warning()
		if SoundManager:
			SoundManager.play_normal_music(true) # Volumen base bajo en la zona de descanso

	var on_complete := func():
		# on_complete: la transición terminó por completo y la pantalla es visible
		is_transitioning = false
		_trigger_pending_mini_reward_delayed()

	hud.play_room_transition(tr("Zona de Descanso"), on_midpoint, on_complete)

func _on_rest_room_exit_entered() -> void:
	if is_transitioning:
		return
	if not current_rest_room or not is_instance_valid(current_rest_room):
		return
	# Verificación física de distancia: la puerta de salida está al norte (Y = -410).
	# Si el jugador está en la mitad inferior (Y > -200), no puede estar cruzando la puerta.
	if is_instance_valid(player):
		var local_p = current_rest_room.to_local(player.global_position)
		if local_p.y > -200.0:
			return
			
	is_transitioning = true
	if is_instance_valid(player) and player.has_method("set_room_transition_grace_period"):
		player.set_room_transition_grace_period(1.8)
	if current_rest_room and is_instance_valid(current_rest_room):
		current_rest_room.queue_free()
		current_rest_room = null
	
	# Recompensa por superar 6 niveles / salir de la sala de descanso:
	# En Modo Difícil: 3 fichas y 15 de oro; en Modo Normal: 1 ficha
	if is_instance_valid(player):
		if current_is_hard_mode:
			player.add_chips(3)
			player.add_gold(15)
		else:
			player.add_chips(1)
		
	_advance_to_next_room()

func _on_rest_poker_triggered(table: PokerTable) -> void:
	if not is_instance_valid(table) or not table.is_active:
		return
	if is_transitioning or (hud and (hud.is_shop_open() or hud.is_card_selection_open())):
		return
	if is_instance_valid(player) and player.gold < 10:
		return
	_active_poker_table = table
	_start_poker_minigame()

func _start_poker_minigame() -> void:
	is_transitioning = true
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	# Dejar de lado mecánicas de combate y ocultar el HUD de la mazmorra
	hud.visible = false
	
	# Capa dedicada a pantalla completa para el Poker Arcano
	_poker_canvas = CanvasLayer.new()
	_poker_canvas.layer = 120
	add_child(_poker_canvas)
	
	_poker_instance = poker_scene.instantiate()
	_poker_instance.poker_finished.connect(_on_poker_minigame_completed)
	_poker_canvas.add_child(_poker_instance)
	var pact_on: bool = player.is_pact_active if is_instance_valid(player) else false
	_poker_instance.start_poker(player.gold, pact_on, current_is_hard_mode)

func _on_poker_minigame_completed(gold_change: int, chips_change: int = 0, tickets_change: int = 0) -> void:
	if gold_change > 0:
		player.add_gold(gold_change)
	elif gold_change < 0:
		player.spend_gold(abs(gold_change))
		
	if chips_change > 0:
		player.add_chips(chips_change)

	if tickets_change > 0:
		player.add_tickets(tickets_change)
		if save_manager:
			save_manager.save_tickets(player.tickets)
		hud.update_tickets(player.tickets)
		
	if _poker_canvas and is_instance_valid(_poker_canvas):
		_poker_canvas.queue_free()
		_poker_canvas = null
		_poker_instance = null
		
	hud.visible = true
	hud.update_gold(player.gold)
	hud.update_chips(player.chips)
	hud.update_tickets(player.tickets)
	hud.update_black_chips(player.black_chips)
	_update_shop_glow()
	is_transitioning = false
	if is_instance_valid(player):
		player.set_physics_process(true)
		
	# Tras apostar / terminar el minijuego, la mesa de poker arcano desaparece
	if _active_poker_table and is_instance_valid(_active_poker_table):
		_active_poker_table.disappear()
		_active_poker_table = null

func _open_bull_race() -> void:
	if _bull_race_instance and is_instance_valid(_bull_race_instance):
		return
	if is_transitioning or (hud and (hud.is_shop_open() or hud.is_card_selection_open())):
		return

	is_transitioning = true
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	hud.visible = false

	_bull_race_canvas = CanvasLayer.new()
	_bull_race_canvas.layer = 120
	add_child(_bull_race_canvas)

	_bull_race_instance = bull_race_scene.instantiate()
	_bull_race_instance.race_finished.connect(_on_bull_race_completed)
	_bull_race_canvas.add_child(_bull_race_instance)
	_bull_race_instance.setup(player, card_manager, save_manager)

func _on_bull_race_completed() -> void:
	if _bull_race_canvas and is_instance_valid(_bull_race_canvas):
		_bull_race_canvas.queue_free()
		_bull_race_canvas = null
		_bull_race_instance = null

	hud.visible = true
	hud.update_gold(player.gold)
	hud.update_chips(player.chips)
	hud.update_tickets(player.tickets)
	hud.update_black_chips(player.black_chips)
	_update_shop_glow()

	is_transitioning = false
	if is_instance_valid(player):
		player.set_physics_process(true)
		if player.has_method("set_room_transition_grace_period"):
			player.set_room_transition_grace_period(0.6)

func _open_chest_modal() -> void:
	if _chest_modal_instance and is_instance_valid(_chest_modal_instance):
		return
	if is_transitioning or (hud and (hud.is_shop_open() or hud.is_card_selection_open() or hud.is_bazaar_open())):
		return

	get_tree().paused = true
	_chest_modal_canvas = CanvasLayer.new()
	_chest_modal_canvas.layer = 120
	add_child(_chest_modal_canvas)

	_chest_modal_instance = chest_modal_scene.instantiate()
	_chest_modal_instance.closed.connect(_on_chest_modal_closed)
	_chest_modal_canvas.add_child(_chest_modal_instance)
	_chest_modal_instance.setup(player, save_manager, hud)

func _on_chest_modal_closed() -> void:
	if _chest_modal_canvas and is_instance_valid(_chest_modal_canvas):
		_chest_modal_canvas.queue_free()
		_chest_modal_canvas = null
		_chest_modal_instance = null
	if not hud.is_card_selection_open() and not hud.is_shop_open() and not hud.is_bazaar_open():
		get_tree().paused = false
	_gold_before_run = player.gold
	_update_shop_glow()

func _advance_to_next_room() -> void:
	player.set_physics_process(true)
	current_room_index += 1
	var is_danger := (current_room_index > 0 and current_room_index % 6 == 0)
	var next_title = (tr("⚠️ ¡NIVEL PELIGROSO! %d") % current_room_index) if is_danger else (tr("Nivel %d") % current_room_index)
	if current_room_index % CombatRoom.BOSS_EVERY == 0:
		next_title = tr("¡JEFE! NIVEL %d") % current_room_index
	
	var on_midpoint := func():
		_spawn_combat_room(current_room_index)
	var on_complete := func():
		is_transitioning = false
		_trigger_pending_mini_reward_delayed()
		
	hud.play_room_transition(next_title, on_midpoint, on_complete)

func _open_shop() -> void:
	if player.is_dead:
		return
	if hud.is_shop_open() or hud.is_card_selection_open():
		return
		
	if _current_shop_offers.is_empty():
		_current_shop_offers = card_manager.get_shop_draft(6)
	else:
		# Actualizar precios y acumulaciones con los valores actuales
		for card in _current_shop_offers:
			if card.get("is_mystery", false):
				continue
			card["current_stacks"] = card_manager.get_stack_count(card["id"])
			card["price"] = card_manager.get_card_price(card["id"])
			
	# Pausar el juego mientras la tienda está abierta
	get_tree().paused = true
	hud.open_shop(_current_shop_offers, player.gold, _has_free_shop_rerun)

func _on_shop_menu_button_pressed() -> void:
	if hud.is_shop_open():
		hud.close_shop()
	else:
		_open_shop()

func _on_shop_card_purchased(card_id: String, price: int) -> void:
	if player.spend_gold(price):
		if SoundManager:
			SoundManager.play_shop_buy()
		if current_lobby != null:
			_gold_before_run = player.gold
		card_manager.apply_card(card_id, player, current_room_index)
		for card in _current_shop_offers:
			if card.get("is_mystery", false):
				continue
			if card["id"] == card_id:
				card["current_stacks"] = card_manager.get_stack_count(card_id)
				card["price"] = card_manager.get_card_price(card_id)
		hud.update_shop_state(_current_shop_offers, player.gold, _has_free_shop_rerun)
		_update_shop_glow()

func _on_shop_mystery_ad_requested(card_ui: CardUI) -> void:
	var won_card = card_manager.get_random_shop_card()
	if won_card.is_empty():
		won_card = card_manager.get_random_rare_card()
	if not won_card.is_empty():
		_pending_shop_mystery_ui = card_ui
		hud.open_ad_reward_flow(won_card)

func _on_shop_rerun_requested(cost: int) -> void:
	if cost == 0:
		_has_free_shop_rerun = false
		_current_shop_offers = card_manager.get_shop_draft(6)
		hud.update_shop_state(_current_shop_offers, player.gold, _has_free_shop_rerun)
	elif player.spend_gold(cost):
		if current_lobby != null:
			_gold_before_run = player.gold
		_current_shop_offers = card_manager.get_shop_draft(6)
		hud.update_shop_state(_current_shop_offers, player.gold, _has_free_shop_rerun)
	_update_shop_glow()

func _on_shop_closed() -> void:
	if not hud.is_card_selection_open():
		get_tree().paused = false

func _open_bazaar() -> void:
	if player.is_dead:
		return
	if hud.is_bazaar_open() or hud.is_shop_open() or hud.is_card_selection_open():
		return
	get_tree().paused = true
	hud.open_bazaar(player.gold, player.chips, player.black_chips, player.tickets)

func _on_bazaar_pack_purchased(pack_id: String, cost_type: String, cost_amount: int) -> void:
	if pack_id == "pack_diario":
		if save_manager:
			save_manager.claim_daily_pack()
	elif cost_type == "gold":
		player.spend_gold(cost_amount)
		if current_lobby != null:
			_gold_before_run = player.gold
		if save_manager:
			save_manager.save_gold(player.gold)
		hud.update_gold(player.gold)
	elif cost_type == "chip":
		player.spend_chips(cost_amount)
		if save_manager:
			save_manager.save_chips(player.chips)
		hud.update_chips(player.chips)
	elif cost_type == "black_chip":
		player.spend_black_chips(cost_amount)
		if save_manager:
			save_manager.save_black_chips(player.black_chips)
		hud.update_black_chips(player.black_chips)
	hud.update_bazaar_state(player.gold, player.chips, player.black_chips, player.tickets)

func _on_bazaar_rewards_claimed(total_gold: int, total_chips: int, won_cards: Array = [], won_skins: Array = [], total_tickets: int = 0, total_black_chips: int = 0, won_stelas: Array = []) -> void:
	if total_gold > 0:
		player.add_gold(total_gold)
		if current_lobby != null:
			_gold_before_run = player.gold
		if save_manager:
			save_manager.save_gold(player.gold)
		hud.update_gold(player.gold)
	if total_chips > 0:
		player.add_chips(total_chips)
		if save_manager:
			save_manager.save_chips(player.chips)
		hud.update_chips(player.chips)
	if total_tickets > 0:
		player.add_tickets(total_tickets)
		if save_manager:
			save_manager.save_tickets(player.tickets)
		hud.update_tickets(player.tickets)
	if total_black_chips > 0:
		player.add_black_chips(total_black_chips)
		if save_manager:
			save_manager.save_black_chips(player.black_chips)
		hud.update_black_chips(player.black_chips)
	if not won_cards.is_empty():
		for card_id in won_cards:
			card_manager.apply_card(card_id, player, current_room_index)
	if not won_skins.is_empty():
		for skin_id in won_skins:
			if save_manager:
				save_manager.unlock_skin(skin_id)
	if not won_stelas.is_empty():
		for stela_id in won_stelas:
			if save_manager:
				save_manager.unlock_stela(stela_id)
	hud.update_bazaar_state(player.gold, player.chips, player.black_chips, player.tickets)

func _on_bazaar_closed() -> void:
	if not hud.is_card_selection_open() and not hud.is_shop_open():
		get_tree().paused = false

func _on_player_gold_changed(new_gold: int) -> void:
	hud.update_gold(new_gold)
	if hud.is_shop_open():
		hud.update_shop_state(_current_shop_offers, new_gold, _has_free_shop_rerun)
	_update_shop_glow()

func _on_player_chips_changed(new_chips: int) -> void:
	hud.update_chips(new_chips)
	if save_manager:
		save_manager.save_chips(new_chips)

func _on_player_tickets_changed(new_tickets: int) -> void:
	hud.update_tickets(new_tickets)
	if save_manager:
		save_manager.save_tickets(new_tickets)

func _on_player_black_chips_changed(new_black_chips: int) -> void:
	hud.update_black_chips(new_black_chips)
	if save_manager:
		save_manager.save_black_chips(new_black_chips)

func _update_shop_glow() -> void:
	var min_cost = card_manager.get_min_shop_price()
	var can_afford = (player.gold >= min_cost)
	hud.set_shop_affordable_glow(can_afford)

func _on_player_health_changed(current: int, max_val: int) -> void:
	hud.update_health(current, max_val)

func _on_player_shields_changed(current_shields: int) -> void:
	hud.update_shields(current_shields)

func _on_player_died(killer: Node2D = null, killer_pos: Vector2 = Vector2.ZERO) -> void:
	_pending_mini_reward = false
	if hud and hud.has_method("hide_top_mini_reward"):
		hud.hide_top_mini_reward()
	if hud and hud.has_method("hide_time_vignette"):
		hud.hide_time_vignette()
		
	# 1. Ralentizar el juego en cámara lenta
	Engine.time_scale = 0.2
	
	# 2. La cámara enfoca al enemigo que te mató partiendo exactamente desde el jugador
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	if camera:
		var start_cam_pos: Vector2 = player.global_position
		camera.top_level = true
		camera.global_position = start_cam_pos
		camera.position_smoothing_enabled = false
		camera.reset_smoothing()
		
		var target_pos: Vector2 = Vector2.ZERO
		if is_instance_valid(killer):
			target_pos = killer.global_position
		elif killer_pos != Vector2.ZERO:
			target_pos = killer_pos
		else:
			target_pos = player.global_position
			
		var cam_tween := create_tween()
		cam_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		cam_tween.set_speed_scale(1.0 / Engine.time_scale)
		cam_tween.parallel().tween_property(camera, "global_position", target_pos, 0.75).from(start_cam_pos).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		cam_tween.parallel().tween_property(camera, "zoom", Vector2(1.65, 1.65), 0.75).from(camera.zoom).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		
		# Destello amenazante sobre el enemigo que mató al jugador
		if is_instance_valid(killer) and "sprite" in killer and is_instance_valid(killer.sprite):
			var killer_sprite: CanvasItem = killer.sprite
			var flash_tween := create_tween()
			flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			flash_tween.set_speed_scale(1.0 / Engine.time_scale)
			var orig_mod = killer_sprite.modulate
			flash_tween.tween_property(killer_sprite, "modulate", Color(2.5, 0.5, 0.5, 1.0), 0.2)
			flash_tween.tween_property(killer_sprite, "modulate", orig_mod, 0.3)
			
	# 3. Esperar en cámara lenta (~1.2s de tiempo real) y mostrar la pantalla de muerte a velocidad normal
	var death_timer := get_tree().create_timer(1.2, true, false, true)
	death_timer.timeout.connect(func():
		if not player.is_dead:
			return
		# Restaurar escala de tiempo a 1.0 para que la pantalla de muerte opere a velocidad normal
		Engine.time_scale = 1.0
		get_tree().paused = true
		
		# 1. Al morir se conserva una fracción del oro: 35% en Modo Difícil, 20% en Modo Normal
		var gold_in_possession: int = player.gold if is_instance_valid(player) else _gold_before_run
		var retain_rate: float = 0.35 if current_is_hard_mode else 0.20
		var gold_retained: int = int(round(float(gold_in_possession) * retain_rate))
		var gold_lost: int = max(0, gold_in_possession - gold_retained)
		
		# 2. Recompensa de oro basada en enemigos eliminados en esta run (reducida)
		# En Modo Difícil: 2 oro por cada baja
		# En Modo Normal: 1 oro por cada baja
		var kills_reward: int = 0
		if current_is_hard_mode:
			kills_reward = _enemies_killed_this_run * 2
			# En Modo Difícil: bono de fichas por supervivencia/bajas (1 ficha cada 6 bajas conseguidas)
			var bonus_chips = int(_enemies_killed_this_run / 6)
			if bonus_chips > 0 and is_instance_valid(player):
				player.add_chips(bonus_chips)
		else:
			kills_reward = _enemies_killed_this_run * 1
			
		_gold_for_next_run = gold_retained + kills_reward
		
		var mb_killed: int = CombatRoom.total_bosses_killed_run
		var current_chips: int = player.chips if is_instance_valid(player) else (save_manager.get_saved_chips() if save_manager else 0)
		var current_tickets: int = player.tickets if is_instance_valid(player) else (save_manager.get_saved_tickets() if save_manager else 0)

		hud.show_game_over(current_room_index, not _has_revived_this_run, _enemies_killed_this_run, kills_reward, current_is_hard_mode, gold_lost, _gold_for_next_run, mb_killed, current_chips, current_tickets)
	)

func _on_player_revived() -> void:
	_has_revived_this_run = true
	Engine.time_scale = 1.0
	
	if current_combat_room and is_instance_valid(current_combat_room):
		if current_combat_room.has_method("on_player_revived"):
			current_combat_room.on_player_revived()
			
	player.revive()
	
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	if camera:
		camera.top_level = false
		camera.position = Vector2.ZERO
		camera.zoom = Vector2(1.38, 1.38)
		camera.position_smoothing_enabled = false
		camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
		
	hud.hide_game_over()
	hud.update_health(player.current_health, player.max_health)
	hud.update_shields(player.shields)
	
	get_tree().paused = false

func _on_restart_game() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_pending_mini_reward = false
	if hud and hud.has_method("hide_top_mini_reward"):
		hud.hide_top_mini_reward()
		
	if _cam_zoom_tween and is_instance_valid(_cam_zoom_tween):
		_cam_zoom_tween.kill()
		_cam_zoom_tween = null
	
	var camera: Camera2D = player.get_node_or_null("Camera2D")
	if camera:
		camera.top_level = false
		camera.position = START_CAMERA_OFFSET
		camera.zoom = START_CAMERA_ZOOM
		camera.position_smoothing_enabled = false
		camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
		
	_has_revived_this_run = false
	hud.boss_bar.hide_boss()
	current_room_index = 1
	card_manager.reset()
	player.reset_health()
	
	# Aplicar el nuevo oro tras la muerte (20% en posesión + recompensa por bajas)
	var new_total_gold: int = _gold_for_next_run
	player.set_gold(new_total_gold)
	_gold_before_run = new_total_gold
	_enemies_killed_this_run = 0
	CombatRoom.total_bosses_killed_run = 0
	_gold_for_next_run = 0
	
	# Guardado automático únicamente al terminar la run y volver al lobby
	if save_manager:
		save_manager.save_gold(new_total_gold)
		
	hud.update_gold(new_total_gold)
	_update_shop_glow()
		
	_has_free_shop_rerun = true
	_lobby_ad_card_claimed = false
	_lobby_shield_claimed = false
	_lobby_dangerous_gold_uses = 0
	_pending_shop_mystery_ui = null
	_current_shop_offers.clear()
	hud.close_shop()
	_update_shop_glow()
	_spawn_lobby()
	_setup_start_screen()

func _on_lobby_ad_requested() -> void:
	if _lobby_ad_card_claimed:
		return
	var rare_card = card_manager.get_random_rare_card()
	if rare_card.is_empty():
		return
	get_tree().paused = true
	hud.open_ad_reward_flow(rare_card)

func _on_shield_pedestal_requested() -> void:
	if _lobby_shield_claimed:
		return
	get_tree().paused = true
	hud.open_shield_insurance_prompt(_on_shield_insurance_accepted, _on_shield_insurance_declined)

func _on_shield_insurance_accepted() -> void:
	get_tree().paused = false
	_lobby_shield_claimed = true
	if current_lobby and is_instance_valid(current_lobby):
		current_lobby.set_shield_claimed(true)
	player.add_shields(1)
	hud.update_shields(player.shields)

func _on_shield_insurance_declined() -> void:
	get_tree().paused = false

func _on_beggar_encountered(beggar: DungeonBeggar) -> void:
	if not beggar or beggar.is_claimed:
		return
	get_tree().paused = true
	hud.open_beggar_prompt(
		func(): _on_beggar_accepted(beggar),
		func(): _on_beggar_declined()
	)

func _on_beggar_accepted(beggar: DungeonBeggar) -> void:
	get_tree().paused = false
	if beggar and is_instance_valid(beggar):
		beggar.set_claimed(true)
	player.heal(player.max_health)
	player.add_gold(10)
	hud.update_health(player.current_health, player.max_health)
	hud.update_shields(player.shields)
	_update_shop_glow()

func _on_beggar_declined() -> void:
	get_tree().paused = false

func _on_ad_prompt_closed() -> void:
	_pending_shop_mystery_ui = null
	if not hud.is_shop_open():
		get_tree().paused = false

func _on_ad_card_awarded(card_id: String) -> void:
	if card_id != "":
		card_manager.apply_card(card_id, player, current_room_index)
		if _pending_shop_mystery_ui and is_instance_valid(_pending_shop_mystery_ui):
			_pending_shop_mystery_ui.flip_to_back()
			_pending_shop_mystery_ui = null
			for c in _current_shop_offers:
				if c.get("id") == "ad_mystery_card" or c.get("is_mystery", false):
					c["is_purchased"] = true
			hud.update_shop_state(_current_shop_offers, player.gold, _has_free_shop_rerun)
		else:
			_lobby_ad_card_claimed = true
			if current_lobby and is_instance_valid(current_lobby):
				current_lobby.set_ad_claimed(true)
			hud.set_lobby_ad_button_visible(false)
		hud.update_health(player.current_health, player.max_health)
		hud.update_shields(player.shields)
		_update_shop_glow()
	if not hud.is_shop_open():
		get_tree().paused = false

## ====================================================================
## COMANDOS SECRETOS DEBUG
## ====================================================================
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.alt_pressed:
			if event.keycode == KEY_T:
				if LocalizationManager:
					LocalizationManager.toggle_language()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_Q:
				_debug_cycle_next_hazard()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_A:
				_debug_skip_to_next_minigame()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_D:
				_debug_kill_all_enemies()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_F:
				_debug_spawn_enemy_near_player()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_O:
				_debug_clear_currencies()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_P:
				_debug_add_currencies()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_K:
				_debug_add_tickets()
				get_viewport().set_input_as_handled()

var _debug_forced_hazard: CombatRoom.HazardType = CombatRoom.HazardType.NONE

func _debug_cycle_next_hazard() -> void:
	match _debug_forced_hazard:
		CombatRoom.HazardType.NONE:
			_debug_forced_hazard = CombatRoom.HazardType.VOLCANO
		CombatRoom.HazardType.VOLCANO:
			_debug_forced_hazard = CombatRoom.HazardType.GOLD_FEVER
		CombatRoom.HazardType.GOLD_FEVER:
			_debug_forced_hazard = CombatRoom.HazardType.TIME_INSTABILITY
		CombatRoom.HazardType.TIME_INSTABILITY:
			_debug_forced_hazard = CombatRoom.HazardType.LAVA_FLOOR
		CombatRoom.HazardType.LAVA_FLOOR:
			_debug_forced_hazard = CombatRoom.HazardType.NONE
		_:
			_debug_forced_hazard = CombatRoom.HazardType.VOLCANO
			
	var hazard_name := _get_hazard_debug_name(_debug_forced_hazard)
	var status_text := ""
	if _debug_forced_hazard == CombatRoom.HazardType.NONE:
		status_text = "⚡ Peligro Siguiente: Desactivado (Aleatorio)"
	else:
		status_text = "⚡ Peligro Siguiente: %s" % hazard_name
		
	print("[DEBUG Alt+Q] %s" % status_text)
	
	if hud and hud.has_method("show_debug_toast"):
		hud.show_debug_toast(status_text)
	elif hud and hud.has_method("_show_room_banner"):
		hud._show_room_banner(status_text)
		
	if SoundManager and SoundManager.has_method("play_click"):
		SoundManager.play_click()

func _get_hazard_debug_name(hazard: CombatRoom.HazardType) -> String:
	match hazard:
		CombatRoom.HazardType.VOLCANO:
			return "Alerta de Volcán"
		CombatRoom.HazardType.GOLD_FEVER:
			return "Fiebre de Oro"
		CombatRoom.HazardType.TIME_INSTABILITY:
			return "Inestabilidad Temporal"
		CombatRoom.HazardType.LAVA_FLOOR:
			return "Suelo de Lava"
		_:
			return "Ninguno"

func _debug_clear_currencies() -> void:
	if not is_instance_valid(player):
		return
	player.set_gold(0)
	player.set_chips(0)
	player.set_tickets(0)
	player.set_black_chips(0)
	_gold_before_run = 0
	if save_manager:
		save_manager.save_gold(0)
		save_manager.save_chips(0)
		save_manager.save_tickets(0)
		save_manager.save_black_chips(0)
		save_manager.save_vault_gold(0)
	hud.update_gold(0)
	hud.update_chips(0)
	hud.update_tickets(0)
	hud.update_black_chips(0)
	_update_shop_glow()
	if SoundManager:
		SoundManager.play_click()
	print("[DEBUG Alt+O] Todo el oro, fichas, tickets y fichas negras han sido eliminados.")

func _debug_add_currencies() -> void:
	if not is_instance_valid(player):
		return
	player.add_gold(10)
	player.add_chips(5)
	player.add_tickets(1)
	player.add_black_chips(2)
	if current_lobby != null:
		_gold_before_run = player.gold
		if save_manager:
			save_manager.save_gold(player.gold)
	if save_manager:
		save_manager.save_chips(player.chips)
		save_manager.save_tickets(player.tickets)
		save_manager.save_black_chips(player.black_chips)
	hud.update_gold(player.gold)
	hud.update_chips(player.chips)
	hud.update_tickets(player.tickets)
	hud.update_black_chips(player.black_chips)
	_update_shop_glow()
	if SoundManager:
		SoundManager.play_coin()
	print("[DEBUG Alt+P] Recursos añadidos: +10 oro, +5 fichas, +1 ticket, +2 fichas negras. (Oro: %d, Fichas: %d, Tickets: %d, Fichas Negras: %d)" % [player.gold, player.chips, player.tickets, player.black_chips])

func _debug_add_tickets() -> void:
	if not is_instance_valid(player):
		return
	player.add_tickets(5)
	if save_manager:
		save_manager.save_tickets(player.tickets)
	hud.update_tickets(player.tickets)
	if SoundManager:
		SoundManager.play_coin()
	print("[DEBUG Alt+K] +5 tickets añadidos. Tickets actuales: %d" % player.tickets)

func _debug_skip_to_next_minigame() -> void:
	if _poker_instance and is_instance_valid(_poker_instance):
		print("[DEBUG Alt+A] El minijuego Poker Arcano ya se encuentra activo.")
		return
		
	var remainder = current_room_index % 6
	var target_room = current_room_index + (6 - remainder)
	if remainder == 0:
		target_room = current_room_index + 6
	if current_room_index <= 0:
		target_room = 6
		
	print("[DEBUG Alt+A] Saltando niveles hasta la Habitación %d para entrar a la Zona de Descanso..." % target_room)
	
	# Limpiar salas o lobby en curso
	if current_lobby and is_instance_valid(current_lobby):
		current_lobby.queue_free()
		current_lobby = null
	if current_combat_room and is_instance_valid(current_combat_room):
		current_combat_room.queue_free()
		current_combat_room = null
	if current_rest_room and is_instance_valid(current_rest_room):
		current_rest_room.queue_free()
		current_rest_room = null
		
	# Limpiar proyectiles residuales
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(p): p.queue_free()
	for p in get_tree().get_nodes_in_group("player_projectiles"):
		if is_instance_valid(p): p.queue_free()
		
	current_room_index = target_room
	is_transitioning = false
	_spawn_rest_room()

func _debug_kill_all_enemies() -> void:
	var enemies = get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		print("[DEBUG Alt+D] No hay enemigos activos en el campo.")
		return
	print("[DEBUG Alt+D] Eliminando %d enemigos..." % enemies.size())
	for enemy in enemies:
		if is_instance_valid(enemy):
			if enemy.has_method("take_damage"):
				enemy.take_damage(99999)
			else:
				enemy.queue_free()

func _debug_spawn_enemy_near_player() -> void:
	if not current_combat_room or not is_instance_valid(current_combat_room):
		print("[DEBUG Alt+F] No hay sala de combate activa para generar enemigos.")
		return
	if not player or not is_instance_valid(player):
		return
	var target_local = current_combat_room.to_local(player.global_position)
	current_combat_room.debug_spawn_enemy_near(target_local)
	print("[DEBUG Alt+F] Enemigo aleatorio generado cerca del jugador.")
