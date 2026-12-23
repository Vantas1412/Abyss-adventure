class_name ArcanePoker
extends Control

## ArcanePoker
## Minijuego Poker Arcano en modalidad de Ronda Única Decisiva.

signal poker_finished(gold_change: int, chips_change: int, tickets_change: int)

const RULES_DESC_ES: String = "Se juega con 3 cartas de 4 palos arcanos (valores 1 al 10).\nEl objetivo es vencer la mano del rival.\n\nJerarquía de Manos (de mejor a peor):"
const RULES_DESC_EN: String = "Played with 3 cards from 4 arcane suits (values 1 to 10).\nThe goal is to beat the opponent's hand.\n\nHand Rankings (best to worst):"

const RULES_RANKS_ES: String = "👑 [color=#ffd700][b]1. TRÍO[/b][/color]\n3 cartas del mismo número (ej: 7-7-7).\n¡La jugada más poderosa!\n\n⚔️ [color=#64b5f6][b]2. ESCALERA[/b][/color]\n3 cartas consecutivas (ej: 4-5-6 o 8-9-10).\n\n👥 [color=#81c784][b]3. PAREJA[/b][/color]\n2 cartas del mismo número (ej: 9-9-3).\n\n🃏 [color=#e0e0e0][b]4. CARTA ALTA[/b][/color]\nSin combinaciones. Gana la carta de mayor valor."

const RULES_RANKS_EN: String = "👑 [color=#ffd700][b]1. THREE OF A KIND[/b][/color]\n3 cards of the same rank (e.g. 7-7-7).\nThe most powerful hand!\n\n⚔️ [color=#64b5f6][b]2. STRAIGHT[/b][/color]\n3 consecutive cards (e.g. 4-5-6 or 8-9-10).\n\n👥 [color=#81c784][b]3. PAIR[/b][/color]\n2 cards of the same rank (e.g. 9-9-3).\n\n🃏 [color=#e0e0e0][b]4. HIGH CARD[/b][/color]\nNo combinations. Highest value card wins."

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
const BET_TIER_NAMES: Array[String] = ["15%", "25%", "35%", "45%", "80%"]
var current_bet_tier_idx: int = 0
var _tier_bets: Array[int] = []
var pot: int = 0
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
@onready var round_label: Label = $MainLayout/Header/RoundLabel
@onready var btn_rules: Button = $MainLayout/Header/BtnRules
@onready var bot_chips_label: Label = $MainLayout/BotSection/BotInfo/BotChipsLabel
@onready var bot_hand_label: Control = $MainLayout/BotSection/BotInfo/BotHandLabel
@onready var pot_panel: Control = $MainLayout/CenterSection/PotPanel
@onready var pot_title: Label = $MainLayout/CenterSection/PotPanel/PotHBox/PotTitle
@onready var pot_label: Label = $MainLayout/CenterSection/PotPanel/PotHBox/PotLabel
@onready var status_label: Label = $MainLayout/CenterSection/StatusLabel
@onready var player_chips_label: Label = $MainLayout/PlayerSection/PlayerInfo/PlayerChipsLabel
@onready var player_hand_label: RichTextLabel = $MainLayout/PlayerSection/PlayerInfo/PlayerHandLabel
@onready var player_gold_label: Label = $MainLayout/PlayerSection/PlayerInfo/BalanceBox/PlayerGoldLabel
@onready var bet_title: Label = $MainLayout/PlayerSection/PlayerInfo/BetBox/BetTitle
@onready var gold_bet_label: Label = $MainLayout/PlayerSection/PlayerInfo/BetBox/GoldBetLabel
@onready var btn_raise_bet: Button = $MainLayout/PlayerSection/PlayerInfo/BtnRaiseBet
@onready var hand_hint_label: Label = $MainLayout/PlayerSection/HandHintLabel

# Modal de Reglas
@onready var rules_modal: Panel = $RulesModal
@onready var btn_close_rules: Button = $RulesModal/RulesMargin/RulesVBox/BtnCloseRules

# Controles y Botones
@onready var discard_controls: HBoxContainer = $MainLayout/ActionSection/DiscardControls
@onready var btn_discard: Button = $MainLayout/ActionSection/DiscardControls/BtnDiscard
@onready var btn_keep_all: Button = $MainLayout/ActionSection/DiscardControls/BtnKeepAll

@onready var betting_controls: HBoxContainer = $MainLayout/ActionSection/BettingControls
@onready var btn_continue_bet: Button = $MainLayout/ActionSection/BettingControls/BtnContinueBet
@onready var btn_fold: Button = $MainLayout/ActionSection/BettingControls/BtnFold

