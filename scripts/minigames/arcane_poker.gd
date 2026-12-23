class_name ArcanePoker
extends Control

## ArcanePoker
## Minijuego Poker Arcano en modalidad de Ronda Única Decisiva.

signal poker_finished(gold_change: int, chips_change: int, tickets_change: int)

enum State {
	INIT,
	ROUND_START,
	PLAYER_DISCARD,
	BOT_DISCARD,
	BETTING,
	SHOWDOWN,
	GAME_OVER
}

var current_state: State = State.INIT

# Fichas y Apuestas
const BET_TIERS: Array[float] = [0.15, 0.25, 0.35, 0.45, 0.80]
var current_bet_tier_idx: int = 0
var _tier_bets: Array[int] = []
var current_gold_bet: int = 0
var player_total_gold: int = 0
var final_gold_reward: int = 0
var final_chips_reward: int = 0
var final_tickets_reward: int = 0
var is_pact_active: bool = false
var is_hard_mode: bool = false

# Cartas
var deck: Array[Dictionary] = []
var player_hand: Array[Dictionary] = []
var bot_hand: Array[Dictionary] = []

# Nodos de UI de Cartas
@onready var player_cards_container: HBoxContainer = $MainLayout/PlayerSection/PlayerCardsContainer
@onready var bot_cards_container: HBoxContainer = $MainLayout/BotSection/BotCardsContainer

# Etiquetas de Información
@onready var title_label: Label = $MainLayout/Header/TitleLabel
@onready var btn_rules: Button = $MainLayout/Header/BtnRules
@onready var bot_hand_label: RichTextLabel = $MainLayout/BotSection/BotInfo/BotHandLabel
@onready var status_label: Label = $MainLayout/CenterSection/StatusLabel
@onready var player_hand_label: RichTextLabel = $MainLayout/PlayerSection/PlayerInfo/PlayerHandLabel

# Ayuda a los lados de la mesa y tutorial (se crean en _ready)
var guide: PokerGuide = null
var tutorial: PokerTutorial = null

# Controles y Botones
@onready var discard_controls: HBoxContainer = $MainLayout/ActionSection/DiscardControls
@onready var btn_discard: Button = $MainLayout/ActionSection/DiscardControls/BtnDiscard
@onready var btn_keep_all: Button = $MainLayout/ActionSection/DiscardControls/BtnKeepAll

@onready var betting_controls: HBoxContainer = $MainLayout/ActionSection/BettingControls
@onready var btn_continue_bet: Button = $MainLayout/ActionSection/BettingControls/BtnContinueBet
@onready var btn_fold: Button = $MainLayout/ActionSection/BettingControls/BtnFold

@onready var exit_button: Button = $MainLayout/ActionSection/BtnExit

# Layout principal y Panel sin oro centrado
@onready var main_layout: VBoxContainer = $MainLayout
@onready var no_gold_overlay: CenterContainer = $NoGoldOverlay
@onready var no_gold_amount_label: Label = $NoGoldOverlay/CardPanel/Margin/VBox/GoldBalanceHBox/GoldAmountLabel
@onready var btn_no_gold_exit: Button = $NoGoldOverlay/CardPanel/Margin/VBox/BtnNoGoldExit