@onready var next_round_button: Button = $MainLayout/ActionSection/BtnNextRound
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

# Recursos y Escena de Carta
var card_ui_scene = preload("res://scenes/minigames/arcane_card_ui.tscn")
var coin_texture: Texture2D = preload("res://sprites/ui/Coin.png")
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
	if btn_raise_bet:
		btn_raise_bet.pressed.connect(_on_raise_bet_pressed)
	if btn_rules:
		btn_rules.pressed.connect(func(): rules_modal.visible = true)
	if btn_close_rules:
		btn_close_rules.pressed.connect(func(): rules_modal.visible = false)
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _refresh_static_texts())
	_refresh_static_texts()

func _get_hand_badge_text(eval: Dictionary) -> String:
	match eval.get("rank", -1):
		PokerRules.HandRank.THREE_OF_A_KIND:
			return "[color=#ffd700]👑 %s[/color]" % tr(eval.get("rank_name", "Trío")).to_upper()
		PokerRules.HandRank.STRAIGHT:
			return "[color=#64b5f6]⚔️ %s[/color]" % tr(eval.get("rank_name", "Escalera")).to_upper()
		PokerRules.HandRank.PAIR:
			return "[color=#81c784]👥 %s[/color]" % tr(eval.get("rank_name", "Pareja")).to_upper()
		PokerRules.HandRank.HIGH_CARD:
			return "[color=#e0e0e0]🃏 %s[/color]" % tr(eval.get("rank_name", "Carta Alta")).to_upper()
		_:
			return ""

func _update_hand_displays(show_bot: bool = false) -> void:
	if not player_hand.is_empty():
		var p_eval = PokerRules.evaluate_hand(player_hand)
		if player_hand_label:
			player_hand_label.text = _get_hand_badge_text(p_eval)
			
	if bot_hand_label:
		if show_bot and not bot_hand.is_empty():
			var b_eval = PokerRules.evaluate_hand(bot_hand)
			if bot_hand_label is RichTextLabel:
				bot_hand_label.text = "[right]%s[/right]" % _get_hand_badge_text(b_eval)
			else:
				bot_hand_label.text = tr(b_eval.get("rank_name", "")).to_upper()
		else:
			if bot_hand_label is RichTextLabel:
				bot_hand_label.text = "[right][color=#788898]❓ %s[/color][/right]" % tr("OCULTA")
			else:
				bot_hand_label.text = "❓ " + tr("OCULTA")

func _refresh_static_texts() -> void:
	var is_en: bool = (LocalizationManager and (LocalizationManager.is_english() if LocalizationManager.has_method("is_english") else (LocalizationManager.get_current_locale() == "en" if LocalizationManager.has_method("get_current_locale") else LocalizationManager.current_language == "en")))
	if title_label: title_label.text = tr("🔮 POKER ARCANO")
	if btn_rules: btn_rules.text = tr("❓ Reglas")
	if btn_keep_all: btn_keep_all.text = tr("Quedarse")
	if btn_continue_bet: btn_continue_bet.text = tr("Igualar")
	if btn_fold: btn_fold.text = tr("Retirarse")
	if pot_title: pot_title.text = tr("POZO")
	if bet_title: bet_title.text = tr("Apuesta:")
	if btn_raise_bet:
		btn_raise_bet.text = "+5"
		btn_raise_bet.icon = coin_texture
		btn_raise_bet.expand_icon = true
		btn_raise_bet.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if bot_chips_label: bot_chips_label.text = tr("🤖 Rival")
	if player_chips_label: player_chips_label.text = tr("👤 Tú")
	if btn_close_rules: btn_close_rules.text = tr("¡Entendido, a Jugar!")
	
	if rules_modal:
		var rules_title: Label = rules_modal.get_node_or_null("RulesMargin/RulesVBox/RulesTitle")
		if rules_title: rules_title.text = tr("📜 REGLAS DEL POKER ARCANO")
		var rules_desc: Label = rules_modal.get_node_or_null("RulesMargin/RulesVBox/RulesDesc")
		if rules_desc: rules_desc.text = RULES_DESC_EN if is_en else RULES_DESC_ES
		var rules_rank_list: RichTextLabel = rules_modal.get_node_or_null("RulesMargin/RulesVBox/RankList")
		if rules_rank_list: rules_rank_list.text = RULES_RANKS_EN if is_en else RULES_RANKS_ES
		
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
		_update_pot_label()
		_update_bet_ui()
		_update_discard_button_state()
		if current_state == State.ROUND_START or current_state == State.PLAYER_DISCARD:
			round_label.text = tr("MANO ÚNICA")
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
	pot = int(round(float(current_gold_bet) * 2.1)) # Pozo con premio x2.1
	
	bot_cards_container.visible = true
	player_cards_container.visible = true
	if btn_raise_bet:
		btn_raise_bet.visible = true
		
	round_label.text = tr("MANO ÚNICA")
	_update_bet_ui()
	_update_pot_label()
	
	_set_action_panels(false, false, false, false)
	_start_single_round()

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
	_set_action_panels(true, false, false, false)
	_update_discard_button_state()
	_update_bet_ui()