# Overlay de Resultado
@onready var result_overlay: Control = $ResultOverlay
@onready var result_content_box: Control = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox") as Control
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultHBox") as Control
)
@onready var result_hbox: HBoxContainer = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultHBox") as HBoxContainer
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultHBox") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultHBox") as HBoxContainer
)
@onready var result_number_label: Label = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultHBox/ResultNumberLabel") as Label
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultHBox/ResultNumberLabel") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultHBox/ResultNumberLabel") as Label
)
@onready var result_chips_hbox: HBoxContainer = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultChipsHBox") as HBoxContainer
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultChipsHBox") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultChipsHBox") as HBoxContainer
)
@onready var result_chip_number_label: Label = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultChipsHBox/ResultChipNumberLabel") as Label
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultChipsHBox/ResultChipNumberLabel") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultChipsHBox/ResultChipNumberLabel") as Label
)
@onready var result_tickets_hbox: HBoxContainer = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultTicketsHBox") as HBoxContainer
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultTicketsHBox") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultTicketsHBox") as HBoxContainer
)
@onready var result_ticket_number_label: Label = (
	$ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultTicketsHBox/ResultTicketNumberLabel") as Label
	if $ResultOverlay/CenterContainer.get_node_or_null("ResultContentVBox/ResultTicketsHBox/ResultTicketNumberLabel") != null
	else $ResultOverlay/CenterContainer.get_node_or_null("ResultTicketsHBox/ResultTicketNumberLabel") as Label
)
var _can_dismiss_result: bool = false
var _result_title: Label = null
var _result_reason: Label = null

# Recursos y Escena de Carta
var card_ui_scene = preload("res://scenes/minigames/arcane_card_ui.tscn")
var player_card_nodes: Array[ArcaneCardUI] = []
var bot_card_nodes: Array[ArcaneCardUI] = []

func _ready() -> void:
	btn_discard.pressed.connect(_on_discard_pressed)
	btn_keep_all.pressed.connect(_on_keep_all_pressed)
	btn_continue_bet.pressed.connect(_on_continue_bet_pressed)
	btn_fold.pressed.connect(_on_fold_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	if btn_no_gold_exit:
		btn_no_gold_exit.pressed.connect(_on_exit_pressed)
	if result_overlay:
		result_overlay.gui_input.connect(_on_result_overlay_gui_input)
	guide = PokerGuide.new()
	guide.name = "PokerGuide"
	main_layout.add_sibling(guide)
	guide.raise_pressed.connect(_on_raise_bet_pressed)
	tutorial = PokerTutorial.new()
	tutorial.name = "PokerTutorial"
	add_child(tutorial)
	tutorial.closed.connect(func(): GameSettings.mark_seen("poker_tutorial"))
	btn_rules.pressed.connect(tutorial.open)
	UIStyle.button(btn_rules, UIStyle.PURPLE, 21)
	UIStyle.button(btn_discard, UIStyle.GOLD, 25)
	UIStyle.button(btn_keep_all, UIStyle.BLUE, 25)
	UIStyle.button(btn_continue_bet, UIStyle.GREEN, 25)
	UIStyle.button(btn_fold, Color("b3323c"), 25)
	_setup_result_texts()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _refresh_static_texts())
	_refresh_static_texts()

## Título y motivo del resultado: sin esto solo se veía un número
func _setup_result_texts() -> void:
	_result_title = PokerGuide.make_label("", 72)
	_result_reason = PokerGuide.make_label("", 32, Color(0.95, 0.97, 1.0))
	var hint := PokerGuide.make_label(tr("Toca para continuar"), 22, Color(0.7, 0.75, 0.88))
	for l in [_result_title, _result_reason, hint]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
		l.add_theme_constant_override("outline_size", 10)
		result_content_box.add_child(l)
	result_content_box.move_child(_result_title, 0)
	result_content_box.move_child(_result_reason, 1)

func _get_hand_badge_text(eval: Dictionary) -> String:
	match eval.get("rank", -1):
		PokerRules.HandRank.THREE_OF_A_KIND:
			return "[color=#ffd700]👑 %s[/color]" % _get_hand_name(eval).to_upper()
		PokerRules.HandRank.STRAIGHT:
			return "[color=#64b5f6]⚔️ %s[/color]" % _get_hand_name(eval).to_upper()
		PokerRules.HandRank.PAIR:
			return "[color=#81c784]👥 %s[/color]" % _get_hand_name(eval).to_upper()
		PokerRules.HandRank.HIGH_CARD:
			return "[color=#e0e0e0]🃏 %s[/color]" % _get_hand_name(eval).to_upper()
		_:
			return ""

## Nombre legible y traducido: "Pareja de 5", "Escalera 4-5-6"...
func _get_hand_name(eval: Dictionary) -> String:
	var t: Array = eval["score_tiebreaker"]
	match int(eval["rank"]):
		PokerRules.HandRank.THREE_OF_A_KIND:
			return tr("Trío de %d") % t[0]
		PokerRules.HandRank.STRAIGHT:
			return tr("Escalera %d-%d-%d") % [t[2], t[1], t[0]]
		PokerRules.HandRank.PAIR:
			return tr("Pareja de %d") % t[0]
	return tr("Carta alta %d") % t[0]

func _update_hand_displays(show_bot: bool = false) -> void:
	if not player_hand.is_empty():
		var p_eval = PokerRules.evaluate_hand(player_hand)
		guide.set_hand(int(p_eval["rank"]))
		if player_hand_label:
			player_hand_label.text = "[center]%s  %s[/center]" % [tr("Tu mano:"), _get_hand_badge_text(p_eval)]
			
	var bot_text: String = "[color=#9aa6bd]%s[/color]" % tr("cartas ocultas")
	if show_bot and not bot_hand.is_empty():
		bot_text = _get_hand_badge_text(PokerRules.evaluate_hand(bot_hand))
	bot_hand_label.text = "[center][color=#e080f2]%s[/color]  %s[/center]" % [tr("Rival:"), bot_text]

func _refresh_static_texts() -> void:
	if title_label: title_label.text = tr("🔮 POKER ARCANO")
	if btn_rules: btn_rules.text = tr("¿Cómo se juega?")
	if btn_keep_all: btn_keep_all.text = tr("Quedarme así")
	if btn_continue_bet: btn_continue_bet.text = tr("Jugar mi mano")
	if btn_fold: btn_fold.text = tr("Retirarme")
	if no_gold_overlay:
		var ng_title: Label = no_gold_overlay.get_node_or_null("CardPanel/Margin/VBox/TitleLabel")
		if ng_title: ng_title.text = tr("🔮 POKER ARCANO")
		var ng_sub: Label = no_gold_overlay.get_node_or_null("CardPanel/Margin/VBox/SubtitleLabel")
		if ng_sub: ng_sub.text = tr("Oro Insuficiente")
		var ng_desc: Label = no_gold_overlay.get_node_or_null("CardPanel/Margin/VBox/DescLabel")
		if ng_desc: ng_desc.text = tr("Se requieren al menos 10 de oro para apostar.")
		var ng_btn: Button = no_gold_overlay.get_node_or_null("CardPanel/Margin/VBox/BtnNoGoldExit")
		if ng_btn: ng_btn.text = tr("Continuar")
		
	if current_state != State.INIT:
		_update_bet_ui()
		_update_discard_button_state()
		if current_state == State.ROUND_START or current_state == State.PLAYER_DISCARD:
			_update_hand_displays(false)
			_update_discard_status_hint()

func _calculate_tier_bets() -> Array[int]:
	var bets: Array[int] = []
	for i in range(BET_TIERS.size()):
		var amt: int = int(round(float(player_total_gold) * BET_TIERS[i]))
		if i > 0 and amt <= bets[i - 1] and bets[i - 1] < player_total_gold:
			amt = bets[i - 1] + 1
		amt = clampi(amt, 1, player_total_gold)
		bets.append(amt)
	return bets