func _update_discard_status_hint() -> void:
	if player_hand.size() != 3:
		status_label.text = tr("Elige hasta 2 cartas para cambiar o quédate")
		return
		
	var eval = PokerRules.evaluate_hand(player_hand)
	match eval["rank"]:
		PokerRules.HandRank.THREE_OF_A_KIND:
			status_label.text = tr("¡Trío! Te recomendamos quedarte")
		PokerRules.HandRank.STRAIGHT:
			status_label.text = tr("¡Escalera! Te recomendamos quedarte")
		PokerRules.HandRank.PAIR:
			status_label.text = tr("Pareja: cambia la 3ª carta para buscar Trío")
		PokerRules.HandRank.HIGH_CARD:
			var vals: Array[int] = [int(player_hand[0]["value"]), int(player_hand[1]["value"]), int(player_hand[2]["value"])]
			vals.sort()
			if (vals[0] + 1 == vals[1]) or (vals[1] + 1 == vals[2]):
				status_label.text = tr("Posible escalera: cambia la carta restante")
			else:
				status_label.text = tr("Elige hasta 2 cartas para cambiar o quédate")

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
		status_label.text = tr("Máximo 2 cartas a cambiar.")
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
		btn_discard.text = tr("Cambiar (%d)") % sel
	else:
		btn_discard.text = tr("Cambiar")

func _on_discard_pressed() -> void:
	if current_state != State.PLAYER_DISCARD:
		return
		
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
	status_label.text = tr("Cambiaste %d carta(s). Turno del rival...") % discarded
	
	_execute_bot_discard()

func _on_keep_all_pressed() -> void:
	if current_state != State.PLAYER_DISCARD:
		return
		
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
		
	var bot_text = tr("El rival cambió %d carta(s).") % bot_discards.size() if bot_discards.size() > 0 else tr("El rival se quedó con sus cartas.")
	status_label.text = bot_text + " " + tr("¿Igualar o Retirarse?")
	
	var timer := get_tree().create_timer(0.7)
	timer.timeout.connect(func():
		current_state = State.BETTING
		_set_action_panels(false, true, false, false)
		_update_bet_ui()
	)

func _update_bet_ui() -> void:
	if player_gold_label:
		player_gold_label.text = str(player_total_gold)
	if gold_bet_label:
		var tier_name: String = BET_TIER_NAMES[current_bet_tier_idx] if current_bet_tier_idx < BET_TIER_NAMES.size() else "15%"
		gold_bet_label.text = "%d (%s)" % [current_gold_bet, tier_name]
	if btn_raise_bet:
		var has_next: bool = current_bet_tier_idx < BET_TIERS.size() - 1
		var can_raise: bool = has_next and (current_state == State.PLAYER_DISCARD or current_state == State.BETTING)
		btn_raise_bet.disabled = not can_raise
		if has_next:
			btn_raise_bet.text = tr("Subir (%s)") % BET_TIER_NAMES[current_bet_tier_idx + 1]
		else:
			btn_raise_bet.text = tr("Máx (80%)")

func _on_raise_bet_pressed() -> void:
	if current_state != State.PLAYER_DISCARD and current_state != State.BETTING:
		return
	if current_bet_tier_idx >= BET_TIERS.size() - 1:
		status_label.text = tr("Apuesta máxima alcanzada (80% - %d oro)") % current_gold_bet
		_update_bet_ui()
		return
		
	current_bet_tier_idx += 1
	current_gold_bet = _tier_bets[current_bet_tier_idx]
	pot = int(round(float(current_gold_bet) * 2.1))
	_update_pot_label()
	_update_bet_ui()
	
	if SoundManager:
		SoundManager.play_card()
		
	if current_bet_tier_idx >= BET_TIERS.size() - 1:
		status_label.text = tr("Apuesta máxima alcanzada (80% - %d oro)") % current_gold_bet
	else:
		status_label.text = tr("Apuesta subida a %s (%d oro)") % [BET_TIER_NAMES[current_bet_tier_idx], current_gold_bet]
	
	# Animación de pulso en el pozo
	if pot_panel:
		var tw := create_tween()
		tw.tween_property(pot_panel, "scale", Vector2(1.15, 1.15), 0.1).set_trans(Tween.TRANS_BACK)
		tw.tween_property(pot_panel, "scale", Vector2.ONE, 0.1)