## Inicia la partida rápida de Ronda Única
func start_poker(player_gold: int, pact_active: bool = false, hard_mode: bool = false) -> void:
	is_pact_active = pact_active
	is_hard_mode = hard_mode
	player_total_gold = player_gold
	final_gold_reward = 0
	final_chips_reward = 0
	final_tickets_reward = 0
	current_bet_tier_idx = 0
	visible = true
	if result_overlay:
		result_overlay.visible = false
	_refresh_static_texts()
	
	# Condición de entrada: Se requieren al menos 10 para apostar
	if player_gold < 10:
		current_state = State.GAME_OVER
		if main_layout:
			main_layout.visible = false
		guide.visible = false
		if no_gold_overlay:
			no_gold_overlay.visible = true
			if no_gold_amount_label:
				no_gold_amount_label.text = tr("Tu oro: %d (Mínimo: 10)") % player_gold
		return

	if main_layout:
		main_layout.visible = true
	if no_gold_overlay:
		no_gold_overlay.visible = false

	# Jugador tiene 10 o más: calcular escala de apuestas y activar partida
	_tier_bets = _calculate_tier_bets()
	current_bet_tier_idx = 0
	current_gold_bet = _tier_bets[0]
	
	bot_cards_container.visible = true
	player_cards_container.visible = true
	_update_bet_ui()
	
	_set_action_panels(false, false, false, false)
	_start_single_round()
	if not GameSettings.was_seen("poker_tutorial"):
		tutorial.open()

func _start_single_round() -> void:
	current_state = State.ROUND_START
	
	# Baraja y reparto
	deck = PokerRules.create_deck()
	PokerRules.shuffle_deck(deck)
	
	player_hand.clear()
	bot_hand.clear()
	for i in range(3):
		player_hand.append(deck.pop_back())
		bot_hand.append(deck.pop_back())
		
	_spawn_or_update_cards()
	_update_hand_displays(false)
	_update_discard_status_hint()
	
	current_state = State.PLAYER_DISCARD
	guide.set_step(0)
	_mark_suggested_cards()
	_set_action_panels(true, false, false, false)
	_update_discard_button_state()
	_update_bet_ui()

## Consejo según la mano, siempre diciendo qué tocar
func _update_discard_status_hint() -> void:
	if player_hand.size() != 3:
		return
	var eval = PokerRules.evaluate_hand(player_hand)
	var tip: String = "Toca hasta 2 cartas para cambiarlas y buscar algo mejor."
	match eval["rank"]:
		PokerRules.HandRank.THREE_OF_A_KIND:
			tip = "¡Tienes la mejor jugada! Pulsa Quedarme así."
		PokerRules.HandRank.STRAIGHT:
			tip = "¡Muy buena mano! Pulsa Quedarme así."
		PokerRules.HandRank.PAIR:
			tip = "Ya tienes pareja. Toca la carta suelta y cámbiala para buscar un trío."
		_:
			if PokerRules.get_bot_discard_indices(player_hand).size() == 1:
				tip = "Tienes 2 números seguidos. Cambia la otra carta para buscar escalera."
	status_label.text = tr(tip)

## Marca las cartas que conviene cambiar (misma lógica que usa el rival)
func _mark_suggested_cards() -> void:
	var idx: Array[int] = PokerRules.get_bot_discard_indices(player_hand)
	for i in range(player_card_nodes.size()):
		player_card_nodes[i].set_suggested(idx.has(i))

func _clear_suggested_cards() -> void:
	for node in player_card_nodes:
		node.set_suggested(false)

func _spawn_or_update_cards() -> void:
	for c in bot_card_nodes:
		if is_instance_valid(c):
			c.queue_free()
	bot_card_nodes.clear()
	
	for i in range(3):
		var card_ui: ArcaneCardUI = card_ui_scene.instantiate()
		bot_cards_container.add_child(card_ui)
		card_ui.set_card_data(bot_hand[i], false, false)
		bot_card_nodes.append(card_ui)
		
	for c in player_card_nodes:
		if is_instance_valid(c):
			c.queue_free()
	player_card_nodes.clear()
	
	for i in range(3):
		var card_ui: ArcaneCardUI = card_ui_scene.instantiate()
		player_cards_container.add_child(card_ui)
		card_ui.set_card_data(player_hand[i], true, true)
		card_ui.clicked.connect(_on_player_card_clicked)
		player_card_nodes.append(card_ui)

	UIMotion.enter_all(bot_card_nodes, 0.05, 0.08, Vector2(0, -160), 0.6)
	UIMotion.enter_all(player_card_nodes, 0.25, 0.08, Vector2(0, 160), 0.6)

func _on_player_card_clicked(card_ui: ArcaneCardUI) -> void:
	if current_state != State.PLAYER_DISCARD:
		return
		
	var sel = 0
	for node in player_card_nodes:
		if node.is_selected:
			sel += 1
			
	if not card_ui.is_selected and sel >= 2:
		status_label.text = tr("Solo puedes cambiar 2 cartas.")
		return
		
	card_ui.toggle_selected()
	_update_discard_button_state()

func _update_discard_button_state() -> void:
	var sel = 0
	for node in player_card_nodes:
		if node.is_selected:
			sel += 1
			
	btn_discard.disabled = (sel == 0)
	if sel > 0:
		btn_discard.text = tr("Cambiar 1 carta") if sel == 1 else tr("Cambiar %d cartas") % sel
	else:
		btn_discard.text = tr("Toca una carta")

func _on_discard_pressed() -> void:
	if current_state != State.PLAYER_DISCARD:
		return
	_clear_suggested_cards()
		
	var discarded = 0
	for i in range(player_card_nodes.size()):
		var node = player_card_nodes[i]
		if node.is_selected:
			discarded += 1
			player_hand[i] = deck.pop_back()
			node.set_card_data(player_hand[i], true, false)
			node.set_selected(false)
			node.scale = Vector2.ZERO
			var tw := node.create_tween()
			tw.tween_property(node, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			node.is_interactive = false
			
	if discarded > 0 and SoundManager:
		SoundManager.play_card()
		
	_update_hand_displays(false)
	status_label.text = tr("Ahora tienes: %s. Turno del rival...") % _get_hand_name(PokerRules.evaluate_hand(player_hand))
	
	_execute_bot_discard()

func _on_keep_all_pressed() -> void:
	if current_state != State.PLAYER_DISCARD:
		return
	_clear_suggested_cards()
		
	for node in player_card_nodes:
		node.set_selected(false)
		node.is_interactive = false
		
	status_label.text = tr("Te quedas con tus cartas. Turno del rival...")
	_execute_bot_discard()

func _execute_bot_discard() -> void:
	current_state = State.BOT_DISCARD
	_set_action_panels(false, false, false, false)
	_update_bet_ui()
	
	var bot_discards = PokerRules.get_bot_discard_indices(bot_hand)
	for idx in bot_discards:
		bot_hand[idx] = deck.pop_back()
		bot_card_nodes[idx].set_card_data(bot_hand[idx], false, false)
		
	var timer := get_tree().create_timer(1.3)
	timer.timeout.connect(func():
		current_state = State.BETTING
		var bot_text: String = tr("El rival se quedó con sus cartas.")
		if bot_discards.size() > 0:
			bot_text = tr("El rival cambió %d carta(s).") % bot_discards.size()
		status_label.text = bot_text + "\n" + tr("¿Crees que tu mano gana?")
		guide.set_step(1)
		_set_action_panels(false, true, false, false)
		_update_bet_ui()
	)

## Premio si ganas con la apuesta actual. El nivel de apuesta multiplica fichas (1x a 5x)
func _get_win_rewards() -> Dictionary:
	var per_tier: int = 1
	var tickets: int = 1
	if is_hard_mode and is_pact_active:
		per_tier = 4
		tickets = 3
	elif is_hard_mode or is_pact_active:
		per_tier = 2
		tickets = 2
	return {
		"gold": int(round(float(current_gold_bet) * 2.1)),
		"chips": (current_bet_tier_idx + 1) * per_tier,
		"tickets": tickets
	}

func _get_fold_loss() -> int:
	return maxi(1, int(round(float(current_gold_bet) * 0.5)))

func _update_bet_ui() -> void:
	var has_next: bool = current_bet_tier_idx < BET_TIERS.size() - 1
	guide.set_stakes(player_total_gold, current_gold_bet, _tier_bets[current_bet_tier_idx + 1] if has_next else 0, _get_win_rewards(), _get_fold_loss())
	guide.set_raise_enabled(has_next and (current_state == State.PLAYER_DISCARD or current_state == State.BETTING))

func _on_raise_bet_pressed() -> void:
	if current_state != State.PLAYER_DISCARD and current_state != State.BETTING:
		return
	if current_bet_tier_idx >= BET_TIERS.size() - 1:
		return
		
	current_bet_tier_idx += 1
	current_gold_bet = _tier_bets[current_bet_tier_idx]
	_update_bet_ui()
	guide.pulse_stakes()
	if SoundManager:
		SoundManager.play_card()

func _on_continue_bet_pressed() -> void:
	if current_state != State.BETTING:
		return
		
	_set_action_panels(false, false, false, false)
	guide.set_raise_enabled(false)
	status_label.text = tr("Esperando al rival...")
	
	var timer := get_tree().create_timer(0.7)
	timer.timeout.connect(func():
		var bot_continues = PokerRules.bot_decide_bet(bot_hand)
		if bot_continues:
			status_label.text = tr("El rival también juega. ¡Se destapan las cartas!")
			_execute_showdown()
		else:
			status_label.text = ""
			var end_timer := get_tree().create_timer(0.4)
			end_timer.timeout.connect(func():
				_resolve_final_game(true, false, tr("El rival se retiró: ganas sin mostrar cartas"))
			)
	)

func _on_fold_pressed() -> void:
	if current_state != State.BETTING:
		return
		
	_set_action_panels(false, false, false, false)
	guide.set_raise_enabled(false)
	status_label.text = ""
	var end_timer := get_tree().create_timer(0.3)
	end_timer.timeout.connect(func():
		current_state = State.GAME_OVER
		final_gold_reward = -_get_fold_loss()
		final_chips_reward = 0
		final_tickets_reward = 0
		_set_result_text(tr("TE RETIRASTE"), Color(0.85, 0.88, 0.95), tr("Pierdes solo la mitad de tu apuesta"))
		_show_result_overlay(final_gold_reward, final_chips_reward, final_tickets_reward)
	)

func _execute_showdown() -> void:
	current_state = State.SHOWDOWN
	guide.set_step(2)
	guide.set_raise_enabled(false)
	
	for node in bot_card_nodes:
		node.set_face_up(true, true)
		
	var p_eval = PokerRules.evaluate_hand(player_hand)
	var b_eval = PokerRules.evaluate_hand(bot_hand)
	
	_update_hand_displays(true)
	
	var comp = PokerRules.compare_evaluated_hands(p_eval, b_eval)
	# Pausa para poder comparar las dos manos antes del resultado
	var reason: String = tr("Tú: %s   -   Rival: %s") % [_get_hand_name(p_eval), _get_hand_name(b_eval)]
	var showdown_timer := get_tree().create_timer(0.5)
	showdown_timer.timeout.connect(func(): status_label.text = reason)
	var result_timer := get_tree().create_timer(2.2)
	result_timer.timeout.connect(func(): _resolve_final_game(comp > 0, comp == 0, reason))

func _set_result_text(title: String, color: Color, reason: String) -> void:
	_result_title.text = title
	_result_title.add_theme_color_override("font_color", color)
	_result_reason.text = reason

func _shake_ui(intensity: float = 4.0, duration: float = 0.18) -> void:
	var layout := get_node_or_null("MainLayout") as Control
	if not layout:
		return
	var base_pos := layout.position
	var tw := create_tween()
	var steps := 4
	var step_dur := duration / float(steps)
	for i in range(steps):
		var decay := 1.0 - (float(i) / float(steps))
		var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * intensity * decay
		tw.tween_property(layout, "position", base_pos + offset, step_dur)
	tw.tween_property(layout, "position", base_pos, step_dur)

func _resolve_final_game(player_won: bool, is_tie: bool, reason: String = "") -> void:
	current_state = State.GAME_OVER
	guide.set_raise_enabled(false)
	_set_action_panels(false, false, false, false)
	status_label.text = ""
	
	if player_won:
		if SoundManager:
			SoundManager.play_victory()
		_shake_ui(3.0, 0.2)
		var win: Dictionary = _get_win_rewards()
		final_gold_reward = win["gold"]
		final_chips_reward = win["chips"]
		final_tickets_reward = win["tickets"]
		_set_result_text(tr("¡GANASTE!"), Color(0.35, 0.95, 0.45), reason)
	elif is_tie:
		_set_result_text(tr("EMPATE"), Color(1.0, 0.88, 0.4), reason + "\n" + tr("Conservas tu apuesta"))
		final_gold_reward = 0
		final_chips_reward = 0
		final_tickets_reward = 0
	else:
		if SoundManager:
			SoundManager.play_hit()
			SoundManager.vibrate_medium()
		_shake_ui(5.0, 0.22)
		final_gold_reward = -current_gold_bet
		_set_result_text(tr("PERDISTE"), Color(1.0, 0.42, 0.42), reason)
		final_chips_reward = 0
		final_tickets_reward = 0
		
	_show_result_overlay(final_gold_reward, final_chips_reward, final_tickets_reward)

func _show_result_overlay(amount: int, chips: int = 0, tickets: int = 0) -> void:
	_can_dismiss_result = false
	if not result_overlay or not result_number_label:
		_on_exit_pressed()
		return
		
	result_overlay.modulate.a = 1.0
	result_overlay.visible = true
	
	if amount > 0:
		result_number_label.text = "+%d" % amount
		result_number_label.add_theme_color_override("font_color", Color(0.28, 0.92, 0.4))
	elif amount < 0:
		result_number_label.text = "-%d" % abs(amount)
		result_number_label.add_theme_color_override("font_color", Color(0.96, 0.28, 0.28))
	else:
		result_number_label.text = "0"
		result_number_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
		
	if result_chips_hbox:
		if chips > 0:
			result_chips_hbox.visible = true
			if result_chip_number_label:
				result_chip_number_label.text = "+%d" % chips
		else:
			result_chips_hbox.visible = false
			
	if result_tickets_hbox:
		if tickets > 0:
			result_tickets_hbox.visible = true
			if result_ticket_number_label:
				result_ticket_number_label.text = "+%d" % tickets
		else:
			result_tickets_hbox.visible = false
			
	var anim_target = result_content_box if result_content_box else result_hbox
	if anim_target:
		anim_target.pivot_offset = anim_target.size / 2.0
		anim_target.scale = Vector2(0.35, 0.35)
		var tw := create_tween()
		tw.tween_property(anim_target, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
	var timer := get_tree().create_timer(0.3)
	timer.timeout.connect(func():
		_can_dismiss_result = true
	)

func _dismiss_result() -> void:
	if not result_overlay or not result_overlay.visible:
		return
	_can_dismiss_result = false
	result_overlay.visible = false
	_on_exit_pressed()

func _on_result_overlay_gui_input(event: InputEvent) -> void:
	if not _can_dismiss_result or not result_overlay.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		_dismiss_result()

func _unhandled_input(event: InputEvent) -> void:
	if result_overlay and result_overlay.visible and _can_dismiss_result:
		if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_dismiss_result()

func _on_exit_pressed() -> void:
	visible = false
	poker_finished.emit(final_gold_reward, final_chips_reward, final_tickets_reward)

func _set_action_panels(disc: bool, bet: bool, _nxt: bool, ext: bool) -> void:
	discard_controls.visible = disc
	betting_controls.visible = bet
	exit_button.visible = ext