func _on_continue_bet_pressed() -> void:
	if current_state != State.BETTING:
		return
		
	_set_action_panels(false, false, false, false)
	if btn_raise_bet:
		btn_raise_bet.disabled = true
	status_label.text = tr("Esperando al rival...")
	
	var timer := get_tree().create_timer(0.7)
	timer.timeout.connect(func():
		var bot_continues = PokerRules.bot_decide_bet(bot_hand)
		if bot_continues:
			status_label.text = tr("¡El rival iguala! Revelando cartas...")
			_execute_showdown()
		else:
			status_label.text = ""
			var end_timer := get_tree().create_timer(0.4)
			end_timer.timeout.connect(func():
				_resolve_final_game(true, false)
			)
	)

func _on_fold_pressed() -> void:
	if current_state != State.BETTING:
		return
		
	_set_action_panels(false, false, false, false)
	if btn_raise_bet:
		btn_raise_bet.disabled = true
	status_label.text = ""
	var end_timer := get_tree().create_timer(0.3)
	end_timer.timeout.connect(func():
		current_state = State.GAME_OVER
		final_gold_reward = -maxi(1, int(round(float(current_gold_bet) * 0.5)))
		final_chips_reward = 0
		final_tickets_reward = 0
		_show_result_overlay(final_gold_reward, final_chips_reward, final_tickets_reward)
	)

func _execute_showdown() -> void:
	current_state = State.SHOWDOWN
	if btn_raise_bet:
		btn_raise_bet.disabled = true
	
	for node in bot_card_nodes:
		node.set_face_up(true, true)
		
	var p_eval = PokerRules.evaluate_hand(player_hand)
	var b_eval = PokerRules.evaluate_hand(bot_hand)
	
	_update_hand_displays(true)
	
	var comp = PokerRules.compare_evaluated_hands(p_eval, b_eval)
	var showdown_timer := get_tree().create_timer(0.65)
	showdown_timer.timeout.connect(func():
		status_label.text = ""
		if comp > 0:
			_resolve_final_game(true, false)
		elif comp < 0:
			_resolve_final_game(false, false)
		else:
			_resolve_final_game(false, true)
	)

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

func _resolve_final_game(player_won: bool, is_tie: bool) -> void:
	current_state = State.GAME_OVER
	if btn_raise_bet:
		btn_raise_bet.disabled = true
	_set_action_panels(false, false, false, false)
	status_label.text = ""
	
	if player_won:
		if SoundManager:
			SoundManager.play_victory()
		_shake_ui(3.0, 0.2)
		final_gold_reward = int(round(float(current_gold_bet) * 2.1))
		
		# Multiplicador según el nivel de apuesta alcanzado:
		# Tier 0 (15%): 1x | Tier 1 (25%): 2x | Tier 2 (35%): 3x | Tier 3 (45%): 4x | Tier 4 (80%): 5x
		var tier_multiplier: int = current_bet_tier_idx + 1
		
		if is_hard_mode:
			if is_pact_active:
				# Modo difícil + pacto activado: de 4 a 20 fichas (4 * tier) con 3 tickets
				final_chips_reward = tier_multiplier * 4
				final_tickets_reward = 3
			else:
				# Modo difícil: de 2 a 10 fichas (2 * tier) con 2 tickets
				final_chips_reward = tier_multiplier * 2
				final_tickets_reward = 2
		else:
			if is_pact_active:
				# Modo normal con pacto: de 2 a 10 fichas con 2 tickets
				final_chips_reward = tier_multiplier * 2
				final_tickets_reward = 2
			else:
				# Modo normal: de 1 a 5 fichas (1 * tier) con 1 ticket
				final_chips_reward = tier_multiplier
				final_tickets_reward = 1
	elif is_tie:
		final_gold_reward = 0
		final_chips_reward = 0
		final_tickets_reward = 0
	else:
		if SoundManager:
			SoundManager.play_hit()
			SoundManager.vibrate_medium()
		_shake_ui(5.0, 0.22)
		final_gold_reward = -current_gold_bet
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

func _update_pot_label() -> void:
	if pot_label:
		pot_label.text = str(pot)

func _set_action_panels(disc: bool, bet: bool, _nxt: bool, ext: bool) -> void:
	discard_controls.visible = disc
	betting_controls.visible = bet
	next_round_button.visible = false
	exit_button.visible = ext
