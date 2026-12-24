extends CanvasLayer
class_name GameHUD

signal joystick_moved(vec: Vector2)
signal dash_requested
signal menu_button_pressed
signal restart_requested
signal card_chosen(card_id: String)
signal rerun_cards_requested
signal shop_card_purchased(card_id: String, price: int)
signal shop_rerun_requested(cost: int)
signal shop_closed
signal shop_mystery_ad_requested(card_ui: CardUI)
signal lobby_ad_requested
signal ad_card_awarded(card_id: String)
signal ad_prompt_closed
signal player_revived
signal bazaar_pack_purchased(pack_id: String, cost_type: String, cost_amount: int)
signal bazaar_rewards_claimed(total_gold: int, total_chips: int, won_cards: Array[String], won_skins: Array[String], total_tickets: int, total_black_chips: int, won_stelas: Array[String])
signal bazaar_closed
signal wardrobe_closed

@onready var virtual_joystick: TouchJoystick = $Control/VirtualJoystick
@onready var top_bar: MarginContainer = $Control/TopBar
@onready var life_bar: ModularStatBar = $Control/TopBar/VBoxInfo/LifeBar
@onready var shield_bar: ModularStatBar = $Control/TopBar/VBoxInfo/ShieldBar
@onready var enemy_tracker_row: HBoxContainer = $Control/TopBar/VBoxInfo.get_node_or_null("EnemyTrackerRow")
@onready var active_icons_container: HBoxContainer = $Control/TopBar/VBoxInfo.get_node_or_null("EnemyTrackerRow/ActiveContainer")
@onready var queue_icons_container: HBoxContainer = $Control/TopBar/VBoxInfo.get_node_or_null("EnemyTrackerRow/QueueContainer")
@onready var death_fx_container: Control = $Control.get_node_or_null("DeathFXContainer")
@onready var room_label: Label = $Control/TopBar/VBoxInfo/HBoxLabels/RoomLabel
@onready var game_over_panel: Control = $Control/GameOverPanel
@onready var revive_offer_container: Control = null
@onready var beggar_avatar: TextureRect = null
@onready var beggar_offer_label: Label = null
@onready var revive_btn: Button = $Control/GameOverPanel.find_child("ReviveButton", true, false)
@onready var restart_btn: Button = $Control/GameOverPanel.find_child("RestartButton", true, false)
@onready var fade_rect: ColorRect = $Control/FadeRect
@onready var banner_label: Label = $Control/BannerLabel
@onready var hazard_label: Label = $Control/HazardLabel
var _hazard_pulse_tween: Tween = null
@onready var time_vignette: ColorRect = _get_time_vignette_node()
var _vignette_tween: Tween = null
var _game_over_tween: Tween = null
var _game_over_idle_tween: Tween = null

const ICON_ENEMY: Texture2D = preload("res://sprites/ui/icon_enemy.png")
const ICON_MINIBOSS: Texture2D = preload("res://sprites/ui/icon_miniboss.png")
const ICON_COIN: Texture2D = preload("res://sprites/ui/Coin.png")
const ICON_FICHA: Texture2D = preload("res://sprites/ui/ficha.png")
const ICON_FICHA_NEGRA: Texture2D = preload("res://sprites/ui/ficha_negra.png")
const ICON_TICKET: Texture2D = preload("res://sprites/ui/ticket.png")
const BAZAAR_CASILLA_SCENE: PackedScene = preload("res://scenes/ui/bazaar_casilla.tscn")
const StarBurst = preload("res://scripts/effects/star_burst.gd")
const PACK_TEXTURES: Dictionary = {
	"pack_diario": preload("res://sprites/ui/packs/pack_diario.png"),
	"pack_aventurero_basico": preload("res://sprites/ui/packs/pack_basico.png"),
	"pack_aventurero_completo": preload("res://sprites/ui/packs/pack_grande.png"),
	"pack_fortuna": preload("res://sprites/ui/packs/pack_fortuna.png")
}

# Sprites para menús y controles de configuración
const TEX_MENU_PAUSE: Texture2D = preload("res://sprites/ui/menu_pause.png")
const TEX_MENU_PLAY: Texture2D = preload("res://sprites/ui/menu_play.png")
const TEX_MENU_EXIT: Texture2D = preload("res://sprites/ui/menu_exit.png")
const TEX_MENU_PREV: Texture2D = preload("res://sprites/ui/menu_previous.png")
const TEX_MENU_NEXT: Texture2D = preload("res://sprites/ui/menu_next.png")
const TEX_MENU_MUSIC: Texture2D = preload("res://sprites/ui/menu_music.png")
const TEX_MENU_SOUNDS: Texture2D = preload("res://sprites/ui/menu_sounds.png")
const TEX_MENU_VIB_ON: Texture2D = preload("res://sprites/ui/menu_vibration.png")
const TEX_MENU_VIB_OFF: Texture2D = preload("res://sprites/ui/menu_vibration off.png")
const TEX_MENU_FULL_ON: Texture2D = preload("res://sprites/ui/menu_fullscreen.png")
const TEX_MENU_FULL_OFF: Texture2D = preload("res://sprites/ui/menu_fullscreen off.png")
const TEX_MENU_PERF_ON: Texture2D = preload("res://sprites/ui/menu_rendimiento enable.png")
const TEX_MENU_PERF_OFF: Texture2D = preload("res://sprites/ui/menu_rendimiento disable.png")
const TEX_SLIDER_GRABBER: Texture2D = preload("res://sprites/ui/slider_grabber.png")

# Gacha Pool extensible para recompensas del Bazar
const GACHA_DROP_POOL: Array[Dictionary] = [
	{
		"id": "gold_10",
		"type": "gold",
		"name": "+10 Oro",
		"amount": 10,
		"rarity": "comun",
		"weight": 70,
		"border_color": Color("ffd43b"),
		"bg_color": Color(0.18, 0.14, 0.08, 0.96)
	},
	{
		"id": "chip_1",
		"type": "chip",
		"name": "+1 Ficha",
		"amount": 1,
		"rarity": "rara",
		"weight": 30,
		"border_color": Color("c084fc"),
		"bg_color": Color(0.15, 0.08, 0.22, 0.96)
	}
]

@onready var top_mini_reward_banner: PanelContainer = $Control.get_node_or_null("TopMiniRewardBanner")
@onready var mini_reward_coin_icon: TextureRect = $Control.get_node_or_null("TopMiniRewardBanner/Margin/VBox/IconContainer/CoinIcon")
@onready var mini_reward_icon: Label = $Control.get_node_or_null("TopMiniRewardBanner/Margin/VBox/IconContainer/IconLabel")
@onready var mini_reward_text: Label = $Control.get_node_or_null("TopMiniRewardBanner/Margin/VBox/TextLabel")
@onready var mini_reward_bonus: Label = $Control.get_node_or_null("TopMiniRewardBanner/Margin/VBox/BonusLabel")

@onready var roulette_panel: Control = $Control/RoulettePanel
@onready var roulette_title: Label = $Control/RoulettePanel/VBox/Title
@onready var slot_card: Control = $Control/RoulettePanel/VBox/SlotCard
@onready var roulette_icon: Label = $Control/RoulettePanel/VBox/SlotCard/VBoxInside/IconLabel
@onready var roulette_coin_icon: TextureRect = $Control/RoulettePanel/VBox/SlotCard/VBoxInside.get_node_or_null("CoinIcon")
@onready var roulette_result_label: Label = $Control/RoulettePanel/VBox/ResultLabel
@onready var roulette_buttons_box: Control = $Control/RoulettePanel/VBox/RouletteButtons
@onready var roulette_top_row: Control = $Control/RoulettePanel/VBox/RouletteButtons/TopRow
@onready var double_reward_btn: Button = $Control/RoulettePanel/VBox/RouletteButtons/TopRow/DoubleRewardButton
@onready var collect_reward_btn: Button = $Control/RoulettePanel/VBox/RouletteButtons/CollectRewardButton

var _pending_roulette_reward: Dictionary = {}
var _on_roulette_completed_cb: Callable = Callable()
var _is_multiplier_spinning: bool = false

# Ancho de las cartas en cada pantalla (la altura sale de la proporción de la carta)
const CARD_WIDTH_SINGLE: float = 350.0
const CARD_WIDTH_SHOP: float = 244.0
const CARD_WIDTH_DECK: float = 320.0
const CARD_UI_SCENE: PackedScene = preload("res://scenes/ui/card_ui.tscn")

const CREDITS_TEXT_ES: String = """[center] [b][color=#64b5f6]MÚSICA DE FONDO[/color][/b] [/center]
• [b]Ethernight Club[/b]
  Kevin MacLeod (incompetech.com) — CC BY 4.0
• [b]Laser Groove[/b]
  Kevin MacLeod (incompetech.com) — CC BY 4.0
• [b]Brain Dance[/b]
  Kevin MacLeod (incompetech.com) — CC BY 4.0

---------------------------------------------

[center] [b][color=#81c784]EFECTOS DE SONIDO (SFX)[/color][/b] [/center]
Licencia: [color=#a5d6a7]Creative Commons (freesound.org / pixabay)[/color]
• [b]SirCartaux[/b] — Old School Brass Stab
• [b]Joao_Janz[/b] — Roulette Wheel Spin Loop
• [b]SilverDubloons[/b] — PickupCard05
• [b]NoisyRedFox[/b] — Whoop2 / Coins3
• [b]Reitanna[/b] — ooh!
• [b]eardeer[/b] — explosion_high_to_low_1
• [b]Breviceps[/b] — 8-Bit Countdown / Collect
• [b]marokki[/b] — Plop Effect
• [b]audley_fergine[/b] — Warning Alarm
• [b]u_byub5wd934[/b] — Cashier Ka-Ching

---------------------------------------------
[center][color=#ffd54f]Card Hunter / Abyss Adventure[/color][/center]"""

const CREDITS_TEXT_EN: String = """[center] [b][color=#64b5f6]BACKGROUND MUSIC[/color][/b] [/center]
• [b]Ethernight Club[/b]
  Kevin MacLeod (incompetech.com) — CC BY 4.0
• [b]Laser Groove[/b]
  Kevin MacLeod (incompetech.com) — CC BY 4.0
• [b]Brain Dance[/b]
  Kevin MacLeod (incompetech.com) — CC BY 4.0

---------------------------------------------

[center] [b][color=#81c784]SOUND EFFECTS (SFX)[/color][/b] [/center]
License: [color=#a5d6a7]Creative Commons (freesound.org / pixabay)[/color]
• [b]SirCartaux[/b] — Old School Brass Stab
• [b]Joao_Janz[/b] — Roulette Wheel Spin Loop
• [b]SilverDubloons[/b] — PickupCard05
• [b]NoisyRedFox[/b] — Whoop2 / Coins3
• [b]Reitanna[/b] — ooh!
• [b]eardeer[/b] — explosion_high_to_low_1
• [b]Breviceps[/b] — 8-Bit Countdown / Collect
• [b]marokki[/b] — Plop Effect
• [b]audley_fergine[/b] — Warning Alarm
• [b]u_byub5wd934[/b] — Cashier Ka-Ching

---------------------------------------------
[center][color=#ffd54f]Card Hunter / Abyss Adventure[/color][/center]"""

@onready var card_selection_panel: Control = $Control/CardSelectionPanel
@onready var cards_scroll: ScrollContainer = $Control/CardSelectionPanel/VBox/CardsScroll
@onready var cards_container: GridContainer = $Control/CardSelectionPanel/VBox/CardsScroll/CenterContainer/CardsContainer
@onready var card_title_label: Label = $Control/CardSelectionPanel/VBox/Title

@onready var shop_panel: Control = $Control/ShopPanel
@onready var shop_cards_scroll: ScrollContainer = $Control/ShopPanel/VBox/ShopCardsScroll
@onready var shop_cards_container: GridContainer = (
	$Control/ShopPanel.find_child("ShopCardsContainer", true, false) as GridContainer
	if $Control/ShopPanel != null
	else null
)
@onready var shop_gold_label: Label = (
	$Control/ShopPanel.find_child("GoldLabel", true, false) as Label
	if $Control/ShopPanel != null
	else null
)
@onready var shop_rerun_btn: Button = (
	$Control/ShopPanel.find_child("RerunButton", true, false) as Button
	if $Control/ShopPanel != null
	else null
)
@onready var shop_close_btn: Button = (
	$Control/ShopPanel.find_child("CloseButton", true, false) as Button
	if $Control/ShopPanel != null
	else null
)
@onready var shop_menu_btn: Button = $Control/RoulettePanel/VBox/RouletteButtons/TopRow/ShopButton
@onready var lobby_ad_btn: Button = $Control.get_node_or_null("LobbyAdButton")

@onready var ad_reward_panel: Control = $Control/AdRewardPanel
@onready var ad_prompt_container: Control = $Control/AdRewardPanel/VBox/PromptContainer
@onready var ad_playing_container: Control = $Control/AdRewardPanel/VBox/AdPlayingContainer
@onready var ad_countdown_label: Label = $Control/AdRewardPanel/VBox/AdPlayingContainer/CountdownLabel
@onready var ad_progress_bar: ProgressBar = $Control/AdRewardPanel/VBox/AdPlayingContainer/ProgressBar
@onready var ad_reward_container: Control = $Control/AdRewardPanel/VBox/RewardContainer
@onready var won_card_holder: Control = $Control/AdRewardPanel/VBox/RewardContainer/CardHolder

@onready var credits_modal: ColorRect = $Control/CreditsModal
@onready var close_credits_btn: Button = $Control/CreditsModal/VBox/CloseCreditsButton

@onready var wardrobe_panel: WardrobePanel = $Control.get_node_or_null("WardrobePanel") as WardrobePanel
@onready var bazaar_panel: Control = $Control.get_node_or_null("BazaarPanel")
@onready var bazaar_gold_label: Label = $Control.get_node_or_null("BazaarPanel/VBox/HeaderHBox/GoldContainer/GoldLabel")
@onready var bazaar_chips_label: Label = $Control.get_node_or_null("BazaarPanel/VBox/HeaderHBox/ChipsContainer/ChipsLabel")
@onready var bazaar_black_chips_label: Label = $Control.get_node_or_null("BazaarPanel/VBox/HeaderHBox/BlackChipsContainer/BlackChipsLabel")
@onready var bazaar_tickets_label: Label = $Control.get_node_or_null("BazaarPanel/VBox/HeaderHBox/TicketsContainer/TicketsLabel")
@onready var bazaar_close_btn: Button = $Control.get_node_or_null("BazaarPanel/VBox/HeaderHBox/CloseButton")
@onready var bazaar_catalog_view: Control = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/CatalogView")
@onready var bazaar_buy_daily_btn: Button = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/CatalogView/CatalogVBox/PacksHBox/DailyPackCard/VBox/BuyDailyPackBtn")
@onready var bazaar_buy_basic_btn: Button = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/CatalogView/CatalogVBox/PacksHBox/BasicPackCard/VBox/BuyBasicPackBtn")
@onready var bazaar_buy_complete_btn: Button = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/CatalogView/CatalogVBox/PacksHBox/CompletePackCard/VBox/BuyCompletePackBtn")
@onready var bazaar_buy_fortune_btn: Button = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/CatalogView/CatalogVBox/PacksHBox/FortunePackCard/VBox/BuyFortunePackBtn")
@onready var bazaar_opening_view: Control = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView")
@onready var bazaar_sunburst: Control = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/BazaarSunburst")
@onready var bazaar_casillas_grid: GridContainer = (
	$Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/GridCenter/CasillasGrid") as GridContainer
	if $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/GridCenter/CasillasGrid") != null
	else $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/CasillasGrid") as GridContainer
)
@onready var bazaar_godot_placeholder: TextureRect = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/GodotPlaceholder")
@onready var bazaar_summary_bar: PanelContainer = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/SummaryBar")
@onready var bazaar_claim_btn: Button = $Control.get_node_or_null("BazaarPanel/VBox/MainContent/OpeningView/SummaryBar/HBox/ClaimRewardsBtn")

var save_manager: SaveManager = null
var card_manager: CardManager = null
var player_ref: Player = null

@onready var audio_controls: HBoxContainer = $Control/AudioControls
@onready var btn_toggle_sfx: Button = $Control/AudioControls/BtnToggleSfx
@onready var btn_toggle_music: Button = $Control/AudioControls/BtnToggleMusic

@onready var gold_indicator: PanelContainer = $Control.get_node_or_null("GoldIndicator")
@onready var gold_count_label: Label = $Control.get_node_or_null("GoldIndicator/HBox/GoldCountLabel")
@onready var chip_indicator: PanelContainer = $Control.get_node_or_null("ChipIndicator")
@onready var chip_count_label: Label = $Control.get_node_or_null("ChipIndicator/HBox/ChipCountLabel")
@onready var ticket_indicator: PanelContainer = $Control.get_node_or_null("TicketIndicator")
@onready var ticket_count_label: Label = $Control.get_node_or_null("TicketIndicator/HBox/TicketCountLabel")
@onready var black_chip_indicator: PanelContainer = $Control.get_node_or_null("BlackChipIndicator")
@onready var black_chip_count_label: Label = $Control.get_node_or_null("BlackChipIndicator/HBox/BlackChipCountLabel")
@onready var coin_fly_container: Control = (
	get_node_or_null("CoinFlyLayer/CoinFlyContainer") as Control
	if get_node_or_null("CoinFlyLayer/CoinFlyContainer") != null
	else ($Control.get_node_or_null("CoinFlyContainer") as Control)
)

var _current_hud_gold: int = 0
var _gold_initialized: bool = false
var _gold_scale_tween: Tween = null

var _current_hud_chips: int = 0
var _chips_initialized: bool = false
var _chips_scale_tween: Tween = null

var _current_hud_tickets: int = 0
var _tickets_initialized: bool = false
var _tickets_scale_tween: Tween = null

var _current_hud_black_chips: int = 0
var _black_chips_initialized: bool = false
var _black_chips_scale_tween: Tween = null

# Pausa y Deck de cartas estilo Tinder
var active_cards_provider: Callable = Callable()
var _deck_cards: Array[Dictionary] = []
var _deck_index: int = 0
var _is_swiping_deck: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _is_dragging_deck: bool = false
var _current_under_card_idx: int = -1

@onready var pause_button: Button = $Control/PauseButton
@onready var pause_panel: ColorRect = $Control/PausePanel
@onready var close_pause_btn: Button = $Control/PausePanel.find_child("ClosePauseButton", true, false)
@onready var resume_btn: Button = $Control/PausePanel.find_child("ResumeButton", true, false)

@onready var deck_section: VBoxContainer = $Control/PausePanel.find_child("DeckSection", true, false)
@onready var deck_title_lbl: Label = $Control/PausePanel.find_child("DeckTitle", true, false)
@onready var empty_deck_box: VBoxContainer = $Control/PausePanel.find_child("EmptyDeckBox", true, false)
@onready var empty_title_lbl: Label = $Control/PausePanel.find_child("EmptyTitle", true, false)
@onready var empty_sub_lbl: Label = $Control/PausePanel.find_child("EmptySub", true, false)
@onready var slot0: Control = $Control/PausePanel.find_child("Slot0", true, false)
@onready var slot1: Control = $Control/PausePanel.find_child("Slot1", true, false)
@onready var slot2: Control = $Control/PausePanel.find_child("Slot2", true, false)
@onready var swipe_layer: Control = $Control/PausePanel.find_child("SwipeLayer", true, false)
@onready var prev_card_btn: Button = $Control/PausePanel.find_child("PrevCardBtn", true, false)
@onready var next_card_btn: Button = $Control/PausePanel.find_child("NextCardBtn", true, false)
@onready var deck_counter_lbl: Label = $Control/PausePanel.find_child("DeckCounterLabel", true, false)
@onready var swipe_hint_lbl: Label = $Control/PausePanel.find_child("SwipeHintLabel", true, false)

@onready var btn_pause_sfx: Button = $Control/PausePanel.find_child("BtnMuteSFX", true, false)
@onready var slider_sfx: HSlider = $Control/PausePanel.find_child("SliderSFX", true, false)
@onready var label_sfx_val: Label = $Control/PausePanel.find_child("LabelSFXVal", true, false)

@onready var btn_pause_music: Button = $Control/PausePanel.find_child("BtnMuteMusic", true, false)
@onready var slider_music: HSlider = $Control/PausePanel.find_child("SliderMusic", true, false)
@onready var label_music_val: Label = $Control/PausePanel.find_child("LabelMusicVal", true, false)
@onready var btn_pause_vibration: Button = $Control/PausePanel.find_child("BtnToggleVibration", true, false)
@onready var btn_pause_fullscreen: Button = $Control/PausePanel.find_child("BtnToggleFullscreen", true, false)
@onready var btn_pause_performance: Button = $Control/PausePanel.find_child("BtnTogglePerformance", true, false)

var _current_shields: int = 0
var _current_hp: int = 3
var _max_hp: int = 3

var _is_shop_open: bool = false
var _shop_offers: Array[Dictionary] = []
var _shop_gold: int = 0
var _shop_rerun_free: bool = false
var _shop_glow_active: bool = false
var _shop_glow_style: StyleBoxFlat = null

var _is_bazaar_open: bool = false
var _bazaar_gold: int = 0
var _bazaar_chips: int = 0
var _bazaar_black_chips: int = 0
var _bazaar_tickets: int = 0
var _is_bazaar_opening_anim: bool = false
var _bazaar_pending_gold: int = 0
var _bazaar_pending_chips: int = 0
var _bazaar_pending_tickets: int = 0
var _bazaar_pending_black_chips: int = 0
var _bazaar_pending_cards: Array[String] = []
var _bazaar_pending_skins: Array[String] = []
var _bazaar_pending_stelas: Array[String] = []

var _pending_ad_card: Dictionary = {}
var _is_ad_active: bool = false
var _ad_button_glow_style: StyleBoxFlat = null

var _last_room_num_str: String = ""
var _is_in_lobby: bool = true
var _last_game_over_data: Dictionary = {}
var _last_completed_levels: int = 0
var _is_selecting_card: bool = false

var _motion: UIMotion = null # bucles decorativos de la interfaz
var dash_button: DashButton = null
var streak_display: StreakDisplay = null
var boss_bar: BossBar = null
var combo_popup: ComboPopup = null
var _combo_list: Label = null
var world_root: Node2D = null # sala actual; la asigna level_01.gd
var _cinematic_hidden: Array[CanvasItem] = [] # lo que se oculta al morir, para devolverlo después

func _ready() -> void:
	_motion = UIMotion.new()
	_motion.name = "UIMotion"
	add_child(_motion)
	_setup_ui_motion()
	_setup_combat_widgets()
	virtual_joystick.input_vector_changed.connect(_on_joystick_vector_changed)
	if game_over_panel:
		game_over_panel.visible = false
	if beggar_avatar:
		beggar_avatar.pivot_offset = Vector2(40, 40)
	if roulette_panel:
		roulette_panel.visible = false
	if card_selection_panel:
		card_selection_panel.process_mode = Node.PROCESS_MODE_ALWAYS
		card_selection_panel.visible = false
	if shop_panel:
		shop_panel.visible = false
	if bazaar_panel:
		bazaar_panel.visible = false
	if ad_reward_panel:
		ad_reward_panel.visible = false
	if credits_modal:
		credits_modal.visible = false
	if close_credits_btn:
		close_credits_btn.pressed.connect(close_credits_modal)
	if wardrobe_panel:
		wardrobe_panel.visible = false
		wardrobe_panel.closed.connect(func(): wardrobe_closed.emit())
	if fade_rect:
		fade_rect.modulate.a = 0.0
		fade_rect.visible = true
	if banner_label:
		banner_label.modulate.a = 0.0
	if life_bar:
		life_bar.setup(ModularStatBar.BarType.HEALTH)
	if shield_bar:
		shield_bar.setup(ModularStatBar.BarType.SHIELD)
	if enemy_tracker_row:
		enemy_tracker_row.visible = false
	_render_health_and_shields()
	
	if btn_toggle_sfx:
		btn_toggle_sfx.pressed.connect(_on_toggle_sfx_pressed)
	if btn_toggle_music:
		btn_toggle_music.pressed.connect(_on_toggle_music_pressed)
	if SoundManager:
		if not SoundManager.sfx_mute_changed.is_connected(_on_sfx_mute_changed):
			SoundManager.sfx_mute_changed.connect(_on_sfx_mute_changed)
		if not SoundManager.music_mute_changed.is_connected(_on_music_mute_changed):
			SoundManager.music_mute_changed.connect(_on_music_mute_changed)
		if not SoundManager.vibration_toggled.is_connected(_on_vibration_toggled):
			SoundManager.vibration_toggled.connect(_on_vibration_toggled)
	_update_audio_buttons_ui()
	
	if LocalizationManager:
		LocalizationManager.language_changed.connect(_on_language_changed)

	# Pausa y Deck de Cartas
	if pause_panel:
		pause_panel.visible = false
	if pause_button:
		pause_button.pressed.connect(toggle_pause)
		_apply_pause_btn_style()
	_apply_pause_menu_styles()
	_apply_game_over_styles()
	if close_pause_btn:
		close_pause_btn.pressed.connect(close_pause_menu)
	if resume_btn:
		resume_btn.pressed.connect(close_pause_menu)
	if prev_card_btn:
		prev_card_btn.pressed.connect(func(): _trigger_deck_swipe(false))
	if next_card_btn:
		next_card_btn.pressed.connect(func(): _trigger_deck_swipe(true))
	if swipe_layer:
		swipe_layer.gui_input.connect(_on_swipe_layer_gui_input)

	_setup_pause_audio_controls()
	if gold_indicator:
		gold_indicator.pivot_offset = gold_indicator.size * 0.5
		gold_indicator.resized.connect(_update_currency_layout)
	if chip_indicator:
		chip_indicator.pivot_offset = chip_indicator.size * 0.5
	if ticket_indicator:
		ticket_indicator.pivot_offset = ticket_indicator.size * 0.5
	if black_chip_indicator:
		black_chip_indicator.pivot_offset = black_chip_indicator.size * 0.5
		black_chip_indicator.visible = _is_in_lobby
	call_deferred("_update_currency_layout")
	if SoundManager:
		if not SoundManager.sfx_volume_changed.is_connected(_on_sfx_volume_changed):
			SoundManager.sfx_volume_changed.connect(_on_sfx_volume_changed)
		if not SoundManager.music_volume_changed.is_connected(_on_music_volume_changed):
			SoundManager.music_volume_changed.connect(_on_music_volume_changed)

	_refresh_all_static_ui_texts()

## Bucles y ambientes que quedan fijos durante toda la partida (los ocultos no se procesan).
func _setup_ui_motion() -> void:
	# Contadores: las monedas y fichas giran de vez en cuando, desfasadas
	var i: int = 0
	for icon_path in ["GoldIndicator/HBox/CoinIcon", "ChipIndicator/HBox/ChipIcon", "TicketIndicator/HBox/TicketIcon", "BlackChipIndicator/HBox/IconAnchor/BlackChipIcon",
			"ShopPanel/VBox/HeaderHBox/GoldContainer/CoinIcon", "BazaarPanel/VBox/HeaderHBox/ChipsContainer/FichaIcon", "BazaarPanel/VBox/HeaderHBox/BlackChipsContainer/BlackFichaIcon"]:
		_motion.loop($Control.get_node(icon_path), UIMotion.Loop.FLIP, 1.0, float(i) * 1.1)
		i += 1
	_motion.loop($Control/GameOverPanel/VBox/TitleLabel, UIMotion.Loop.BOB, 0.5, 0.8)

	i = 0
	for pack in ["DailyPackCard", "BasicPackCard", "CompletePackCard", "FortunePackCard"]:
		_motion.loop(bazaar_catalog_view.get_node("CatalogVBox/PacksHBox/%s/VBox/PackIcon" % pack), UIMotion.Loop.BOB, 1.0, float(i) * 0.9)
		i += 1
	_motion.loop(bazaar_claim_btn, UIMotion.Loop.PULSE)

	_motion.loop(resume_btn, UIMotion.Loop.PULSE, 0.8)
	_motion.loop(prev_card_btn, UIMotion.Loop.NUDGE, -1.0)
	_motion.loop(next_card_btn, UIMotion.Loop.NUDGE, 1.0)

	UIMotion.ambience(card_selection_panel, Color(1.0, 0.85, 0.4))
	UIMotion.ambience(shop_panel, Color(1.0, 0.85, 0.4))
	UIMotion.ambience(bazaar_panel, Color(0.85, 0.65, 1.0))
	UIMotion.ambience(pause_panel, Color(0.5, 0.8, 1.0), 16)
	UIMotion.ambience(wardrobe_panel, Color(0.6, 1.0, 0.75))
	UIMotion.ambience(ad_reward_panel, Color(1.0, 0.85, 0.4), 16)
	UIMotion.ambience(game_over_panel, Color(1.0, 0.35, 0.35), 26, 34.0) # brasas

	UIStyle.button(shop_close_btn, UIStyle.DARK, 26)
	UIStyle.button(shop_rerun_btn, UIStyle.BLUE, 26)
	UIStyle.button(ad_reward_container.get_node("ClaimButton"), UIStyle.GREEN, 34)
	UIStyle.button(ad_prompt_container.get_node("HBoxButtons/WatchAdButton"), UIStyle.GREEN, 28)
	UIStyle.button(ad_prompt_container.get_node("HBoxButtons/ClosePromptButton"), UIStyle.DARK, 26)

## Racha, dash, barra del jefe y combos. Van por debajo de los menús.
func _setup_combat_widgets() -> void:
	streak_display = StreakDisplay.new()
	streak_display.name = "StreakDisplay"
	boss_bar = BossBar.new()
	boss_bar.name = "BossBar"
	dash_button = DashButton.new()
	dash_button.name = "DashButton"
	dash_button.dash_pressed.connect(func(): dash_requested.emit())
	combo_popup = ComboPopup.new()
	combo_popup.name = "ComboPopup"
	for w in [streak_display, boss_bar, dash_button, combo_popup]:
		$Control.add_child(w)
		$Control.move_child(w, pause_button.get_index())
	# Lista de combos activos bajo el mazo del menú de pausa
	_combo_list = Label.new()
	_combo_list.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combo_list.add_theme_font_size_override("font_size", 21)
	_combo_list.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	_combo_list.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.09))
	_combo_list.add_theme_constant_override("outline_size", 6)
	deck_section.add_child(_combo_list)

func connect_player_widgets(player: Player) -> void:
	dash_button.player = player
	player.streak_changed.connect(streak_display.on_streak_changed)
	player.streak_broken.connect(streak_display.on_streak_broken)
	player.combo_unlocked.connect(combo_popup.push)

func _refresh_combo_list() -> void:
	var names: Array[String] = []
	if card_manager:
		for id in CardCombos.get_active(card_manager.card_stacks):
			names.append(tr(CardCombos.COMBOS[id]["name"]))
	_combo_list.visible = not names.is_empty()
	_combo_list.text = tr("Combos: %s") % ", ".join(names)

## Anota en la carta qué combo completaría si se elige
func _mark_combo(card: Dictionary) -> void:
	card.erase("combo_hint")
	if not card_manager or card.get("is_mystery", false):
		return
	var done: Array[String] = CardCombos.get_completed_by(card.get("id", ""), card_manager.card_stacks)
	if not done.is_empty():
		card["combo_hint"] = CardCombos.COMBOS[done[0]]["name"]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode == KEY_Y:
		_debug_toggle_all_cosmetics()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P and not event.alt_pressed and not event.ctrl_pressed):
		if is_pause_open():
			close_pause_menu()
			get_viewport().set_input_as_handled()
		elif is_bazaar_open():
			close_bazaar()
			get_viewport().set_input_as_handled()
		elif _cinematic_hidden.is_empty() and not is_shop_open() and not is_bazaar_open() and not is_game_over() and not is_card_selection_open() and not (credits_modal and credits_modal.visible):
			open_pause_menu()
			get_viewport().set_input_as_handled()
	elif is_pause_open() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT or event.keycode == KEY_A:
			_trigger_deck_swipe(false)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			_trigger_deck_swipe(true)
			get_viewport().set_input_as_handled()

func _setup_icon_button_fx(btn: Button) -> void:
	if not btn:
		return
	if not btn.mouse_entered.is_connected(_on_icon_btn_hover.bind(btn, true)):
		btn.mouse_entered.connect(_on_icon_btn_hover.bind(btn, true))
	if not btn.mouse_exited.is_connected(_on_icon_btn_hover.bind(btn, false)):
		btn.mouse_exited.connect(_on_icon_btn_hover.bind(btn, false))
	if not btn.button_down.is_connected(_on_icon_btn_down.bind(btn, true)):
		btn.button_down.connect(_on_icon_btn_down.bind(btn, true))
	if not btn.button_up.is_connected(_on_icon_btn_down.bind(btn, false)):
		btn.button_up.connect(_on_icon_btn_down.bind(btn, false))

func _on_icon_btn_hover(btn: Button, is_hover: bool) -> void:
	if is_instance_valid(btn):
		var target_color = Color(1.15, 1.15, 1.15, 1.0) if is_hover else Color.WHITE
		var tw = create_tween()
		tw.tween_property(btn, "modulate", target_color, 0.08)

func _on_icon_btn_down(btn: Button, is_down: bool) -> void:
	if is_instance_valid(btn):
		btn.pivot_offset = btn.size * 0.5
		var target_scale = Vector2(0.95, 0.95) if is_down else Vector2.ONE
		var tw = create_tween()
		tw.tween_property(btn, "scale", target_scale, 0.05)

func _apply_pause_btn_style() -> void:
	if not pause_button:
		return
	var empty := StyleBoxEmpty.new()
	pause_button.add_theme_stylebox_override("normal", empty)
	pause_button.add_theme_stylebox_override("hover", empty)
	pause_button.add_theme_stylebox_override("pressed", empty)
	pause_button.add_theme_stylebox_override("focus", empty)
	pause_button.icon = TEX_MENU_PAUSE
	pause_button.text = ""
	pause_button.expand_icon = true
	pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setup_icon_button_fx(pause_button)

func _apply_pause_menu_styles() -> void:
	# 1. Botón cerrar del menú de pausa
	if close_pause_btn:
		var empty := StyleBoxEmpty.new()
		close_pause_btn.add_theme_stylebox_override("normal", empty)
		close_pause_btn.add_theme_stylebox_override("hover", empty)
		close_pause_btn.add_theme_stylebox_override("pressed", empty)
		close_pause_btn.add_theme_stylebox_override("focus", empty)
		close_pause_btn.icon = TEX_MENU_EXIT
		close_pause_btn.text = ""
		close_pause_btn.expand_icon = true
		close_pause_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		close_pause_btn.custom_minimum_size = Vector2(68, 68)
		_setup_icon_button_fx(close_pause_btn)

	# 2. Botones de navegación del mazo de cartas (< y > táctiles)
	var empty_nav := StyleBoxEmpty.new()
	if prev_card_btn:
		prev_card_btn.add_theme_stylebox_override("normal", empty_nav)
		prev_card_btn.add_theme_stylebox_override("hover", empty_nav)
		prev_card_btn.add_theme_stylebox_override("pressed", empty_nav)
		prev_card_btn.add_theme_stylebox_override("focus", empty_nav)
		prev_card_btn.add_theme_stylebox_override("disabled", empty_nav)
		prev_card_btn.icon = TEX_MENU_PREV
		prev_card_btn.text = ""
		prev_card_btn.expand_icon = true
		prev_card_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prev_card_btn.custom_minimum_size = Vector2(64, 128)
		_setup_icon_button_fx(prev_card_btn)
	if next_card_btn:
		next_card_btn.add_theme_stylebox_override("normal", empty_nav)
		next_card_btn.add_theme_stylebox_override("hover", empty_nav)
		next_card_btn.add_theme_stylebox_override("pressed", empty_nav)
		next_card_btn.add_theme_stylebox_override("focus", empty_nav)
		next_card_btn.add_theme_stylebox_override("disabled", empty_nav)
		next_card_btn.icon = TEX_MENU_NEXT
		next_card_btn.text = ""
		next_card_btn.expand_icon = true
		next_card_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		next_card_btn.custom_minimum_size = Vector2(64, 128)
		_setup_icon_button_fx(next_card_btn)

	# 3. Sliders de audio estilo Image 2 (píldoras redondeadas con grabber circular)
	var slider_track := StyleBoxFlat.new()
	slider_track.bg_color = Color("161d2c")
	slider_track.set_corner_radius_all(14)
	slider_track.content_margin_top = 14
	slider_track.content_margin_bottom = 14

	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = Color("4fb0ef")
	slider_fill.set_corner_radius_all(14)
	slider_fill.content_margin_top = 14
	slider_fill.content_margin_bottom = 14

	for s in [slider_sfx, slider_music]:
		if s:
			s.add_theme_stylebox_override("slider", slider_track)
			s.add_theme_stylebox_override("grabber_area", slider_fill)
			s.add_theme_stylebox_override("grabber_area_highlight", slider_fill)
			s.add_theme_icon_override("grabber", TEX_SLIDER_GRABBER)
			s.add_theme_icon_override("grabber_highlight", TEX_SLIDER_GRABBER)
			s.custom_minimum_size = Vector2(360, 56)

	var empty_audio_btn := StyleBoxEmpty.new()
	for b in [btn_pause_music, btn_pause_sfx]:
		if b:
			b.add_theme_stylebox_override("normal", empty_audio_btn)
			b.add_theme_stylebox_override("hover", empty_audio_btn)
			b.add_theme_stylebox_override("pressed", empty_audio_btn)
			b.add_theme_stylebox_override("focus", empty_audio_btn)
			b.text = ""
			b.flat = true
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size = Vector2(68, 68)
			_setup_icon_button_fx(b)

	# 4. Botones Masonry de Pausa (Performance, Fullscreen, Vibration, Resume)
	var empty_masonry := StyleBoxEmpty.new()
	for b in [btn_pause_performance, btn_pause_fullscreen, btn_pause_vibration, resume_btn]:
		if b:
			b.add_theme_stylebox_override("normal", empty_masonry)
			b.add_theme_stylebox_override("hover", empty_masonry)
			b.add_theme_stylebox_override("pressed", empty_masonry)
			b.add_theme_stylebox_override("focus", empty_masonry)
			b.add_theme_stylebox_override("disabled", empty_masonry)
			b.text = ""
			b.flat = true
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_setup_icon_button_fx(b)

	if btn_pause_performance:
		btn_pause_performance.custom_minimum_size = Vector2(158, 226)
	if btn_pause_fullscreen:
		btn_pause_fullscreen.custom_minimum_size = Vector2(122, 122)
	if btn_pause_vibration:
		btn_pause_vibration.custom_minimum_size = Vector2(122, 122)
	if resume_btn:
		resume_btn.icon = TEX_MENU_PLAY
		resume_btn.custom_minimum_size = Vector2(256, 90)

func _apply_game_over_styles() -> void:
	if not game_over_panel:
		return
	UIStyle.button(revive_btn, UIStyle.BLUE, 34)
	UIStyle.button(restart_btn, UIStyle.GREEN, 34)
	for b in [revive_btn, restart_btn]:
		_setup_icon_button_fx(b)

func _on_language_changed(_new_lang: String) -> void:
	_refresh_all_static_ui_texts()
	if is_pause_open():
		_render_deck_stack()

func _refresh_all_static_ui_texts() -> void:
	if lobby_ad_btn:
		lobby_ad_btn.text = tr("Carta Rara Gratis")
	if not _is_in_lobby and not _last_room_num_str.is_empty() and room_label and room_label.visible:
		room_label.text = tr("Nivel %s") % _last_room_num_str
	if shop_gold_label:
		shop_gold_label.text = str(_shop_gold)
	if top_mini_reward_banner and top_mini_reward_banner.visible and mini_reward_text:
		mini_reward_text.text = tr(mini_reward_text.text)
	_refresh_pause_menu_texts()
	_refresh_ad_card_prompt_texts()
	_update_audio_buttons_ui()
	if is_shop_open():
		_render_shop(false)
	if game_over_panel and game_over_panel.visible:
		_refresh_game_over_text()
	if roulette_panel and roulette_panel.visible:
		_refresh_roulette_texts()
	if card_selection_panel and card_selection_panel.visible:
		if card_title_label and _last_completed_levels > 0:
			card_title_label.text = tr("¡%d NIVELES COMPLETADOS!") % _last_completed_levels
		elif card_title_label:
			card_title_label.text = tr("¡3 NIVELES COMPLETADOS!")
		var sub_lbl: Label = card_selection_panel.get_node_or_null("VBox/Subtitle")
		if sub_lbl:
			sub_lbl.text = tr("Elige una carta comodín para continuar")
	_refresh_credits_texts()
	if ad_reward_container and ad_reward_container.visible and not _pending_ad_card.is_empty():
		var reward_title: Label = ad_reward_container.get_node_or_null("RewardTitle")
		if reward_title:
			reward_title.text = tr("¡RECOMPENSA OBTENIDA!")
		var claim_btn: Button = ad_reward_container.get_node_or_null("ClaimButton")
		if claim_btn:
			claim_btn.text = tr("¡EQUIPAR CARTA!")

func _refresh_pause_menu_texts() -> void:
	if not pause_panel:
		return
	var pause_title: Label = pause_panel.find_child("Title", true, false)
	if pause_title: pause_title.text = tr("PAUSA")
	if deck_title_lbl: deck_title_lbl.text = tr("Mazo de Cartas")
	if empty_title_lbl: empty_title_lbl.text = tr("Mazo Vacío")
	if empty_sub_lbl: empty_sub_lbl.text = tr("Sin cartas aún")
	if swipe_hint_lbl: swipe_hint_lbl.text = tr("Desliza o usa flechas")
	if resume_btn: resume_btn.text = ""
	_update_audio_buttons_ui()

func _refresh_ad_card_prompt_texts() -> void:
	if not ad_prompt_container:
		return
	var title_lbl: Label = ad_prompt_container.get_node_or_null("Title")
	var sub_lbl: Label = ad_prompt_container.get_node_or_null("Subtitle")
	var tag_lbl: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/RarityTag")
	var icon_lbl: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/CardIcon")
	var beggar_icon_box: Control = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/BeggarIconHBox")
	var desc_lbl: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/CardDesc")
	var watch_btn: Button = ad_prompt_container.get_node_or_null("HBoxButtons/WatchAdButton")
	var close_btn: Button = ad_prompt_container.get_node_or_null("HBoxButtons/ClosePromptButton")
	
	if beggar_icon_box:
		beggar_icon_box.visible = false
	if icon_lbl:
		icon_lbl.visible = true
	
	if is_shop_open():
		if title_lbl: title_lbl.text = tr("Carta Gratis")
		if sub_lbl: sub_lbl.text = tr("Mira un anuncio para recibir 1 carta al azar.")
		if tag_lbl:
			tag_lbl.text = tr("[ CARTA MISTERIOSA ]")
			tag_lbl.modulate = Color(1.0, 0.85, 0.2)
		if icon_lbl: icon_lbl.text = "?"
		if desc_lbl: desc_lbl.text = tr("Poder arcano para continuar tu aventura")
	else:
		if title_lbl: title_lbl.text = tr("BENDICIÓN RARA GRATIS")
		if sub_lbl: sub_lbl.text = tr("Disfruta de un breve anuncio patrocinado para obtener una carta rara aleatoria antes de entrar a la mazmorra.")
		if tag_lbl:
			tag_lbl.text = tr("[ CARTA RARA GARANTIZADA ]")
			tag_lbl.modulate = Color(0.85, 0.45, 1.0)
		if icon_lbl: icon_lbl.text = "★"
		if desc_lbl: desc_lbl.text = tr("Poder arcano para iniciar tu viaje")
		
	if watch_btn:
		watch_btn.text = tr("Ver Anuncio (3s)")
		for conn in watch_btn.pressed.get_connections():
			watch_btn.pressed.disconnect(conn.callable)
		watch_btn.pressed.connect(_on_watch_ad_button_pressed)
	if close_btn:
		close_btn.text = tr("Ahora no")
		for conn in close_btn.pressed.get_connections():
			close_btn.pressed.disconnect(conn.callable)
		close_btn.pressed.connect(_on_close_ad_prompt_pressed)

func _on_joystick_vector_changed(vector: Vector2) -> void:
	joystick_moved.emit(vector)

func update_health(current: int, max_val: int) -> void:
	_current_hp = current
	_max_hp = max_val
	_render_health_and_shields()

func update_shields(shields_count: int) -> void:
	_current_shields = shields_count
	_render_health_and_shields()

func update_gold(gold_amount: int) -> void:
	var prev_gold: int = _current_hud_gold
	_current_hud_gold = gold_amount
	_shop_gold = gold_amount
	_bazaar_gold = gold_amount
	
	if shop_gold_label:
		shop_gold_label.text = str(_shop_gold)
	if is_bazaar_open():
		_update_bazaar_affordability_only()
	
	if not _gold_initialized:
		_gold_initialized = true
		if gold_count_label:
			gold_count_label.text = str(gold_amount)
		call_deferred("_update_currency_layout")
		return
	
	if gold_amount > prev_gold:
		_animate_gold_gain(gold_amount - prev_gold, gold_amount)
	else:
		if gold_count_label:
			gold_count_label.text = str(gold_amount)
	call_deferred("_update_currency_layout")

func update_chips(chip_amount: int) -> void:
	var prev_chips: int = _current_hud_chips
	_current_hud_chips = chip_amount
	_bazaar_chips = chip_amount
	if is_bazaar_open():
		_update_bazaar_affordability_only()
	
	if not _chips_initialized:
		_chips_initialized = true
		if chip_count_label:
			chip_count_label.text = str(chip_amount)
		call_deferred("_update_currency_layout")
		return
	
	call_deferred("_update_currency_layout")
	
	if chip_amount > prev_chips and chip_indicator:
		_animate_chips_gain(chip_amount - prev_chips, chip_amount)
	else:
		if chip_count_label:
			chip_count_label.text = str(chip_amount)

func update_tickets(ticket_amount: int) -> void:
	var prev_tickets: int = _current_hud_tickets
	_current_hud_tickets = ticket_amount
	_bazaar_tickets = ticket_amount
	if is_bazaar_open():
		_update_bazaar_affordability_only()
	
	if not _tickets_initialized:
		_tickets_initialized = true
		if ticket_count_label:
			ticket_count_label.text = str(ticket_amount)
		call_deferred("_update_currency_layout")
		return
		
	call_deferred("_update_currency_layout")
	
	if ticket_amount > prev_tickets and ticket_indicator:
		_animate_tickets_bounce()
	if ticket_count_label:
		ticket_count_label.text = str(ticket_amount)

func _animate_tickets_bounce() -> void:
	if not ticket_indicator:
		return
	if _tickets_scale_tween and _tickets_scale_tween.is_valid():
		_tickets_scale_tween.kill()
		
	ticket_indicator.pivot_offset = ticket_indicator.size * 0.5
	_tickets_scale_tween = create_tween()
	_tickets_scale_tween.tween_property(ticket_indicator, "scale", Vector2(1.3, 1.3), 0.08)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tickets_scale_tween.tween_interval(0.3)
	_tickets_scale_tween.tween_property(ticket_indicator, "scale", Vector2.ONE, 0.25)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func update_black_chips(black_chip_amount: int) -> void:
	var prev_bc: int = _current_hud_black_chips
	_current_hud_black_chips = black_chip_amount
	_bazaar_black_chips = black_chip_amount
	if is_bazaar_open():
		_update_bazaar_affordability_only()

	if not _black_chips_initialized:
		_black_chips_initialized = true
		if black_chip_count_label:
			black_chip_count_label.text = str(black_chip_amount)
		if black_chip_indicator:
			black_chip_indicator.visible = _is_in_lobby
		call_deferred("_update_currency_layout")
		return

	if black_chip_count_label:
		black_chip_count_label.text = str(black_chip_amount)
	if black_chip_indicator:
		black_chip_indicator.visible = _is_in_lobby
	call_deferred("_update_currency_layout")

	if black_chip_amount > prev_bc and black_chip_indicator and _is_in_lobby:
		_animate_black_chips_bounce()

func _animate_black_chips_bounce() -> void:
	if not black_chip_indicator:
		return
	if _black_chips_scale_tween and _black_chips_scale_tween.is_valid():
		_black_chips_scale_tween.kill()

	black_chip_indicator.pivot_offset = black_chip_indicator.size * 0.5
	_black_chips_scale_tween = create_tween()
	_black_chips_scale_tween.tween_property(black_chip_indicator, "scale", Vector2(1.3, 1.3), 0.08)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_black_chips_scale_tween.tween_interval(0.3)
	_black_chips_scale_tween.tween_property(black_chip_indicator, "scale", Vector2.ONE, 0.25)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _update_currency_layout() -> void:
	var spacing: float = 12.0
	if gold_indicator and chip_indicator:
		chip_indicator.offset_left = gold_indicator.offset_left + gold_indicator.size.x + spacing
		chip_indicator.offset_right = chip_indicator.offset_left + maxf(106.0, chip_indicator.size.x)
	if chip_indicator and ticket_indicator:
		ticket_indicator.offset_left = chip_indicator.offset_left + chip_indicator.size.x + spacing
		ticket_indicator.offset_right = ticket_indicator.offset_left + maxf(106.0, ticket_indicator.size.x)
	if ticket_indicator and black_chip_indicator:
		black_chip_indicator.offset_left = ticket_indicator.offset_left + ticket_indicator.size.x + spacing
		black_chip_indicator.offset_right = black_chip_indicator.offset_left + maxf(106.0, black_chip_indicator.size.x)

func _animate_chips_bounce() -> void:
	if not chip_indicator:
		return
	if _chips_scale_tween and _chips_scale_tween.is_valid():
		_chips_scale_tween.kill()
		
	chip_indicator.pivot_offset = chip_indicator.size * 0.5
	_chips_scale_tween = create_tween()
	_chips_scale_tween.tween_property(chip_indicator, "scale", Vector2(1.3, 1.3), 0.08)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chips_scale_tween.tween_interval(0.3)
	_chips_scale_tween.tween_property(chip_indicator, "scale", Vector2.ONE, 0.25)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _animate_chips_gain(amount_gained: int, target_chips: int) -> void:
	if not chip_indicator:
		if chip_count_label:
			chip_count_label.text = str(target_chips)
		return

	var container: Control = coin_fly_container
	if not container or not is_instance_valid(container):
		var fallback_c = get_node_or_null("CoinFlyLayer/CoinFlyContainer")
		if fallback_c:
			container = fallback_c as Control
		elif has_node("Control"):
			container = $Control

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var center_pos: Vector2 = vp_size * 0.5
	var target_pos: Vector2 = chip_indicator.global_position + (chip_indicator.size * 0.5 if chip_indicator.size.x > 0 else Vector2(50, 25))

	var chip_count: int = clampi(amount_gained, 1, 5)

	for i in range(chip_count):
		var chip_rect := TextureRect.new()
		chip_rect.texture = ICON_FICHA
		chip_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		chip_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		chip_rect.custom_minimum_size = Vector2(32, 32)
		chip_rect.size = Vector2(32, 32)
		chip_rect.pivot_offset = Vector2(16, 16)
		chip_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_rect.z_index = 100
		chip_rect.z_as_relative = false
		container.add_child(chip_rect)

		var spawn_pos: Vector2 = center_pos + Vector2(randf_range(-35.0, 35.0), randf_range(-25.0, 25.0))
		chip_rect.global_position = spawn_pos - chip_rect.pivot_offset
		chip_rect.scale = Vector2.ZERO

		var jump_height: float = randf_range(130.0, 200.0)
		var mid_x: float = (spawn_pos.x + target_pos.x) * 0.5 + randf_range(-40.0, 40.0)
		var mid_y: float = minf(spawn_pos.y, target_pos.y) - jump_height
		var mid_pos := Vector2(mid_x, mid_y)

		var delay: float = float(i) * 0.08
		var duration: float = 0.52
		var is_last_chip: bool = (i == chip_count - 1)

		var tween := create_tween()
		tween.tween_method(
			func(t: float):
				if is_instance_valid(chip_rect):
					var p: Vector2 = (1.0 - t) * (1.0 - t) * spawn_pos + 2.0 * (1.0 - t) * t * mid_pos + t * t * target_pos
					chip_rect.global_position = p - chip_rect.pivot_offset
					if t < 0.2:
						chip_rect.scale = Vector2.ONE * (t / 0.2 * 1.25)
					elif t > 0.8:
						var st: float = (t - 0.8) / 0.2
						chip_rect.scale = Vector2.ONE * lerpf(1.0, 0.7, st)
					else:
						chip_rect.scale = Vector2.ONE
		, 0.0, 1.0, duration).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

		tween.tween_callback(func():
			if is_instance_valid(chip_rect):
				chip_rect.queue_free()
			_on_chip_arrived(is_last_chip, target_chips)
		)

func _on_chip_arrived(is_last_chip: bool, target_chips: int) -> void:
	if not chip_indicator:
		return
	if chip_count_label:
		chip_count_label.text = str(target_chips)

	if _chips_scale_tween and _chips_scale_tween.is_valid():
		_chips_scale_tween.kill()

	chip_indicator.pivot_offset = chip_indicator.size * 0.5
	_chips_scale_tween = create_tween()

	if not is_last_chip:
		_chips_scale_tween.tween_property(chip_indicator, "scale", Vector2(1.3, 1.3), 0.06)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_chips_scale_tween.tween_property(chip_indicator, "scale", Vector2(1.35, 1.35), 0.08)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_chips_scale_tween.tween_interval(0.45)
		_chips_scale_tween.tween_property(chip_indicator, "scale", Vector2.ONE, 0.28)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _animate_gold_gain(amount_gained: int, target_gold: int) -> void:
	if not gold_indicator:
		if gold_count_label:
			gold_count_label.text = str(target_gold)
		return

	var container: Control = coin_fly_container
	if not container or not is_instance_valid(container):
		var fallback_c = get_node_or_null("CoinFlyLayer/CoinFlyContainer")
		if fallback_c:
			container = fallback_c as Control
		elif has_node("Control"):
			container = $Control

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var center_pos: Vector2 = vp_size * 0.5
	var target_pos: Vector2 = gold_indicator.global_position + (gold_indicator.size * 0.5 if gold_indicator.size.x > 0 else Vector2(50, 25))

	var coin_count: int = clampi(amount_gained, 3, 7)

	for i in range(coin_count):
		var coin := TextureRect.new()
		coin.texture = ICON_COIN
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.custom_minimum_size = Vector2(32, 32)
		coin.size = Vector2(32, 32)
		coin.pivot_offset = Vector2(16, 16)
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.z_index = 100
		coin.z_as_relative = false
		container.add_child(coin)

		var spawn_pos: Vector2 = center_pos + Vector2(randf_range(-35.0, 35.0), randf_range(-25.0, 25.0))
		coin.global_position = spawn_pos - coin.pivot_offset
		coin.scale = Vector2.ZERO

		# Salto parabólico hacia arriba antes de dirigirse al indicador en la esquina inferior izquierda
		var jump_height: float = randf_range(130.0, 200.0)
		var mid_x: float = (spawn_pos.x + target_pos.x) * 0.5 + randf_range(-40.0, 40.0)
		var mid_y: float = minf(spawn_pos.y, target_pos.y) - jump_height
		var mid_pos := Vector2(mid_x, mid_y)

		var delay: float = float(i) * 0.065
		var duration: float = 0.52
		var is_last_coin: bool = (i == coin_count - 1)

		var tween := create_tween()
		tween.tween_method(
			func(t: float):
				if is_instance_valid(coin):
					var p: Vector2 = (1.0 - t) * (1.0 - t) * spawn_pos + 2.0 * (1.0 - t) * t * mid_pos + t * t * target_pos
					coin.global_position = p - coin.pivot_offset
					if t < 0.2:
						coin.scale = Vector2.ONE * (t / 0.2 * 1.25)
					elif t > 0.8:
						var st: float = (t - 0.8) / 0.2
						coin.scale = Vector2.ONE * lerpf(1.0, 0.7, st)
					else:
						coin.scale = Vector2.ONE
		, 0.0, 1.0, duration).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

		tween.tween_callback(func():
			if is_instance_valid(coin):
				coin.queue_free()
			_on_coin_arrived(is_last_coin, target_gold)
		)

func _on_coin_arrived(is_last_coin: bool, target_gold: int) -> void:
	if not gold_indicator:
		return
	if gold_count_label:
		gold_count_label.text = str(target_gold)

	if _gold_scale_tween and _gold_scale_tween.is_valid():
		_gold_scale_tween.kill()

	gold_indicator.pivot_offset = gold_indicator.size * 0.5
	_gold_scale_tween = create_tween()

	if not is_last_coin:
		_gold_scale_tween.tween_property(gold_indicator, "scale", Vector2(1.3, 1.3), 0.06)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_gold_scale_tween.tween_property(gold_indicator, "scale", Vector2(1.35, 1.35), 0.08)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_gold_scale_tween.tween_interval(0.45)
		_gold_scale_tween.tween_property(gold_indicator, "scale", Vector2.ONE, 0.28)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _render_health_and_shields() -> void:
	if life_bar:
		life_bar.set_values(_current_hp, _max_hp)
	if shield_bar:
		shield_bar.set_values(_current_shields, _current_shields)

func update_room(title: String, _enemies_count: int = 0) -> void:
	if not room_label:
		return
	if title.contains("Lobby") or title.is_empty():
		_is_in_lobby = true
		if black_chip_indicator:
			black_chip_indicator.visible = true
		room_label.visible = false
		clear_enemy_tracker()
		return
	if "DESPEJADA" in title.to_upper():
		clear_enemy_tracker()
		return
	if title.to_upper().contains("DESCANSO") or title.to_upper().contains("REST"):
		room_label.text = tr("Zona de Descanso")
		room_label.visible = true
		clear_enemy_tracker()
		return
	_is_in_lobby = false
	if black_chip_indicator:
		black_chip_indicator.visible = false
	var regex = RegEx.create_from_string("\\d+")
	var match_res = regex.search(title)
	if match_res:
		_last_room_num_str = match_res.get_string()
		var level_text: String = tr("Nivel %s") % _last_room_num_str
		if room_label.text != level_text or not room_label.visible:
			UIMotion.punch(room_label, 1.6, 0.4)
		room_label.text = level_text
		room_label.visible = true
	elif title.begins_with("Nivel") or title.begins_with("Level"):
		room_label.text = title
		room_label.visible = true

func update_enemy_tracker(active_normal: int, active_miniboss: int, queue_normal: int, queue_miniboss: int) -> void:
	if not enemy_tracker_row or not active_icons_container or not queue_icons_container:
		return
	if active_normal <= 0 and active_miniboss <= 0 and queue_normal <= 0 and queue_miniboss <= 0:
		clear_enemy_tracker()
		return
	enemy_tracker_row.visible = true
	_render_enemy_tracker(active_normal, active_miniboss, queue_normal, queue_miniboss)

func clear_enemy_tracker(immediate: bool = false) -> void:
	if not enemy_tracker_row:
		return
	enemy_tracker_row.visible = false
	if active_icons_container:
		for c in active_icons_container.get_children():
			active_icons_container.remove_child(c)
			c.queue_free()
	if queue_icons_container:
		for c in queue_icons_container.get_children():
			queue_icons_container.remove_child(c)
			c.queue_free()
	if immediate and death_fx_container:
		for c in death_fx_container.get_children():
			death_fx_container.remove_child(c)
			c.queue_free()

func _create_tracker_icon(texture: Texture2D, size: Vector2) -> TextureRect:
	var tr_icon := TextureRect.new()
	tr_icon.custom_minimum_size = size
	tr_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_icon.texture = texture
	tr_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_icon.pivot_offset = size * 0.5
	return tr_icon

func _create_queue_badge(count: int, texture: Texture2D) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 5)
	
	var lbl := Label.new()
	lbl.text = "+%d" % count
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.85, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	hbox.add_child(lbl)
	
	var tr_icon := _create_tracker_icon(texture, Vector2(36, 36))
	hbox.add_child(tr_icon)
	
	return hbox

func animate_enemy_defeat(is_miniboss: bool) -> void:
	if not active_icons_container:
		return
	if not death_fx_container:
		death_fx_container = Control.new()
		death_fx_container.name = "DeathFXContainer"
		death_fx_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		death_fx_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		$Control.add_child(death_fx_container)
		
	var dying_icon: TextureRect = null
	var target_tex = ICON_MINIBOSS if is_miniboss else ICON_ENEMY
	
	var children = active_icons_container.get_children()
	for i in range(children.size() - 1, -1, -1):
		var c = children[i]
		if c is TextureRect and c.texture == target_tex:
			dying_icon = c
			break
			
	if not dying_icon and not children.is_empty():
		dying_icon = children.back() as TextureRect
		
	if not dying_icon:
		return
		
	var start_pos: Vector2 = dying_icon.global_position
	active_icons_container.remove_child(dying_icon)
	death_fx_container.add_child(dying_icon)
	dying_icon.global_position = start_pos
	dying_icon.pivot_offset = dying_icon.custom_minimum_size * 0.5
	
	var jump_offset_y := -24.0
	var fall_offset_y := 125.0
	var spin_angle := randf_range(PI * 1.1, PI * 1.8) * (1.0 if randf() > 0.5 else -1.0)
	var drift_x := randf_range(-18.0, 18.0)
	
	# Animación: Pequeño salto hacia arriba -> Caída girando con desvanecimiento gradual de opacidad a 0
	# 1. Pequeño salto inicial (hop) con leve destello rojizo de derrota
	var tw_jump := dying_icon.create_tween().set_parallel(true)
	tw_jump.tween_property(dying_icon, "position:y", start_pos.y + jump_offset_y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_jump.tween_property(dying_icon, "scale", Vector2(1.2, 1.2), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_jump.tween_property(dying_icon, "modulate", Color(1.35, 0.4, 0.4, 1.0), 0.16)
	
	# 2. Caída girando hacia abajo mientras su opacidad se reduce gradualmente a 0
	tw_jump.finished.connect(func():
		if not is_instance_valid(dying_icon):
			return
		var tw_fall := dying_icon.create_tween().set_parallel(true)
		tw_fall.tween_property(dying_icon, "position:y", start_pos.y + fall_offset_y, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_fall.tween_property(dying_icon, "position:x", start_pos.x + drift_x, 0.52).set_trans(Tween.TRANS_LINEAR)
		tw_fall.tween_property(dying_icon, "rotation", spin_angle, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_fall.tween_property(dying_icon, "scale", Vector2(0.85, 0.85), 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_fall.tween_property(dying_icon, "modulate:a", 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw_fall.finished.connect(func():
			if is_instance_valid(dying_icon):
				dying_icon.queue_free()
		)
	)

func _render_enemy_tracker(active_normal: int, active_miniboss: int, queue_normal: int, queue_miniboss: int) -> void:
	# Clasificar iconos actualmente en el contenedor
	var current_normal_icons: Array[TextureRect] = []
	var current_miniboss_icons: Array[TextureRect] = []
	for c in active_icons_container.get_children():
		if c is TextureRect:
			if c.texture == ICON_MINIBOSS:
				current_miniboss_icons.append(c)
			else:
				current_normal_icons.append(c)
				
	# 1. Sincronizar iconos de enemigos normales (42x42 px)
	if current_normal_icons.size() < active_normal:
		for i in range(active_normal - current_normal_icons.size()):
			var icon := _create_tracker_icon(ICON_ENEMY, Vector2(42, 42))
			active_icons_container.add_child(icon)
			icon.scale = Vector2.ZERO
			_motion.loop(icon, UIMotion.Loop.BOB, 0.45, -0.5 * float(icon.get_index()))
			var tw := icon.create_tween()
			tw.tween_property(icon, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif current_normal_icons.size() > active_normal:
		for i in range(current_normal_icons.size() - active_normal):
			var extra = current_normal_icons.pop_back()
			active_icons_container.remove_child(extra)
			extra.queue_free()
			
	# 2. Sincronizar iconos de minijefes (46x46 px)
	if current_miniboss_icons.size() < active_miniboss:
		for i in range(active_miniboss - current_miniboss_icons.size()):
			var icon := _create_tracker_icon(ICON_MINIBOSS, Vector2(46, 46))
			active_icons_container.add_child(icon)
			icon.scale = Vector2.ZERO
			_motion.loop(icon, UIMotion.Loop.BOB, 0.45, -0.5 * float(icon.get_index()))
			var tw := icon.create_tween()
			tw.tween_property(icon, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif current_miniboss_icons.size() > active_miniboss:
		for i in range(current_miniboss_icons.size() - active_miniboss):
			var extra = current_miniboss_icons.pop_back()
			active_icons_container.remove_child(extra)
			extra.queue_free()
			
	# 3. Mantener orden visual: todos los normales primero, luego los minijefes
	var order_idx := 0
	for c in active_icons_container.get_children():
		if c is TextureRect and c.texture == ICON_ENEMY:
			active_icons_container.move_child(c, order_idx)
			order_idx += 1
			
	# 4. Cola de espera: minijefes primero (+X minijefe), luego normales (+Y normal)
	for c in queue_icons_container.get_children():
		queue_icons_container.remove_child(c)
		c.queue_free()
		
	if queue_miniboss > 0:
		var badge := _create_queue_badge(queue_miniboss, ICON_MINIBOSS)
		queue_icons_container.add_child(badge)
		
	if queue_normal > 0:
		var badge := _create_queue_badge(queue_normal, ICON_ENEMY)
		queue_icons_container.add_child(badge)

func play_top_mini_reward(current_hp: int, max_hp: int, on_reward_granted: Callable, suertuda_chance: float = 0.0, cuidadosa_stacks: int = 0) -> void:
	if not top_mini_reward_banner or is_card_selection_open() or is_shop_open() or is_bazaar_open():
		if on_reward_granted.is_valid():
			on_reward_granted.call({"type": "one_coin", "is_coin": true, "name": "+1", "short_name": "+1"})
		return
		
	var missing_hp = max(0, max_hp - current_hp)
	
	# Definición de mini recompensas resumidas ("+1", "+1 Vida", etc.) usando sprite de moneda sin la palabra oro
	var item_one_coin = {"type": "one_coin", "is_coin": true, "name": "+1", "short_name": "+1", "color": Color(1.0, 0.92, 0.35)}
	var item_two_coins = {"type": "two_coins", "is_coin": true, "name": "+2", "short_name": "+2", "color": Color(1.0, 0.92, 0.35)}
	var item_five_coins = {"type": "five_coins", "is_coin": true, "name": "+5", "short_name": "+5", "color": Color(1.0, 0.92, 0.35)}
	var item_ten_coins = {"type": "ten_coins", "is_coin": true, "name": "+10", "short_name": "+10", "color": Color(1.0, 0.92, 0.35)}
	var item_heart = {"type": "heart", "is_coin": false, "icon": "+Vida", "name": "+1 Vida", "short_name": "+1 Vida", "color": Color(0.3, 1.0, 0.4)}
	
	var candidates = [item_one_coin, item_two_coins, item_five_coins, item_ten_coins]
	if missing_hp > 0:
		candidates.append(item_heart)
		
	# Selección de recompensa final
	var final_reward: Dictionary
	var heart_chance: float = 0.0
	if missing_hp > 0:
		heart_chance = clamp(0.25 + (float(missing_hp - 1) / float(max(1, max_hp - 2))) * 0.60, 0.25, 0.85)
		
	if missing_hp > 0 and randf() < heart_chance:
		var heal_amount = 1
		if cuidadosa_stacks > 0 and randf() < 0.10:
			heal_amount += cuidadosa_stacks
			item_heart["name"] = "+%d Vida" % heal_amount
			item_heart["short_name"] = "+%d Vida" % heal_amount
		item_heart["heal_amount"] = heal_amount
		final_reward = item_heart
	else:
		var roll_coin = randf()
		if roll_coin < 0.04:
			final_reward = item_ten_coins
		elif roll_coin < 0.15:
			final_reward = item_five_coins
		elif roll_coin < 0.50:
			final_reward = item_two_coins
		else:
			final_reward = item_one_coin
			
	var is_doubled = false
	if suertuda_chance > 0.0 and randf() < suertuda_chance:
		is_doubled = true
		final_reward["is_doubled"] = true
	final_reward["doubled_by_suertuda"] = is_doubled
	
	# Mostrar y animar la casilla superior semitransparente SIN pausar el juego
	top_mini_reward_banner.visible = true
	top_mini_reward_banner.modulate.a = 0.0
	top_mini_reward_banner.position.y = 40.0
	if mini_reward_bonus:
		mini_reward_bonus.text = ""
		mini_reward_bonus.visible = false
	if mini_reward_text:
		mini_reward_text.text = candidates[0]["name"]
		mini_reward_text.modulate = Color(1.0, 0.92, 0.35)
	if mini_reward_coin_icon:
		mini_reward_coin_icon.visible = candidates[0].get("is_coin", true)
	if mini_reward_icon:
		mini_reward_icon.visible = not candidates[0].get("is_coin", true)
		
	var slide_in := create_tween()
	slide_in.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	slide_in.parallel().tween_property(top_mini_reward_banner, "modulate:a", 1.0, 0.15)
	slide_in.parallel().tween_property(top_mini_reward_banner, "position:y", 80.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	if SoundManager:
		SoundManager.start_roulette_spin()
		
	# Sorteo visual en la casilla superior (duración exacta: 2.0s con desaceleración)
	var spin_steps = 16
	var total_spin_time: float = 2.0
	var weights: Array[float] = []
	var sum_weights: float = 0.0
	for i in range(spin_steps):
		var progress: float = float(i) / float(spin_steps - 1)
		var w: float = lerp(0.04, 0.28, pow(progress, 1.8))
		weights.append(w)
		sum_weights += w
	
	var accumulated_time: float = 0.0
	for i in range(spin_steps):
		var step_dur: float = (weights[i] / sum_weights) * total_spin_time
		accumulated_time += step_dur
		var is_last = (i == spin_steps - 1)
		var item_idx = i % candidates.size()
		
		var timer := get_tree().create_timer(accumulated_time, false)
		timer.timeout.connect(func():
			if not is_instance_valid(top_mini_reward_banner): return
			if is_card_selection_open() or is_shop_open() or is_bazaar_open():
				hide_top_mini_reward()
				return
			if is_last:
				if SoundManager:
					SoundManager.stop_roulette_spin()
					if final_reward["type"] == "heart":
						SoundManager.play_victory()
					else:
						SoundManager.play_coin()
						
				if final_reward.get("is_coin", false):
					if mini_reward_coin_icon:
						mini_reward_coin_icon.visible = true
					if mini_reward_icon:
						mini_reward_icon.visible = false
				else:
					if mini_reward_coin_icon:
						mini_reward_coin_icon.visible = false
					if mini_reward_icon:
						mini_reward_icon.visible = true
						mini_reward_icon.text = final_reward.get("icon", "+Vida")
				if mini_reward_text:
					mini_reward_text.text = final_reward["name"]
					mini_reward_text.modulate = final_reward["color"]
				if mini_reward_bonus:
					mini_reward_bonus.text = "x2" if is_doubled else ""
					mini_reward_bonus.visible = is_doubled
					
				# Punch elástico
				var punch := create_tween()
				punch.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
				punch.tween_property(top_mini_reward_banner, "scale", Vector2(1.15, 1.15), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				punch.tween_property(top_mini_reward_banner, "scale", Vector2.ONE, 0.12)
				
				# Otorgar la recompensa inmediatamente sin esperar
				if on_reward_granted.is_valid():
					on_reward_granted.call(final_reward)
					
				# Mantener en pantalla 1.4s para que el jugador lo vea mientras juega, luego retirar
				var hide_timer := get_tree().create_timer(1.4, false)
				hide_timer.timeout.connect(func():
					if not is_instance_valid(top_mini_reward_banner): return
					var fade_out := create_tween()
					fade_out.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
					fade_out.parallel().tween_property(top_mini_reward_banner, "modulate:a", 0.0, 0.25)
					fade_out.parallel().tween_property(top_mini_reward_banner, "position:y", 40.0, 0.25)
					fade_out.tween_callback(func(): top_mini_reward_banner.visible = false)
				)
			else:
				var c = candidates[item_idx]
				if c.get("is_coin", false):
					if mini_reward_coin_icon:
						mini_reward_coin_icon.visible = true
					if mini_reward_icon:
						mini_reward_icon.visible = false
				else:
					if mini_reward_coin_icon:
						mini_reward_coin_icon.visible = false
					if mini_reward_icon:
						mini_reward_icon.visible = true
						mini_reward_icon.text = c.get("icon", "+Vida")
				if mini_reward_text:
					mini_reward_text.text = c["name"]
					mini_reward_text.modulate = Color(0.85, 0.85, 0.85, 0.85)
		)

func hide_top_mini_reward() -> void:
	if top_mini_reward_banner:
		top_mini_reward_banner.visible = false
		top_mini_reward_banner.modulate.a = 0.0
	if SoundManager:
		SoundManager.stop_roulette_spin()

func play_reward_roulette(current_hp: int, max_hp: int, on_complete: Callable, suertuda_chance: float = 0.0, cuidadosa_stacks: int = 0) -> void:
	if not roulette_panel:
		on_complete.call({"type": "one_coin", "name": "1 Moneda de Oro"})
		return
		
	roulette_panel.visible = true
	roulette_panel.modulate.a = 0.0
	slot_card.pivot_offset = slot_card.size / 2.0
	slot_card.scale = Vector2.ONE
	
	var missing_hp = max(0, max_hp - current_hp)
	
	# Definición de mini recompensas usando el sprite de moneda
	var item_one_coin = {"type": "one_coin", "is_coin": true, "name": "1 Moneda de Oro", "short_name": "+1 Moneda", "color": Color(1.0, 0.92, 0.35)}
	var item_two_coins = {"type": "two_coins", "is_coin": true, "name": "2 Monedas de Oro", "short_name": "+2 Monedas", "color": Color(1.0, 0.92, 0.35)}
	var item_five_coins = {"type": "five_coins", "is_coin": true, "name": "5 Monedas de Oro", "short_name": "+5 Monedas", "color": Color(1.0, 0.92, 0.35)}
	var item_ten_coins = {"type": "ten_coins", "is_coin": true, "name": "10 Monedas de Oro", "short_name": "+10 Monedas", "color": Color(1.0, 0.92, 0.35)}
	var item_heart = {"type": "heart", "is_coin": false, "icon": "Vida", "name": "1 Corazón", "short_name": "+1 Corazón", "color": Color(0.3, 1.0, 0.4)}
	
	# Candidatos que girarán en la ruleta
	var candidates = [item_one_coin, item_two_coins, item_five_coins, item_ten_coins]
	if missing_hp > 0:
		candidates.append(item_heart)
		
	if roulette_coin_icon:
		roulette_coin_icon.visible = candidates[0].get("is_coin", true)
	if roulette_icon:
		roulette_icon.visible = not candidates[0].get("is_coin", true)
		if not candidates[0].get("is_coin", true):
			roulette_icon.text = candidates[0].get("icon", "Vida")
			roulette_icon.modulate = candidates[0]["color"]
		
	# Selección del premio ganador con probabilidades
	var final_reward: Dictionary
	var heart_chance: float = 0.0
	if missing_hp > 0:
		heart_chance = clamp(0.25 + (float(missing_hp - 1) / float(max(1, max_hp - 2))) * 0.60, 0.25, 0.85)
	
	if missing_hp > 0 and randf() < heart_chance:
		# Carta Cuidadosa: 10% de prob. de curación aumentada por cada acumulación
		var heal_amount = 1
		if cuidadosa_stacks > 0 and randf() < 0.10:
			heal_amount += cuidadosa_stacks
			item_heart["name"] = "%d Corazones" % heal_amount
			item_heart["short_name"] = "+%d Corazones" % heal_amount
		item_heart["heal_amount"] = heal_amount
		final_reward = item_heart
	else:
		var roll_coin = randf()
		if roll_coin < 0.04:
			final_reward = item_ten_coins
		elif roll_coin < 0.15:
			final_reward = item_five_coins
		elif roll_coin < 0.50:
			final_reward = item_two_coins
		else:
			final_reward = item_one_coin
		
	# Carta Suertuda: probabilidad de duplicar la recompensa
	var is_doubled = false
	if suertuda_chance > 0.0 and randf() < suertuda_chance:
		is_doubled = true
		final_reward["is_doubled"] = true
		
	final_reward["doubled_by_suertuda"] = is_doubled
	_pending_roulette_reward = final_reward
	_on_roulette_completed_cb = on_complete
	_is_multiplier_spinning = false
	
	if roulette_title:
		roulette_title.text = tr("¡HABITACIÓN DESPEJADA!")
	if roulette_top_row:
		roulette_top_row.visible = true
	if collect_reward_btn:
		collect_reward_btn.visible = true
		collect_reward_btn.text = tr("Continuar >")
	if roulette_buttons_box:
		roulette_buttons_box.visible = false
	if double_reward_btn:
		double_reward_btn.disabled = false
		double_reward_btn.text = tr("2x Ver Anuncio")
		
	roulette_result_label.text = tr("Sorteando recompensa...")
	
	# 1. Oscurecer la pantalla
	var fade_in := create_tween()
	fade_in.tween_property(roulette_panel, "modulate:a", 1.0, 0.2)
	
	if SoundManager:
		SoundManager.start_roulette_spin()
	
	# 2. Girar la ruleta durante ~2.4 segundos con desaceleración progresiva
	var spin_steps = 16
	var current_delay = 0.05
	
	for i in range(spin_steps):
		var step_time = lerp(0.06, 0.26, float(i) / float(spin_steps))
		var is_last = (i == spin_steps - 1)
		var item_idx = i % candidates.size()
		
		var timer := get_tree().create_timer(current_delay)
		timer.timeout.connect(func():
			if not is_instance_valid(roulette_icon): return
			if is_last:
				if SoundManager:
					SoundManager.stop_roulette_spin()
					SoundManager.play_victory()
					
				var is_c: bool = final_reward.get("is_coin", false)
				if roulette_coin_icon:
					roulette_coin_icon.visible = is_c
				if roulette_icon:
					roulette_icon.visible = not is_c
					if not is_c:
						roulette_icon.text = final_reward.get("icon", "Vida")
						roulette_icon.modulate = final_reward["color"]
				var raw_text: String = final_reward.get("short_name", final_reward["name"])
				var display_text: String = tr(raw_text)
				if is_doubled:
					display_text += "  x2"
				roulette_result_label.text = display_text
				roulette_result_label.modulate = final_reward["color"]
				
				var punch := create_tween()
				punch.tween_property(slot_card, "scale", Vector2(1.25, 1.25), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				punch.tween_property(slot_card, "scale", Vector2(1.0, 1.0), 0.12)
				
				# Mostrar botones interactivos para Duplicar o Continuar
				punch.tween_callback(func():
					if roulette_buttons_box:
						roulette_buttons_box.visible = true
						roulette_buttons_box.modulate.a = 0.0
						var btn_tw := create_tween()
						btn_tw.tween_property(roulette_buttons_box, "modulate:a", 1.0, 0.2)
				)
			else:
				var c = candidates[item_idx]
				var is_c: bool = c.get("is_coin", false)
				if roulette_coin_icon:
					roulette_coin_icon.visible = is_c
				if roulette_icon:
					roulette_icon.visible = not is_c
					if not is_c:
						roulette_icon.text = c.get("icon", "Vida")
						roulette_icon.modulate = c["color"]
				slot_card.scale = Vector2(1.04, 1.04) if (i % 2 == 0) else Vector2(0.96, 0.96)
		)
		current_delay += step_time

func _on_collect_reward_button_pressed() -> void:
	if _is_multiplier_spinning:
		return
	if SoundManager:
		SoundManager.stop_roulette_spin()
	if roulette_buttons_box:
		roulette_buttons_box.visible = false
	var fade_out := create_tween()
	fade_out.tween_property(roulette_panel, "modulate:a", 0.0, 0.25)
	fade_out.tween_callback(func():
		roulette_panel.visible = false
		if _on_roulette_completed_cb.is_valid():
			_on_roulette_completed_cb.call(_pending_roulette_reward)
	)

func _on_double_reward_button_pressed() -> void:
	if _is_multiplier_spinning or _is_ad_active:
		return
	_is_multiplier_spinning = true
	
	if SoundManager:
		SoundManager.start_roulette_spin()
	
	if double_reward_btn:
		double_reward_btn.disabled = true
	if roulette_top_row:
		roulette_top_row.visible = false
	if collect_reward_btn:
		collect_reward_btn.visible = false
		
	if roulette_title:
		roulette_title.text = tr("¡RULETA MULTIPLICADORA!")
		
	if roulette_coin_icon:
		roulette_coin_icon.visible = false
	if roulette_icon:
		roulette_icon.visible = true
		
	# Sectores solicitados: x2, x2, x2, x3, x3, x4, x5
	var multiplier_pool = [
		{"mult": 2, "icon": "x2", "color": Color(1.0, 0.9, 0.25)},
		{"mult": 2, "icon": "x2", "color": Color(1.0, 0.9, 0.25)},
		{"mult": 2, "icon": "x2", "color": Color(1.0, 0.9, 0.25)},
		{"mult": 3, "icon": "x3", "color": Color(0.25, 0.85, 1.0)},
		{"mult": 3, "icon": "x3", "color": Color(0.25, 0.85, 1.0)},
		{"mult": 4, "icon": "x4", "color": Color(0.85, 0.45, 1.0)},
		{"mult": 5, "icon": "x5", "color": Color(1.0, 0.82, 0.05)}
	]
	
	var chosen_item: Dictionary = multiplier_pool.pick_random()
	var chosen_mult: int = chosen_item["mult"]
	
	# 26 pasos calculados para que la desaceleración sume exactamente 5.0 segundos
	var num_steps = 26
	var raw_delays: Array[float] = []
	var sum_raw: float = 0.0
	for i in range(num_steps):
		var t = float(i) / float(num_steps - 1)
		var d = lerp(0.06, 0.50, t * t)
		raw_delays.append(d)
		sum_raw += d
		
	var target_total_time: float = 5.0
	var current_delay: float = 0.0
	
	for i in range(num_steps):
		var step_time = raw_delays[i] * (target_total_time / sum_raw)
		var is_last = (i == num_steps - 1)
		var item_idx = i % multiplier_pool.size()
		
		var timer := get_tree().create_timer(current_delay)
		timer.timeout.connect(func():
			if not is_instance_valid(roulette_icon): return
			if is_last:
				_is_multiplier_spinning = false
				if SoundManager:
					SoundManager.stop_roulette_spin()
					SoundManager.play_victory()
				if roulette_coin_icon:
					roulette_coin_icon.visible = false
				if roulette_icon:
					roulette_icon.visible = true
				roulette_icon.text = chosen_item["icon"]
				roulette_icon.modulate = chosen_item["color"]
				
				var suertuda_mult = 2 if _pending_roulette_reward.get("doubled_by_suertuda", false) else 1
				var total_mult = mini(6, chosen_mult * suertuda_mult)
				_pending_roulette_reward["multiplier"] = total_mult
				_pending_roulette_reward["is_doubled"] = true
				
				var rew_type = _pending_roulette_reward.get("type", "")
				var final_text = ""
				var is_spanish: bool = TranslationServer.get_locale().begins_with("es")
				if rew_type.ends_with("coin") or rew_type.ends_with("coins"):
					var base_coins = 1
					match rew_type:
						"one_coin": base_coins = 1
						"two_coins": base_coins = 2
						"five_coins": base_coins = 5
						"ten_coins": base_coins = 10
					var total_coins = base_coins * total_mult
					final_text = ("+%d Moneda%s  (x%d" if is_spanish else "+%d Coin%s  (x%d") % [total_coins, ("s" if total_coins > 1 else ""), chosen_mult]
				elif rew_type == "heart":
					var base_heal = _pending_roulette_reward.get("heal_amount", 1)
					var total_heal = base_heal * total_mult
					if is_spanish:
						final_text = "+%d Corazón%s  (x%d" % [total_heal, ("es" if total_heal > 1 else ""), chosen_mult]
					else:
						final_text = "+%d Heart%s  (x%d" % [total_heal, ("s" if total_heal > 1 else ""), chosen_mult]
				else:
					var raw_n: String = _pending_roulette_reward.get("short_name", "")
					final_text = "%s  (x%d" % [tr(raw_n), chosen_mult]
					
				if suertuda_mult > 1:
					pass # bonus symbol removed
				final_text += ")"
				
				roulette_result_label.text = final_text
				roulette_result_label.modulate = chosen_item["color"]
				if roulette_title:
					roulette_title.text = tr("¡PREMIO MULTIPLICADO!")
					
				var punch := create_tween()
				punch.tween_property(slot_card, "scale", Vector2(1.35, 1.35), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				punch.tween_property(slot_card, "scale", Vector2.ONE, 0.12)
				punch.tween_callback(func():
					if collect_reward_btn:
						collect_reward_btn.visible = true
						collect_reward_btn.text = tr("Continuar >")
						collect_reward_btn.modulate.a = 0.0
						var btn_tw := create_tween()
						btn_tw.tween_property(collect_reward_btn, "modulate:a", 1.0, 0.2)
				)
			else:
				var m = multiplier_pool[item_idx]
				if roulette_coin_icon:
					roulette_coin_icon.visible = false
				if roulette_icon:
					roulette_icon.visible = true
				roulette_icon.text = m["icon"]
				roulette_icon.modulate = m["color"]
				roulette_result_label.text = tr("Girando ruleta multiplicadora...")
				slot_card.scale = Vector2(1.06, 1.06) if (i % 2 == 0) else Vector2(0.94, 0.94)
		)
		current_delay += step_time

func _refresh_roulette_texts() -> void:
	if not roulette_panel:
		return
	if collect_reward_btn:
		collect_reward_btn.text = tr("Continuar >")
	if double_reward_btn:
		double_reward_btn.text = tr("2x Ver Anuncio")
	if shop_menu_btn:
		shop_menu_btn.text = tr("Tienda")
	if _is_multiplier_spinning:
		if roulette_title:
			roulette_title.text = tr("¡RULETA MULTIPLICADORA!")
	elif _pending_roulette_reward.get("is_doubled", false) or _pending_roulette_reward.get("multiplier", 1) > 1:
		if roulette_title:
			roulette_title.text = tr("¡PREMIO MULTIPLICADO!")
	else:
		if roulette_title:
			roulette_title.text = tr("¡HABITACIÓN DESPEJADA!")
			
	if not _pending_roulette_reward.is_empty() and roulette_result_label:
		if _pending_roulette_reward.has("multiplier") and _pending_roulette_reward["multiplier"] > 1 and not _pending_roulette_reward.get("doubled_by_suertuda", false):
			var mult = _pending_roulette_reward["multiplier"]
			var rew_type = _pending_roulette_reward.get("type", "")
			var is_spanish: bool = TranslationServer.get_locale().begins_with("es")
			if rew_type.ends_with("coin") or rew_type.ends_with("coins"):
				var base_coins = 1
				match rew_type:
					"one_coin": base_coins = 1
					"two_coins": base_coins = 2
					"five_coins": base_coins = 5
					"ten_coins": base_coins = 10
				var total_coins = base_coins * mult
				roulette_result_label.text = ("+%d Moneda%s  (x%d)" if is_spanish else "+%d Coin%s  (x%d)") % [total_coins, ("es" if total_coins > 1 else ""), mult]
			elif rew_type == "heart":
				var base_heal = _pending_roulette_reward.get("heal_amount", 1)
				var total_heal = base_heal * mult
				if is_spanish:
					roulette_result_label.text = "+%d Corazón%s  (x%d)" % [total_heal, ("es" if total_heal > 1 else ""), mult]
				else:
					roulette_result_label.text = "+%d Heart%s  (x%d)" % [total_heal, ("s" if total_heal > 1 else ""), mult]
			else:
				var raw_n: String = _pending_roulette_reward.get("short_name", "")
				roulette_result_label.text = "%s  (x%d)" % [tr(raw_n), mult]
		else:
			var raw_text: String = _pending_roulette_reward.get("short_name", _pending_roulette_reward.get("name", ""))
			var display_text: String = tr(raw_text)
			if _pending_roulette_reward.get("is_doubled", false) or _pending_roulette_reward.get("doubled_by_suertuda", false):
					display_text += "  x2"
			roulette_result_label.text = display_text

func show_card_selection(cards_list: Array[Dictionary], completed_levels: int) -> void:
	_last_completed_levels = completed_levels
	_is_selecting_card = false
	hide_top_mini_reward()
	if not card_selection_panel or not cards_container:
		return
		
	if virtual_joystick:
		virtual_joystick._stop_dragging()
		
	if card_title_label:
		card_title_label.text = tr("¡%d NIVELES COMPLETADOS!") % completed_levels
	var sub_lbl: Label = card_selection_panel.get_node_or_null("VBox/Subtitle")
	if sub_lbl:
		sub_lbl.text = tr("Elige una carta comodín para continuar")
		
	# Limpiar cartas anteriores
	for child in cards_container.get_children():
		child.queue_free()
		
	# Hasta 4 cartas en una fila; con más, dos filas de 3
	var card_w: float = CARD_WIDTH_SINGLE
	if cards_list.size() > 4:
		card_w = 226.0
	elif cards_list.size() == 4:
		card_w = 276.0
	cards_container.columns = cards_list.size() if cards_list.size() in [1, 2, 3, 4] else 3

	for i in range(cards_list.size()):
		var card = cards_list[i]
		if not card.has("current_level"):
			card["current_level"] = completed_levels
		_mark_combo(card)
		var card_ui: CardUI = CARD_UI_SCENE.instantiate()
		card_ui.set_card_width(card_w)
		card_ui.setup(card, false)
		card_ui.set_face_down(true)
		card_ui.card_selected.connect(_on_card_button_clicked)
		cards_container.add_child(card_ui)
		UIMotion.enter(card_ui, 0.05 + float(i) * 0.10, Vector2(0, 320), 0.7, 0.42)
		card_ui.reveal_flip(0.42 + float(i) * 0.14)
		
	if cards_scroll:
		cards_scroll.scroll_vertical = 0
		
	card_selection_panel.visible = true
	card_selection_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(card_selection_panel, "modulate:a", 1.0, 0.25)
	UIMotion.enter(card_title_label, 0.05, Vector2(0, -50), 0.7)
	UIMotion.enter(sub_lbl, 0.15, Vector2(0, -30))

func _on_card_button_clicked(card_id: String) -> void:
	if _is_selecting_card:
		return
	if SoundManager:
		SoundManager.play_card()
	if card_id == "bono_rerun":
		rerun_cards_requested.emit()
	else:
		_is_selecting_card = true
		for c in cards_container.get_children():
			if c is CardUI and c.card_data.get("id", "") == card_id:
				UIMotion.punch(c, 1.14, 0.2)
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(card_selection_panel, "modulate:a", 0.0, 0.2)
		tween.tween_callback(func():
			card_selection_panel.visible = false
			_is_selecting_card = false
			card_chosen.emit(card_id)
		)

func play_room_transition(title_text: String, on_midpoint: Callable, on_complete: Callable = Callable()) -> void:
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(on_midpoint)
	tween.tween_interval(0.04)
	tween.tween_property(fade_rect, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		_show_room_banner(title_text)
		if on_complete.is_valid():
			on_complete.call()
	)

func _show_room_banner(text: String) -> void:
	if not banner_label:
		return
	banner_label.text = tr(text)
	banner_label.scale = Vector2(0.8, 0.8)
	banner_label.pivot_offset = banner_label.size / 2.0
	
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.parallel().tween_property(banner_label, "modulate:a", 1.0, 0.20)
	tween.parallel().tween_property(banner_label, "scale", Vector2(1.15, 1.15), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(banner_label, "scale", Vector2.ONE, 0.08)
	tween.tween_interval(0.65)
	tween.tween_property(banner_label, "modulate:a", 0.0, 0.25)

var _debug_toast_tween: Tween = null

func show_debug_toast(text: String) -> void:
	if not banner_label:
		return
	if _debug_toast_tween and _debug_toast_tween.is_valid():
		_debug_toast_tween.kill()
		_debug_toast_tween = null
	banner_label.text = text
	banner_label.scale = Vector2(0.9, 0.9)
	banner_label.pivot_offset = banner_label.size / 2.0
	banner_label.modulate.a = 0.0
	banner_label.visible = true
	
	_debug_toast_tween = create_tween()
	_debug_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_debug_toast_tween.parallel().tween_property(banner_label, "modulate:a", 1.0, 0.12)
	_debug_toast_tween.parallel().tween_property(banner_label, "scale", Vector2(1.08, 1.08), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_debug_toast_tween.tween_property(banner_label, "scale", Vector2.ONE, 0.08)
	_debug_toast_tween.tween_interval(1.15)
	_debug_toast_tween.tween_property(banner_label, "modulate:a", 0.0, 0.25)
	_debug_toast_tween.tween_callback(func():
		if banner_label:
			banner_label.visible = false
	)

func show_hazard_warning(hazard_name: String, color: Color = Color(1.0, 0.65, 0.2, 1.0)) -> void:
	if not hazard_label:
		return
	if _hazard_pulse_tween and _hazard_pulse_tween.is_valid():
		_hazard_pulse_tween.kill()
		_hazard_pulse_tween = null
	if hazard_name.is_empty():
		hazard_label.visible = false
		return
	hazard_label.text = tr("peligro ambiental: %s") % tr(hazard_name)
	hazard_label.add_theme_color_override("font_color", color)
	hazard_label.visible = true
	hazard_label.modulate.a = 0.0
	hazard_label.scale = Vector2(0.85, 0.85)
	hazard_label.pivot_offset = hazard_label.size / 2.0
	
	# Animación de entrada suave
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.parallel().tween_property(hazard_label, "modulate:a", 1.0, 0.28)
	tw.parallel().tween_property(hazard_label, "scale", Vector2(1.06, 1.06), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(hazard_label, "scale", Vector2.ONE, 0.12)
	# Al concluir la entrada, mantener un parpadeo/latido suave constante en bucle
	tw.tween_callback(func():
		if not is_instance_valid(hazard_label) or not hazard_label.visible:
			return
		if _hazard_pulse_tween and _hazard_pulse_tween.is_valid():
			_hazard_pulse_tween.kill()
		_hazard_pulse_tween = create_tween()
		_hazard_pulse_tween.set_loops()
		_hazard_pulse_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_hazard_pulse_tween.tween_property(hazard_label, "modulate:a", 0.40, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hazard_pulse_tween.parallel().tween_property(hazard_label, "scale", Vector2(0.96, 0.96), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hazard_pulse_tween.tween_property(hazard_label, "modulate:a", 1.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hazard_pulse_tween.parallel().tween_property(hazard_label, "scale", Vector2.ONE, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	)
	_hazard_pulse_tween = tw

func _get_time_vignette_node() -> ColorRect:
	var v = get_node_or_null("VignetteLayer/TimeVignetteOverlay") as ColorRect
	if not v:
		v = get_node_or_null("Control/TimeVignetteOverlay") as ColorRect
	return v

func set_time_vignette_phase(is_fast: bool) -> void:
	if not time_vignette or not is_instance_valid(time_vignette):
		time_vignette = _get_time_vignette_node()
		if not time_vignette:
			_create_time_vignette_fallback()
	if not time_vignette:
		return
		
	if _vignette_tween and _vignette_tween.is_valid():
		_vignette_tween.kill()
		_vignette_tween = null
		
	time_vignette.visible = true
	# Azul si se ralentiza el tiempo (fase lenta), Rojo si se acelera el tiempo (fase rápida)
	# 50% más transparente (alpha = 0.40) para un efecto suave y que no opaque la pantalla
	var target_col: Color = Color(1.0, 0.16, 0.20, 0.40) if is_fast else Color(0.15, 0.55, 1.0, 0.40)
	
	_vignette_tween = create_tween()
	_vignette_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	
	if time_vignette.modulate.a <= 0.05:
		time_vignette.modulate = Color(target_col.r, target_col.g, target_col.b, 0.0)
		_vignette_tween.tween_property(time_vignette, "modulate", target_col, 0.40).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_vignette_tween.tween_property(time_vignette, "modulate", target_col, 0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func hide_time_vignette() -> void:
	if _vignette_tween and _vignette_tween.is_valid():
		_vignette_tween.kill()
		_vignette_tween = null
	if time_vignette and time_vignette.visible:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(time_vignette, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			if time_vignette:
				time_vignette.visible = false
		)
		_vignette_tween = tw
	elif time_vignette:
		time_vignette.visible = false

func _create_time_vignette_fallback() -> void:
	var v_layer = get_node_or_null("VignetteLayer") as CanvasLayer
	if not v_layer:
		v_layer = CanvasLayer.new()
		v_layer.name = "VignetteLayer"
		v_layer.layer = 10
		add_child(v_layer)
		
	var rect := ColorRect.new()
	rect.name = "TimeVignetteOverlay"
	rect.layout_mode = 3
	rect.anchors_preset = Control.PRESET_FULL_RECT
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.grow_horizontal = Control.GROW_DIRECTION_BOTH
	rect.grow_vertical = Control.GROW_DIRECTION_BOTH
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate = Color(1, 1, 1, 0)
	rect.visible = false
	
	var shader_res = load("res://shaders/time_vignette.gdshader")
	if shader_res is Shader:
		var mat := ShaderMaterial.new()
		mat.shader = shader_res
		rect.material = mat
		
	v_layer.add_child(rect)
	time_vignette = rect

func hide_hazard_warning() -> void:
	hide_time_vignette()
	if _hazard_pulse_tween and _hazard_pulse_tween.is_valid():
		_hazard_pulse_tween.kill()
		_hazard_pulse_tween = null
	if hazard_label and hazard_label.visible:
		var fade_tw := create_tween()
		fade_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade_tw.tween_property(hazard_label, "modulate:a", 0.0, 0.25)
		fade_tw.tween_callback(func():
			if hazard_label:
				hazard_label.visible = false
		)
		_hazard_pulse_tween = fade_tw
	elif hazard_label:
		hazard_label.visible = false

func show_game_over(final_room: int, can_revive: bool = true, enemies_killed: int = 0, next_gold: int = 0, is_hard_mode: bool = false, gold_lost: int = 0, final_gold: int = 0, minibosses_killed: int = -1, chips: int = -1, tickets: int = -1) -> void:
	hide_hazard_warning()
	if pause_button:
		pause_button.visible = false
	if pause_panel and pause_panel.visible:
		pause_panel.visible = false
	if card_selection_panel and card_selection_panel.visible:
		card_selection_panel.visible = false
	_is_selecting_card = false
	if game_over_panel:
		game_over_panel.visible = true
		_last_game_over_data = {
			"final_room": final_room,
			"can_revive": can_revive,
			"enemies_killed": enemies_killed,
			"next_gold": next_gold,
			"is_hard_mode": is_hard_mode,
			"gold_lost": gold_lost,
			"final_gold": final_gold,
			"minibosses_killed": minibosses_killed if minibosses_killed >= 0 else CombatRoom.total_bosses_killed_run,
			"chips": chips if chips >= 0 else _current_hud_chips,
			"tickets": tickets if tickets >= 0 else _current_hud_tickets
		}
		_apply_game_over_styles()
		_refresh_game_over_text()
		_animate_game_over_entrance()

func _game_over_label(node_name: String) -> Label:
	return game_over_panel.find_child(node_name, true, false) as Label

## Valores finales de cada tarjeta de la pantalla de muerte.
func _game_over_stats() -> Dictionary:
	return {
		"EnemyKillLabel": int(_last_game_over_data.get("enemies_killed", 0)),
		"MinibossLabel": int(_last_game_over_data.get("minibosses_killed", CombatRoom.total_bosses_killed_run)),
		"CoinLabel": int(_last_game_over_data.get("final_gold", _last_game_over_data.get("next_gold", 0))),
		"FichaLabel": int(_last_game_over_data.get("chips", _current_hud_chips)),
		"TicketLabel": int(_last_game_over_data.get("tickets", _current_hud_tickets))
	}

func _refresh_game_over_text() -> void:
	if not game_over_panel or _last_game_over_data.is_empty():
		return
	_game_over_label("TitleLabel").text = tr("HAS CAÍDO")
	var mode_name: String = tr("Modo Difícil") if _last_game_over_data.get("is_hard_mode", false) else tr("Modo Normal")
	_game_over_label("RoomLabel").text = tr("Nivel %d (%s)") % [int(_last_game_over_data.get("final_room", 1)), mode_name]

	var stats: Dictionary = _game_over_stats()
	for lbl_name in stats:
		_game_over_label(lbl_name).text = str(stats[lbl_name])

	if revive_btn:
		revive_btn.visible = _last_game_over_data.get("can_revive", true)
		revive_btn.text = tr("Revivir (anuncio)")
	if restart_btn:
		restart_btn.visible = true
		restart_btn.text = tr("Volver al lobby")

func _animate_game_over_entrance() -> void:
	if not game_over_panel:
		return
	_stop_game_over_idle_fx()
	if _game_over_tween and _game_over_tween.is_valid():
		_game_over_tween.kill()

	var title: Label = _game_over_label("TitleLabel")
	var room: Label = _game_over_label("RoomLabel")
	var cards: Array[Node] = game_over_panel.find_child("StatsHBox", true, false).get_children()
	var stats: Dictionary = _game_over_stats()

	# Estado inicial: todo oculto y pequeño (el panel ya tiene su tamaño final)
	game_over_panel.modulate.a = 0.0
	var items: Array[Control] = [title, room, restart_btn, revive_btn]
	for c in cards:
		items.append(c as Control)
	for it in items:
		it.modulate.a = 0.0
	for lbl_name in stats:
		_game_over_label(lbl_name).text = "0"

	if SoundManager:
		SoundManager.vibrate_death()

	_game_over_tween = create_tween().set_parallel(true)
	_game_over_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_game_over_tween.tween_property(game_over_panel, "modulate:a", 1.0, 0.25)

	# 1. Título y nivel
	_pop_in(title, 0.10, 1.6, 0.30)
	_pop_in(room, 0.28, 0.8, 0.22)

	# 2. Casillas escalonadas con conteo de números
	for i in range(cards.size()):
		var at: float = 0.40 + float(i) * 0.08
		_pop_in(cards[i] as Control, at, 0.6, 0.26)
		_game_over_tween.tween_callback(func(): if SoundManager: SoundManager.play_card()).set_delay(at)
		for lbl_name in stats:
			var lbl: Label = cards[i].find_child(lbl_name, true, false) as Label
			if lbl and stats[lbl_name] > 0:
				_game_over_tween.tween_method(func(v: float): lbl.text = str(int(round(v))), 0.0, float(stats[lbl_name]), 0.45)\
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(at + 0.08)
	if int(stats["CoinLabel"]) > 0:
		_game_over_tween.tween_callback(func(): if SoundManager: SoundManager.play_coin()).set_delay(0.95)

	# 3. Botones
	_pop_in(restart_btn, 0.75, 0.7, 0.26)
	_pop_in(revive_btn, 0.82, 0.7, 0.26)

	_game_over_tween.chain().tween_callback(func():
		_refresh_game_over_text()
		_start_game_over_idle_fx()
	)

## Aparición con rebote dentro de _game_over_tween. El pivote se fija al empezar, con el tamaño ya calculado.
func _pop_in(node: Control, delay: float, from_scale: float, duration: float) -> void:
	_game_over_tween.tween_callback(func():
		node.pivot_offset = node.size * 0.5
		node.scale = Vector2.ONE * from_scale
	).set_delay(delay)
	_game_over_tween.tween_property(node, "modulate:a", 1.0, duration * 0.6).set_delay(delay)
	_game_over_tween.tween_property(node, "scale", Vector2.ONE, duration).from(Vector2.ONE * from_scale)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)

func _start_game_over_idle_fx() -> void:
	if not game_over_panel or not game_over_panel.visible:
		return
	var r_btn: Button = game_over_panel.find_child("ReviveButton", true, false)
	if not r_btn or not r_btn.visible:
		return
	var b_size = r_btn.custom_minimum_size if r_btn.custom_minimum_size != Vector2.ZERO else r_btn.size
	r_btn.pivot_offset = b_size * 0.5
	if not r_btn.mouse_entered.is_connected(_stop_game_over_idle_fx):
		r_btn.mouse_entered.connect(_stop_game_over_idle_fx)
	if not r_btn.mouse_exited.is_connected(_start_game_over_idle_fx):
		r_btn.mouse_exited.connect(_start_game_over_idle_fx)
	if _game_over_idle_tween and _game_over_idle_tween.is_valid():
		_game_over_idle_tween.kill()
	_game_over_idle_tween = create_tween().set_loops()
	_game_over_idle_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_game_over_idle_tween.tween_property(r_btn, "scale", Vector2(1.035, 1.035), 0.75)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_game_over_idle_tween.tween_property(r_btn, "scale", Vector2.ONE, 0.75)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _stop_game_over_idle_fx() -> void:
	if _game_over_idle_tween and _game_over_idle_tween.is_valid():
		_game_over_idle_tween.kill()
		_game_over_idle_tween = null
	if game_over_panel:
		var r_btn: Button = game_over_panel.find_child("ReviveButton", true, false)
		if is_instance_valid(r_btn):
			r_btn.scale = Vector2.ONE

## Oculta los controles y las barras mientras dura la animación de muerte y el menú final
func begin_death_cinematic() -> void:
	hide_hazard_warning()
	_cinematic_hidden.clear()
	for n in [top_bar, pause_button, gold_indicator, chip_indicator, ticket_indicator, virtual_joystick, dash_button, streak_display, boss_bar, banner_label, $Control/AudioControls]:
		if n and n.visible:
			n.visible = false
			_cinematic_hidden.append(n)
	combo_popup.visible = false

func _end_death_cinematic() -> void:
	for n in _cinematic_hidden:
		n.visible = true
	_cinematic_hidden.clear()

func hide_game_over() -> void:
	_end_death_cinematic()
	if _game_over_tween and _game_over_tween.is_valid():
		_game_over_tween.kill()
		_game_over_tween = null
	if _game_over_idle_tween and _game_over_idle_tween.is_valid():
		_game_over_idle_tween.kill()
		_game_over_idle_tween = null
	if pause_button:
		pause_button.visible = true
	if game_over_panel:
		game_over_panel.visible = false

func open_credits_modal() -> void:
	if credits_modal:
		_refresh_credits_texts()
		credits_modal.visible = true
		credits_modal.modulate.a = 0.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(credits_modal, "modulate:a", 1.0, 0.2)

func _refresh_credits_texts() -> void:
	if not credits_modal:
		return
	var title_lbl: Label = credits_modal.get_node_or_null("VBox/Title")
	if title_lbl:
		title_lbl.text = tr("CRÉDITOS Y ATRIBUCIONES")
	if close_credits_btn:
		close_credits_btn.text = tr("Cerrar")
	var credits_text: RichTextLabel = credits_modal.get_node_or_null("VBox/CreditsText")
	if credits_text:
		var is_en = TranslationServer.get_locale().begins_with("en")
		credits_text.text = CREDITS_TEXT_EN if is_en else CREDITS_TEXT_ES

func close_credits_modal() -> void:
	if credits_modal and credits_modal.visible:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(credits_modal, "modulate:a", 0.0, 0.18)
		tw.tween_callback(func():
			credits_modal.visible = false
			get_tree().paused = false
		)

func _on_toggle_sfx_pressed() -> void:
	if SoundManager:
		var is_muted = SoundManager.toggle_sfx_mute()
		if not is_muted:
			SoundManager.play_click()
	_update_audio_buttons_ui()

func _on_toggle_music_pressed() -> void:
	if SoundManager:
		SoundManager.toggle_music_mute()
	_update_audio_buttons_ui()

func _on_sfx_mute_changed(_is_muted: bool) -> void:
	_update_audio_buttons_ui()

func _on_music_mute_changed(_is_muted: bool) -> void:
	_update_audio_buttons_ui()

func _update_audio_buttons_ui() -> void:
	if not SoundManager:
		return
	if btn_toggle_sfx:
		btn_toggle_sfx.icon = TEX_MENU_SOUNDS
		btn_toggle_sfx.expand_icon = true
		if SoundManager.sfx_muted or SoundManager.sfx_volume <= 0.001:
			btn_toggle_sfx.text = "  " + tr("SFX (Off)")
			_apply_audio_btn_style(btn_toggle_sfx, true)
		else:
			btn_toggle_sfx.text = "  " + tr("SFX")
			_apply_audio_btn_style(btn_toggle_sfx, false)
			
	if btn_toggle_music:
		btn_toggle_music.icon = TEX_MENU_MUSIC
		btn_toggle_music.expand_icon = true
		if SoundManager.music_muted or SoundManager.music_volume <= 0.001:
			btn_toggle_music.text = "  " + tr("Música (Off)")
			_apply_audio_btn_style(btn_toggle_music, true)
		else:
			btn_toggle_music.text = "  " + tr("Música")
			_apply_audio_btn_style(btn_toggle_music, false)

	if btn_pause_sfx:
		btn_pause_sfx.icon = TEX_MENU_SOUNDS
		btn_pause_sfx.expand_icon = true
		btn_pause_sfx.text = ""
		btn_pause_sfx.modulate = Color(1.0, 1.0, 1.0, 0.45) if (SoundManager.sfx_muted or SoundManager.sfx_volume <= 0.001) else Color.WHITE

	if btn_pause_music:
		btn_pause_music.icon = TEX_MENU_MUSIC
		btn_pause_music.expand_icon = true
		btn_pause_music.text = ""
		btn_pause_music.modulate = Color(1.0, 1.0, 1.0, 0.45) if (SoundManager.music_muted or SoundManager.music_volume <= 0.001) else Color.WHITE

	if btn_pause_vibration and SoundManager:
		btn_pause_vibration.expand_icon = true
		btn_pause_vibration.text = ""
		btn_pause_vibration.icon = TEX_MENU_VIB_ON if SoundManager.vibration_enabled else TEX_MENU_VIB_OFF

	_update_pause_fullscreen_button_ui()
	_update_pause_performance_button_ui()

	if label_sfx_val:
		label_sfx_val.text = "%d%%" % int(SoundManager.sfx_volume * 100.0)
	if label_music_val:
		label_music_val.text = "%d%%" % int(SoundManager.music_volume * 100.0)
		
	if slider_sfx and not slider_sfx.has_focus():
		slider_sfx.set_value_no_signal(SoundManager.sfx_volume)
	if slider_music and not slider_music.has_focus():
		slider_music.set_value_no_signal(SoundManager.music_volume)

func _setup_pause_audio_controls() -> void:
	if slider_sfx and SoundManager:
		slider_sfx.set_value_no_signal(SoundManager.sfx_volume)
		if not slider_sfx.value_changed.is_connected(_on_sfx_slider_changed):
			slider_sfx.value_changed.connect(_on_sfx_slider_changed)
			
	if slider_music and SoundManager:
		slider_music.set_value_no_signal(SoundManager.music_volume)
		if not slider_music.value_changed.is_connected(_on_music_slider_changed):
			slider_music.value_changed.connect(_on_music_slider_changed)
			
	if btn_pause_sfx:
		if not btn_pause_sfx.pressed.is_connected(_on_pause_toggle_sfx_pressed):
			btn_pause_sfx.pressed.connect(_on_pause_toggle_sfx_pressed)
			
	if btn_pause_music:
		if not btn_pause_music.pressed.is_connected(_on_pause_toggle_music_pressed):
			btn_pause_music.pressed.connect(_on_pause_toggle_music_pressed)
			
	if btn_pause_vibration:
		if not btn_pause_vibration.pressed.is_connected(_on_pause_toggle_vibration_pressed):
			btn_pause_vibration.pressed.connect(_on_pause_toggle_vibration_pressed)
			
	if btn_pause_fullscreen:
		if not btn_pause_fullscreen.pressed.is_connected(_on_pause_toggle_fullscreen_pressed):
			btn_pause_fullscreen.pressed.connect(_on_pause_toggle_fullscreen_pressed)
			
	if btn_pause_performance:
		if not btn_pause_performance.pressed.is_connected(_on_pause_toggle_performance_pressed):
			btn_pause_performance.pressed.connect(_on_pause_toggle_performance_pressed)

func _is_fullscreen() -> bool:
	if OS.has_feature("web"):
		var val = JavaScriptBridge.eval("Boolean(document.fullscreenElement || document.webkitFullscreenElement)")
		if val != null and bool(val):
			return true
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN

func _update_pause_fullscreen_button_ui() -> void:
	if not btn_pause_fullscreen:
		return
	btn_pause_fullscreen.expand_icon = true
	btn_pause_fullscreen.text = ""
	var full: bool = _is_fullscreen()
	btn_pause_fullscreen.icon = TEX_MENU_FULL_ON if full else TEX_MENU_FULL_OFF

func _update_pause_performance_button_ui() -> void:
	if not btn_pause_performance:
		return
	btn_pause_performance.expand_icon = true
	btn_pause_performance.text = ""
	var perf: bool = GameSettings.is_performance_mode() if GameSettings else false
	btn_pause_performance.icon = TEX_MENU_PERF_ON if perf else TEX_MENU_PERF_OFF

func _on_pause_toggle_performance_pressed() -> void:
	if SoundManager:
		SoundManager.play_click()
	if GameSettings:
		GameSettings.toggle_performance_mode()
	_update_pause_performance_button_ui()

func _on_pause_toggle_fullscreen_pressed() -> void:
	if SoundManager:
		SoundManager.play_click()
	var full: bool = _is_fullscreen()
	if full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if OS.has_feature("web"):
			JavaScriptBridge.eval("if (document.exitFullscreen) { document.exitFullscreen(); } else if (document.webkitExitFullscreen) { document.webkitExitFullscreen(); }")
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if OS.has_feature("web"):
			JavaScriptBridge.eval("var c = document.getElementById('canvas') || document.documentElement; if (c.requestFullscreen) { c.requestFullscreen(); } else if (c.webkitRequestFullscreen) { c.webkitRequestFullscreen(); }")
	var tw := create_tween()
	tw.tween_interval(0.1)
	tw.tween_callback(_update_pause_fullscreen_button_ui)

var _last_slider_sfx_sound_time: float = 0.0

func _on_sfx_slider_changed(value: float) -> void:
	if SoundManager:
		SoundManager.set_sfx_volume(value)
		if label_sfx_val:
			label_sfx_val.text = "%d%%" % int(value * 100.0)
		_update_audio_buttons_ui()
		var now: float = Time.get_ticks_msec() / 1000.0
		if now - _last_slider_sfx_sound_time > 0.09:
			_last_slider_sfx_sound_time = now
			SoundManager.play_click()

func _on_music_slider_changed(value: float) -> void:
	if SoundManager:
		SoundManager.set_music_volume(value)
		if label_music_val:
			label_music_val.text = "%d%%" % int(value * 100.0)
		_update_audio_buttons_ui()

func _on_pause_toggle_sfx_pressed() -> void:
	if SoundManager:
		var is_muted = SoundManager.toggle_sfx_mute()
		if not is_muted:
			SoundManager.play_click()
		_update_audio_buttons_ui()

func _on_pause_toggle_music_pressed() -> void:
	if SoundManager:
		SoundManager.toggle_music_mute()
		_update_audio_buttons_ui()

func _on_pause_toggle_vibration_pressed() -> void:
	if SoundManager:
		SoundManager.toggle_vibration()
		SoundManager.play_click()
	_update_audio_buttons_ui()

func _on_vibration_toggled(_is_enabled: bool) -> void:
	_update_audio_buttons_ui()

func _on_sfx_volume_changed(_vol: float) -> void:
	_update_audio_buttons_ui()

func _on_music_volume_changed(_vol: float) -> void:
	_update_audio_buttons_ui()

func is_game_over() -> bool:
	return game_over_panel != null and game_over_panel.visible

func is_card_selection_open() -> bool:
	return card_selection_panel != null and card_selection_panel.visible

func is_pause_open() -> bool:
	return pause_panel != null and pause_panel.visible

func toggle_pause() -> void:
	if is_pause_open():
		close_pause_menu()
	else:
		open_pause_menu()

func open_pause_menu() -> void:
	if is_game_over() or is_card_selection_open() or is_shop_open() or is_bazaar_open() or (credits_modal and credits_modal.visible):
		return
	if not pause_panel:
		return
		
	get_tree().paused = true
	_is_dragging_deck = false
	_is_swiping_deck = false
	
	_deck_cards.clear()
	if active_cards_provider.is_valid():
		var cards_data = active_cards_provider.call()
		if cards_data is Array:
			for item in cards_data:
				if item is Dictionary:
					_deck_cards.append(item)
					
	if _deck_index >= _deck_cards.size():
		_deck_index = 0
		
	_refresh_pause_menu_texts()
	_refresh_combo_list()
	_render_deck_stack()
	_update_audio_buttons_ui()
	
	pause_panel.visible = true
	pause_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(pause_panel, "modulate:a", 1.0, 0.16)
	UIMotion.enter(pause_panel.get_node("VBox/HeaderHBox/Title"), 0.0, Vector2(0, -50), 0.7)
	UIMotion.enter(deck_section, 0.05, Vector2(-120, 0), 0.9)
	UIMotion.enter_all(pause_panel.get_node("VBox/ContentHBox/OptionsSection").find_children("*Row", "HBoxContainer", true, false) + [pause_panel.find_child("MasonrySection", true, false)], 0.10, 0.06, Vector2(120, 0))

func close_pause_menu() -> void:
	if not pause_panel or not pause_panel.visible:
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(pause_panel, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func():
		pause_panel.visible = false
		get_tree().paused = false
	)

# Constantes de profundidad visual de la pila de cartas estilo Tinder
const DECK_SLOT0_SCALE: Vector2 = Vector2(1.0, 1.0)
const DECK_SLOT0_POS: Vector2 = Vector2(10.0, 10.0)
const DECK_SLOT0_ROT: float = 0.0
const DECK_SLOT0_MOD: Color = Color(1.0, 1.0, 1.0, 1.0)

const DECK_SLOT1_SCALE: Vector2 = Vector2(0.94, 0.94)
const DECK_SLOT1_POS: Vector2 = Vector2(10.0, 4.0)
const DECK_SLOT1_ROT: float = 0.0436 # ~2.5 deg
const DECK_SLOT1_MOD: Color = Color(0.82, 0.82, 0.86, 0.92)

const DECK_SLOT2_SCALE: Vector2 = Vector2(0.88, 0.88)
const DECK_SLOT2_POS: Vector2 = Vector2(10.0, -2.0)
const DECK_SLOT2_ROT: float = -0.061 # ~-3.5 deg
const DECK_SLOT2_MOD: Color = Color(0.65, 0.65, 0.70, 0.85)

func _reset_deck_slots_transform() -> void:
	if slot0:
		slot0.scale = DECK_SLOT0_SCALE
		slot0.position = DECK_SLOT0_POS
		slot0.rotation = DECK_SLOT0_ROT
		slot0.modulate = DECK_SLOT0_MOD
		slot0.z_index = 3
	if slot1:
		slot1.scale = DECK_SLOT1_SCALE
		slot1.position = DECK_SLOT1_POS
		slot1.rotation = DECK_SLOT1_ROT
		slot1.modulate = DECK_SLOT1_MOD
		slot1.z_index = 2
	if slot2:
		slot2.scale = DECK_SLOT2_SCALE
		slot2.position = DECK_SLOT2_POS
		slot2.rotation = DECK_SLOT2_ROT
		slot2.modulate = DECK_SLOT2_MOD
		slot2.z_index = 1

func _clear_deck_slot_children(slot: Control) -> void:
	if not slot:
		return
	for c in slot.get_children():
		slot.remove_child(c)
		c.queue_free()

func _populate_slot_with_card(slot: Control, card_idx: int) -> void:
	_clear_deck_slot_children(slot)
	if card_idx < 0 or card_idx >= _deck_cards.size() or not slot:
		return
	var card_ui = CARD_UI_SCENE.instantiate() as CardUI
	card_ui.card_data = _deck_cards[card_idx]
	card_ui.set_card_width(CARD_WIDTH_DECK)
	slot.add_child(card_ui)
	card_ui.position = Vector2.ZERO
	card_ui.setup(_deck_cards[card_idx], false)

func _render_deck_stack() -> void:
	_reset_deck_slots_transform()
	_clear_deck_slot_children(slot0)
	_clear_deck_slot_children(slot1)
	_clear_deck_slot_children(slot2)
	
	var total: int = _deck_cards.size()
	if total == 0:
		if empty_deck_box: empty_deck_box.visible = true
		if slot0: slot0.visible = false
		if slot1: slot1.visible = false
		if slot2: slot2.visible = false
		if prev_card_btn: prev_card_btn.disabled = true
		if next_card_btn: next_card_btn.disabled = true
		deck_counter_lbl.text = "%d / %d" % [_deck_index + 1, total]
		if swipe_hint_lbl: swipe_hint_lbl.visible = false
		return
		
	if empty_deck_box: empty_deck_box.visible = false
	if slot0: slot0.visible = true
	if swipe_hint_lbl: swipe_hint_lbl.visible = (total > 1)
	
	if _deck_index >= total:
		_deck_index = 0
	elif _deck_index < 0:
		_deck_index = total - 1
		
	if deck_counter_lbl:
		deck_counter_lbl.text = "%d / %d" % [_deck_index + 1, total]
		
	_populate_slot_with_card(slot0, _deck_index)
	_current_under_card_idx = (_deck_index + 1) % total
	
	if total == 1:
		if slot1: slot1.visible = false
		if slot2: slot2.visible = false
		if prev_card_btn: prev_card_btn.disabled = true
		if next_card_btn: next_card_btn.disabled = true
	elif total == 2:
		if slot1:
			slot1.visible = true
			_populate_slot_with_card(slot1, (_deck_index + 1) % total)
		if slot2: slot2.visible = false
		if prev_card_btn: prev_card_btn.disabled = false
		if next_card_btn: next_card_btn.disabled = false
	else:
		if slot1:
			slot1.visible = true
			_populate_slot_with_card(slot1, (_deck_index + 1) % total)
		if slot2:
			slot2.visible = true
			_populate_slot_with_card(slot2, (_deck_index + 2) % total)
		if prev_card_btn: prev_card_btn.disabled = false
		if next_card_btn: next_card_btn.disabled = false

func _on_swipe_layer_gui_input(event: InputEvent) -> void:
	if _deck_cards.size() <= 1 or _is_swiping_deck:
		return
		
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_is_dragging_deck = true
				_drag_start_pos = event.position
			elif _is_dragging_deck:
				_is_dragging_deck = false
				var delta_x: float = event.position.x - _drag_start_pos.x
				if abs(delta_x) >= 65.0:
					_trigger_deck_swipe(delta_x < 0.0)
				else:
					_snap_deck_back()
					
	elif event is InputEventMouseMotion and _is_dragging_deck:
		var delta_x: float = event.position.x - _drag_start_pos.x
		var delta_y: float = event.position.y - _drag_start_pos.y
		_apply_deck_drag(delta_x, delta_y)

	elif event is InputEventScreenTouch:
		if event.pressed:
			_is_dragging_deck = true
			_drag_start_pos = event.position
		elif _is_dragging_deck:
			_is_dragging_deck = false
			var delta_x: float = event.position.x - _drag_start_pos.x
			if abs(delta_x) >= 65.0:
				_trigger_deck_swipe(delta_x < 0.0)
			else:
				_snap_deck_back()

	elif event is InputEventScreenDrag and _is_dragging_deck:
		var delta_x: float = event.position.x - _drag_start_pos.x
		var delta_y: float = event.position.y - _drag_start_pos.y
		_apply_deck_drag(delta_x, delta_y)

func _apply_deck_drag(dx: float, dy: float) -> void:
	if not slot0:
		return
	slot0.position = DECK_SLOT0_POS + Vector2(dx, dy * 0.25)
	slot0.rotation = dx * 0.0016
	
	var total: int = _deck_cards.size()
	if total > 1 and abs(dx) > 10.0:
		var is_drag_next: bool = dx < 0.0
		var desired_under_idx: int = (_deck_index + 1) % total if is_drag_next else (_deck_index - 1 + total) % total
		if desired_under_idx != _current_under_card_idx:
			_current_under_card_idx = desired_under_idx
			_populate_slot_with_card(slot1, desired_under_idx)
			if total > 2:
				var behind_idx: int = (desired_under_idx + 1) % total if is_drag_next else (desired_under_idx - 1 + total) % total
				_populate_slot_with_card(slot2, behind_idx)
	
	if slot1 and slot1.visible:
		var t: float = clampf(abs(dx) / 180.0, 0.0, 1.0)
		slot1.scale = lerp(DECK_SLOT1_SCALE, DECK_SLOT0_SCALE, t)
		slot1.position = lerp(DECK_SLOT1_POS, DECK_SLOT0_POS, t)
		slot1.rotation = lerp(DECK_SLOT1_ROT, DECK_SLOT0_ROT, t)
		slot1.modulate = lerp(DECK_SLOT1_MOD, DECK_SLOT0_MOD, t)

func _snap_deck_back() -> void:
	var tw := create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if slot0:
		tw.tween_property(slot0, "position", DECK_SLOT0_POS, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(slot0, "rotation", DECK_SLOT0_ROT, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if slot1 and slot1.visible:
		tw.tween_property(slot1, "scale", DECK_SLOT1_SCALE, 0.22)
		tw.tween_property(slot1, "position", DECK_SLOT1_POS, 0.22)
		tw.tween_property(slot1, "rotation", DECK_SLOT1_ROT, 0.22)
		tw.tween_property(slot1, "modulate", DECK_SLOT1_MOD, 0.22)
	tw.chain().tween_callback(func():
		var total: int = _deck_cards.size()
		if total > 1:
			_current_under_card_idx = (_deck_index + 1) % total
			_populate_slot_with_card(slot1, _current_under_card_idx)
			if total > 2:
				_populate_slot_with_card(slot2, (_current_under_card_idx + 1) % total)
	)

func _trigger_deck_swipe(is_next: bool) -> void:
	if _is_swiping_deck or _deck_cards.size() <= 1:
		return
	_is_swiping_deck = true
	if SoundManager:
		SoundManager.play_card()
		
	var total: int = _deck_cards.size()
	var target_index: int = (_deck_index + 1) % total if is_next else (_deck_index - 1 + total) % total
	
	# Aseguramos que la carta que se muestra en slot1 sea EXACTAMENTE la carta objetivo
	_populate_slot_with_card(slot1, target_index)
	_current_under_card_idx = target_index
	if slot1:
		slot1.visible = true
		
	if total > 2:
		var behind_idx: int = (target_index + 1) % total if is_next else (target_index - 1 + total) % total
		_populate_slot_with_card(slot2, behind_idx)
		if slot2:
			slot2.visible = true
			
	var target_x: float = -380.0 if is_next else 380.0
	var target_rot: float = -0.22 if is_next else 0.22
	
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	
	if slot0:
		tw.tween_property(slot0, "position:x", DECK_SLOT0_POS.x + target_x, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(slot0, "position:y", DECK_SLOT0_POS.y + 20.0, 0.18)
		tw.tween_property(slot0, "rotation", target_rot, 0.18)
		tw.tween_property(slot0, "modulate:a", 0.0, 0.18)
		
	if slot1 and slot1.visible:
		tw.tween_property(slot1, "scale", DECK_SLOT0_SCALE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(slot1, "position", DECK_SLOT0_POS, 0.18)
		tw.tween_property(slot1, "rotation", DECK_SLOT0_ROT, 0.18)
		tw.tween_property(slot1, "modulate", DECK_SLOT0_MOD, 0.18)
		
	if slot2 and slot2.visible:
		tw.tween_property(slot2, "scale", DECK_SLOT1_SCALE, 0.18)
		tw.tween_property(slot2, "position", DECK_SLOT1_POS, 0.18)
		tw.tween_property(slot2, "rotation", DECK_SLOT1_ROT, 0.18)
		tw.tween_property(slot2, "modulate", DECK_SLOT1_MOD, 0.18)
		
	tw.chain().tween_callback(func():
		_deck_index = target_index
		_is_swiping_deck = false
		_render_deck_stack()
	)

func _apply_audio_btn_style(btn: Button, is_muted: bool) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(16)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	
	if is_muted:
		style.bg_color = Color(0.22, 0.08, 0.10, 0.92)
		style.border_color = Color(0.88, 0.30, 0.32, 0.88)
		btn.add_theme_color_override("font_color", Color(0.98, 0.50, 0.50, 1.0))
	else:
		style.bg_color = Color(0.10, 0.14, 0.22, 0.90)
		style.border_color = Color(0.40, 0.72, 0.98, 0.88)
		btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 1.0))
		
	var hover_style := style.duplicate()
	hover_style.bg_color = style.bg_color.lightened(0.14)
	
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", hover_style)

func _on_revive_button_pressed() -> void:
	if _is_ad_active:
		return
	if game_over_panel:
		game_over_panel.visible = false
	open_ad_revive_flow()

func _on_restart_button_pressed() -> void:
	hide_game_over()
	restart_requested.emit()

func _on_test_button_pressed() -> void:
	menu_button_pressed.emit()

func _on_roulette_shop_button_pressed() -> void:
	menu_button_pressed.emit()

func set_shop_affordable_glow(can_afford: bool) -> void:
	_shop_glow_active = can_afford
	if not _shop_glow_active and shop_menu_btn:
		shop_menu_btn.remove_theme_stylebox_override("normal")
		shop_menu_btn.remove_theme_stylebox_override("hover")
		shop_menu_btn.remove_theme_stylebox_override("pressed")

## Un menú casi opaco (tienda, bazar, pausa o elección de cartas) tapa toda la sala
func is_world_covered() -> bool:
	for p in [shop_panel, bazaar_panel, card_selection_panel, pause_panel]:
		if p and p.visible and p.modulate.a > 0.98:
			return true
	return false

func _process(_delta: float) -> void:
	if world_root:
		# Modo rendimiento: no se dibuja la sala que queda detrás del menú
		world_root.visible = not (GameSettings.is_performance_mode() and is_world_covered())

	if game_over_panel and game_over_panel.visible and revive_offer_container and revive_offer_container.visible and beggar_avatar:
		var t_beggar = Time.get_ticks_msec() / 1000.0
		beggar_avatar.scale = Vector2.ONE * (1.0 + sin(t_beggar * 2.5) * 0.04)

	if _shop_glow_active and shop_menu_btn:
		if not _shop_glow_style:
			_shop_glow_style = StyleBoxFlat.new()
			_shop_glow_style.bg_color = Color(0.12, 0.15, 0.24, 0.95)
			_shop_glow_style.corner_radius_top_left = 8
			_shop_glow_style.corner_radius_top_right = 8
			_shop_glow_style.corner_radius_bottom_left = 8
			_shop_glow_style.corner_radius_bottom_right = 8
			_shop_glow_style.border_width_left = 3
			_shop_glow_style.border_width_top = 3
			_shop_glow_style.border_width_right = 3
			_shop_glow_style.border_width_bottom = 3
			_shop_glow_style.shadow_offset = Vector2.ZERO
			
		var t = Time.get_ticks_msec() / 1000.0
		var pulse = 0.5 + 0.5 * sin(t * 5.0)
		var gold_border = Color(1.0, 0.85, 0.2, 0.8 + 0.2 * pulse)
		var gold_shadow = Color(1.0, 0.8, 0.1, 0.5 + 0.45 * pulse)
		
		_shop_glow_style.border_color = gold_border
		_shop_glow_style.shadow_color = gold_shadow
		_shop_glow_style.shadow_size = int(6.0 + 8.0 * pulse)
		
		shop_menu_btn.add_theme_stylebox_override("normal", _shop_glow_style)
		shop_menu_btn.add_theme_stylebox_override("hover", _shop_glow_style)
		shop_menu_btn.add_theme_stylebox_override("pressed", _shop_glow_style)

	if lobby_ad_btn and lobby_ad_btn.visible:
		if not _ad_button_glow_style:
			_ad_button_glow_style = StyleBoxFlat.new()
			_ad_button_glow_style.bg_color = Color(0.10, 0.12, 0.20, 0.94)
			_ad_button_glow_style.corner_radius_top_left = 12
			_ad_button_glow_style.corner_radius_top_right = 12
			_ad_button_glow_style.corner_radius_bottom_left = 12
			_ad_button_glow_style.corner_radius_bottom_right = 12
			_ad_button_glow_style.border_width_left = 2
			_ad_button_glow_style.border_width_top = 2
			_ad_button_glow_style.border_width_right = 2
			_ad_button_glow_style.border_width_bottom = 2
			_ad_button_glow_style.content_margin_left = 10
			_ad_button_glow_style.content_margin_right = 10
			_ad_button_glow_style.content_margin_top = 8
			_ad_button_glow_style.content_margin_bottom = 8
			
		var t_ad = Time.get_ticks_msec() / 1000.0
		var pulse_ad = 0.5 + 0.5 * sin(t_ad * 4.0)
		_ad_button_glow_style.border_color = Color(1.0, 0.85, 0.25, 0.85 + 0.15 * pulse_ad)
		_ad_button_glow_style.shadow_color = Color(0.9, 0.7, 0.1, 0.35 + 0.35 * pulse_ad)
		_ad_button_glow_style.shadow_size = int(4.0 + 6.0 * pulse_ad)
		
		lobby_ad_btn.add_theme_stylebox_override("normal", _ad_button_glow_style)
		lobby_ad_btn.add_theme_stylebox_override("hover", _ad_button_glow_style)
		lobby_ad_btn.add_theme_stylebox_override("pressed", _ad_button_glow_style)

	if _is_bazaar_open and bazaar_buy_daily_btn:
		_update_daily_pack_timer()

func is_shop_open() -> bool:
	return _is_shop_open

func open_shop(offers: Array[Dictionary], current_gold: int, is_rerun_free: bool) -> void:
	hide_top_mini_reward()
	if not shop_panel:
		return
	_shop_offers = offers
	_shop_gold = current_gold
	_shop_rerun_free = is_rerun_free
	_is_shop_open = true
	_render_shop(true)
	shop_panel.visible = true
	shop_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(shop_panel, "modulate:a", 1.0, 0.2)

func update_shop_state(offers: Array[Dictionary], current_gold: int, is_rerun_free: bool) -> void:
	var needs_full_rerender: bool = false
	var children = shop_cards_container.get_children() if shop_cards_container else []
	if children.size() != offers.size():
		needs_full_rerender = true
	else:
		for i in range(offers.size()):
			var c_ui = children[i] as CardUI
			if not c_ui or c_ui.card_data.get("id", "") != offers[i].get("id", ""):
				needs_full_rerender = true
				break
				
	_shop_offers = offers
	_shop_gold = current_gold
	_shop_rerun_free = is_rerun_free
	if _is_shop_open:
		if needs_full_rerender:
			_render_shop(true)
		else:
			_update_shop_affordability_only()

func _update_shop_affordability_only() -> void:
	if shop_gold_label:
		shop_gold_label.text = str(_shop_gold)
	if shop_rerun_btn:
		if _shop_rerun_free:
			shop_rerun_btn.text = tr("Rerun (GRATIS)")
			shop_rerun_btn.icon = null
			shop_rerun_btn.disabled = false
		else:
			shop_rerun_btn.text = tr("Rerun (5)")
			shop_rerun_btn.icon = ICON_COIN
			shop_rerun_btn.expand_icon = true
			shop_rerun_btn.disabled = (_shop_gold < 5)
			
	if shop_cards_container:
		for child in shop_cards_container.get_children():
			var c_ui = child as CardUI
			if c_ui:
				c_ui.update_affordability(_shop_gold)

func close_shop() -> void:
	if not _is_shop_open:
		return
	_is_shop_open = false
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(shop_panel, "modulate:a", 0.0, 0.2)
	tween.tween_callback(func():
		shop_panel.visible = false
		shop_closed.emit()
	)

func _render_shop(animate_reveal: bool = true) -> void:
	if not shop_panel or not shop_cards_container:
		return
		
	if shop_gold_label:
		shop_gold_label.text = str(_shop_gold)
		
	if shop_rerun_btn:
		if _shop_rerun_free:
			shop_rerun_btn.text = tr("Rerun (GRATIS)")
			shop_rerun_btn.icon = null
			shop_rerun_btn.disabled = false
		else:
			shop_rerun_btn.text = tr("Rerun (5)")
			shop_rerun_btn.icon = ICON_COIN
			shop_rerun_btn.expand_icon = true
			shop_rerun_btn.disabled = (_shop_gold < 5)

	if shop_close_btn:
		shop_close_btn.text = tr("Cerrar")
	var shop_title: Label = shop_panel.get_node_or_null("VBox/HeaderHBox/Title")
	if shop_title:
		shop_title.text = tr("TIENDA")
			
	for child in shop_cards_container.get_children():
		child.queue_free()
		
	for i in range(_shop_offers.size()):
		var card = _shop_offers[i]
		var card_ui: CardUI = CARD_UI_SCENE.instantiate()
		_mark_combo(card)
		card_ui.set_card_width(CARD_WIDTH_SHOP)
		card_ui.setup(card, true, _shop_gold)
		if animate_reveal:
			card_ui.set_face_down(true)
		card_ui.card_buy_requested.connect(func(id, price): _on_shop_card_buy_clicked(card_ui, id, price))
		shop_cards_container.add_child(card_ui)
		if animate_reveal:
			UIMotion.enter(card_ui, float(i) * 0.06, Vector2(0, 160), 0.75, 0.36)
			card_ui.reveal_flip(0.28 + float(i) * 0.12)
		
	if shop_cards_scroll:
		shop_cards_scroll.scroll_vertical = 0

func _on_shop_card_buy_clicked(card_ui: CardUI, card_id: String, price: int) -> void:
	if card_id == "ad_mystery_card":
		if not card_ui.is_purchased:
			shop_mystery_ad_requested.emit(card_ui)
		return
	if card_ui.can_afford and not card_ui.is_purchased:
		card_ui.flip_to_back()
		if SoundManager:
			SoundManager.play_shop_buy()
			SoundManager.vibrate_success()
		shop_card_purchased.emit(card_id, price)

func _on_shop_rerun_pressed() -> void:
	var cost = 0 if _shop_rerun_free else 5
	shop_rerun_requested.emit(cost)

func _on_shop_close_pressed() -> void:
	close_shop()

var _should_show_lobby_ad: bool = true

func set_lobby_ad_button_visible(vis: bool) -> void:
	_should_show_lobby_ad = vis
	if lobby_ad_btn:
		lobby_ad_btn.visible = vis

func set_gameplay_hud_visible(vis: bool, animate: bool = false) -> void:
	var nodes_to_toggle: Array = [top_bar, pause_button, gold_indicator, chip_indicator, ticket_indicator, virtual_joystick, dash_button]
	if black_chip_indicator:
		if not vis or not _is_in_lobby:
			black_chip_indicator.visible = false
			black_chip_indicator.modulate.a = 0.0
		else:
			nodes_to_toggle.append(black_chip_indicator)
	if lobby_ad_btn:
		if not vis:
			lobby_ad_btn.visible = false
			lobby_ad_btn.modulate.a = 0.0
		elif _should_show_lobby_ad and _is_in_lobby:
			nodes_to_toggle.append(lobby_ad_btn)
			
	for node in nodes_to_toggle:
		if not node:
			continue
		if not vis:
			node.visible = false
			node.modulate.a = 0.0
		else:
			node.visible = true
			if animate:
				node.modulate.a = 0.0
				var tw := create_tween()
				tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				tw.tween_property(node, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				node.modulate.a = 1.0

func open_ad_reward_flow(card: Dictionary) -> void:
	if not ad_reward_panel:
		return
	_pending_ad_card = card
	_is_ad_active = false
	
	_refresh_ad_card_prompt_texts()
	
	if ad_prompt_container:
		ad_prompt_container.visible = true
	if ad_playing_container:
		ad_playing_container.visible = false
	if ad_reward_container:
		ad_reward_container.visible = false
		
	ad_reward_panel.visible = true
	ad_reward_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ad_reward_panel, "modulate:a", 1.0, 0.2)

func _on_lobby_ad_button_pressed() -> void:
	lobby_ad_requested.emit()

func _on_close_ad_prompt_pressed() -> void:
	if ad_reward_panel:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(ad_reward_panel, "modulate:a", 0.0, 0.2)
		tw.tween_callback(func():
			ad_reward_panel.visible = false
			ad_prompt_closed.emit()
		)

func _on_watch_ad_button_pressed() -> void:
	if _is_ad_active:
		return
	_is_ad_active = true
	
	if ad_prompt_container:
		ad_prompt_container.visible = false
	if ad_playing_container:
		ad_playing_container.visible = true
		var ad_title_lbl: Label = ad_playing_container.get_node_or_null("AdTitle")
		if ad_title_lbl:
			ad_title_lbl.text = tr("TRANSMITIENDO ANUNCIO")
		var banner_text_lbl: Label = ad_playing_container.get_node_or_null("AdBannerPanel/BannerVBox/BannerText")
		if banner_text_lbl:
			banner_text_lbl.text = tr("¡Patrocinador Oficial del Calabozo!\nDomina las cartas arcanas.")
		
	if ad_progress_bar:
		ad_progress_bar.value = 0.0
		
	var ad_duration = 3.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ad_progress_bar, "value", 100.0, ad_duration)
	
	if ad_countdown_label:
		ad_countdown_label.text = tr("Recompensa disponible en: 3s")
		var timer_1 := get_tree().create_timer(1.0)
		timer_1.timeout.connect(func():
			if is_instance_valid(ad_countdown_label):
				ad_countdown_label.text = tr("Recompensa disponible en: 2s")
		)
		var timer_2 := get_tree().create_timer(2.0)
		timer_2.timeout.connect(func():
			if is_instance_valid(ad_countdown_label):
				ad_countdown_label.text = tr("Recompensa disponible en: 1s")
		)
		
	tw.tween_callback(_on_ad_playback_completed)

func _on_ad_playback_completed() -> void:
	_is_ad_active = false
	if ad_playing_container:
		ad_playing_container.visible = false
		
	if ad_reward_container and not _pending_ad_card.is_empty():
		ad_reward_container.visible = true
		var reward_title: Label = ad_reward_container.get_node_or_null("RewardTitle")
		if reward_title:
			reward_title.text = tr("¡RECOMPENSA OBTENIDA!")
		var claim_btn: Button = ad_reward_container.get_node_or_null("ClaimButton")
		if claim_btn:
			claim_btn.text = tr("¡EQUIPAR CARTA!")
			
		for child in won_card_holder.get_children():
			child.queue_free()
		var card_ui: CardUI = CARD_UI_SCENE.instantiate()
		card_ui.set_card_width(CARD_WIDTH_SINGLE)
		card_ui.setup(_pending_ad_card, false)
		card_ui.set_face_down(true)
		won_card_holder.add_child(card_ui)
		card_ui.reveal_flip(0.25)
			
		ad_reward_container.scale = Vector2(0.8, 0.8)
		ad_reward_container.pivot_offset = ad_reward_container.size / 2.0
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(ad_reward_container, "scale", Vector2(1.08, 1.08), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ad_reward_container, "scale", Vector2(1.0, 1.0), 0.1)

func _on_claim_ad_reward_pressed() -> void:
	if ad_reward_panel:
		var card_id = _pending_ad_card.get("id", "")
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(ad_reward_panel, "modulate:a", 0.0, 0.2)
		tw.tween_callback(func():
			ad_reward_panel.visible = false
			ad_card_awarded.emit(card_id)
		)

func open_ad_revive_flow() -> void:
	if not ad_reward_panel:
		player_revived.emit()
		return
	_is_ad_active = true
	
	if ad_prompt_container:
		ad_prompt_container.visible = false
	if ad_reward_container:
		ad_reward_container.visible = false
	if ad_playing_container:
		ad_playing_container.visible = true
		
	if ad_progress_bar:
		ad_progress_bar.value = 0.0
		
	ad_reward_panel.visible = true
	ad_reward_panel.modulate.a = 0.0
	var tw_fade := create_tween()
	tw_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_fade.tween_property(ad_reward_panel, "modulate:a", 1.0, 0.2)
	
	var ad_duration = 3.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ad_progress_bar, "value", 100.0, ad_duration)
	
	if ad_countdown_label:
		ad_countdown_label.text = tr("¡Reviviendo en: 3s!")
		var timer_1 := get_tree().create_timer(1.0)
		timer_1.timeout.connect(func():
			if is_instance_valid(ad_countdown_label):
				ad_countdown_label.text = tr("¡Reviviendo en: 2s!")
		)
		var timer_2 := get_tree().create_timer(2.0)
		timer_2.timeout.connect(func():
			if is_instance_valid(ad_countdown_label):
				ad_countdown_label.text = tr("¡Reviviendo en: 1s!")
		)
		
	tw.tween_callback(func():
		_is_ad_active = false
		if ad_playing_container:
			ad_playing_container.visible = false
		if ad_reward_panel:
			var tw_out := create_tween()
			tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_out.tween_property(ad_reward_panel, "modulate:a", 0.0, 0.2)
			tw_out.tween_callback(func():
				ad_reward_panel.visible = false
				player_revived.emit()
			)
	)

func open_ad_action_flow(title_text: String, desc_text: String, on_completed: Callable) -> void:
	if not ad_reward_panel:
		if on_completed.is_valid():
			on_completed.call()
		return
		
	_is_ad_active = true
	
	if ad_prompt_container:
		ad_prompt_container.visible = false
	if ad_reward_container:
		ad_reward_container.visible = false
	if ad_playing_container:
		ad_playing_container.visible = true
		var ad_title_lbl: Label = ad_playing_container.get_node_or_null("AdTitle")
		if ad_title_lbl:
			ad_title_lbl.text = title_text
		var banner_text_lbl: Label = ad_playing_container.get_node_or_null("AdBannerPanel/BannerVBox/BannerText")
		if banner_text_lbl:
			banner_text_lbl.text = desc_text
		
	if ad_progress_bar:
		ad_progress_bar.value = 0.0
		
	ad_reward_panel.visible = true
	ad_reward_panel.modulate.a = 0.0
	var tw_fade := create_tween()
	tw_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_fade.tween_property(ad_reward_panel, "modulate:a", 1.0, 0.2)
	
	var ad_duration = 3.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ad_progress_bar, "value", 100.0, ad_duration)
	
	if ad_countdown_label:
		ad_countdown_label.text = tr("Recompensa en: 3s")
		var t1 := get_tree().create_timer(1.0)
		t1.timeout.connect(func(): if is_instance_valid(ad_countdown_label): ad_countdown_label.text = tr("Recompensa en: 2s"))
		var t2 := get_tree().create_timer(2.0)
		t2.timeout.connect(func(): if is_instance_valid(ad_countdown_label): ad_countdown_label.text = tr("Recompensa en: 1s"))
		
	tw.tween_callback(func():
		_is_ad_active = false
		if ad_playing_container:
			ad_playing_container.visible = false
		if ad_reward_panel:
			var tw_out := create_tween()
			tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw_out.tween_property(ad_reward_panel, "modulate:a", 0.0, 0.2)
			tw_out.tween_callback(func():
				ad_reward_panel.visible = false
				if on_completed.is_valid():
					on_completed.call()
			)
	)

func open_beggar_prompt(on_accept: Callable, on_decline: Callable) -> void:
	if not ad_reward_panel:
		return
	_is_ad_active = false
	
	if ad_playing_container:
		ad_playing_container.visible = false
	if ad_reward_container:
		ad_reward_container.visible = false
		
	if ad_prompt_container:
		ad_prompt_container.visible = true
		var title: Label = ad_prompt_container.get_node_or_null("Title")
		var sub: Label = ad_prompt_container.get_node_or_null("Subtitle")
		var tag: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/RarityTag")
		var icon: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/CardIcon")
		var beggar_icon_box: Control = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/BeggarIconHBox")
		var desc: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/CardDesc")
		
		if title: title.text = tr("VAGABUNDO DE LA MAZMORRA")
		if sub: sub.text = tr("\"Viajero... si compartes un momento de tu tiempo, sanaré todas tus heridas y te daré mis tesoros.\"")
		if tag:
			tag.text = tr("[ TRATO DEL MENDIGO ]")
			tag.modulate = Color(1.0, 0.85, 0.3)
		if beggar_icon_box:
			beggar_icon_box.visible = true
			if icon: icon.visible = false
		else:
			if icon:
				icon.visible = true
				icon.text = "Vida"
		if desc: desc.text = tr("Rellena el 100% de tu Vida y obtén +10 Monedas")
		
		var watch_btn: Button = ad_prompt_container.get_node_or_null("HBoxButtons/WatchAdButton")
		var close_btn: Button = ad_prompt_container.get_node_or_null("HBoxButtons/ClosePromptButton")
		if watch_btn: watch_btn.text = tr("Ver Anuncio (3s)")
		close_btn.text = tr("Ahora no")
		
		# Desconectar callbacks previos temporales
		for conn in watch_btn.pressed.get_connections():
			watch_btn.pressed.disconnect(conn.callable)
		for conn in close_btn.pressed.get_connections():
			close_btn.pressed.disconnect(conn.callable)
			
		watch_btn.pressed.connect(func():
			open_ad_action_flow(tr("AYUDANDO AL VAGABUNDO"), tr("Recompensando al viajero caritativo..."), func():
				if on_accept.is_valid():
					on_accept.call()
			)
		)
		close_btn.pressed.connect(func():
			var tw := create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(ad_reward_panel, "modulate:a", 0.0, 0.2)
			tw.tween_callback(func():
				ad_reward_panel.visible = false
				if on_decline.is_valid():
					on_decline.call()
			)
		)
		
	ad_reward_panel.visible = true
	ad_reward_panel.modulate.a = 0.0
	var tw_in := create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_property(ad_reward_panel, "modulate:a", 1.0, 0.2)

func open_shield_insurance_prompt(on_accept: Callable, on_decline: Callable) -> void:
	if not ad_reward_panel:
		return
	_is_ad_active = false
	
	if ad_playing_container:
		ad_playing_container.visible = false
	if ad_reward_container:
		ad_reward_container.visible = false
		
	if ad_prompt_container:
		ad_prompt_container.visible = true
		var title: Label = ad_prompt_container.get_node_or_null("Title")
		var sub: Label = ad_prompt_container.get_node_or_null("Subtitle")
		var tag: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/RarityTag")
		var icon: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/CardIcon")
		var beggar_icon_box: Control = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/BeggarIconHBox")
		var desc: Label = ad_prompt_container.get_node_or_null("PreviewCard/CardVBox/CardDesc")
		
		if title: title.text = tr("SEGURO DE MAZMORRA")
		if sub: sub.text = tr("Disfruta de un breve anuncio patrocinado para empezar tu expedición con un Escudo protector.")
		if tag:
			tag.text = tr("[ PROTECCIÓN DIVINA ]")
			tag.modulate = Color(0.4, 0.85, 1.0)
		if beggar_icon_box:
			beggar_icon_box.visible = false
		if icon:
			icon.visible = true
			icon.text = "Escudo"
		if desc: desc.text = tr("+1 Escudo adicional al iniciar partida")
		
		var watch_btn: Button = ad_prompt_container.get_node_or_null("HBoxButtons/WatchAdButton")
		var close_btn: Button = ad_prompt_container.get_node_or_null("HBoxButtons/ClosePromptButton")
		if watch_btn: watch_btn.text = tr("Ver Anuncio (3s)")
		close_btn.text = tr("Ahora no")
		
		for conn in watch_btn.pressed.get_connections():
			watch_btn.pressed.disconnect(conn.callable)
		for conn in close_btn.pressed.get_connections():
			close_btn.pressed.disconnect(conn.callable)
			
		watch_btn.pressed.connect(func():
			open_ad_action_flow(tr("PREPARANDO ESCUDO"), tr("Activando seguro de mazmorra..."), func():
				if on_accept.is_valid():
					on_accept.call()
			)
		)
		close_btn.pressed.connect(func():
			var tw := create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_property(ad_reward_panel, "modulate:a", 0.0, 0.2)
			tw.tween_callback(func():
				ad_reward_panel.visible = false
				if on_decline.is_valid():
					on_decline.call()
			)
		)
		
	ad_reward_panel.visible = true
	ad_reward_panel.modulate.a = 0.0
	var tw_in := create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_property(ad_reward_panel, "modulate:a", 1.0, 0.2)

# ==============================================================================
# VESTUARIO DE ASPECTOS (SKINS)
# ==============================================================================

func is_wardrobe_open() -> bool:
	return wardrobe_panel != null and wardrobe_panel.visible

func open_wardrobe(save_mgr: SaveManager = null, player_node: Player = null) -> void:
	hide_top_mini_reward()
	if not wardrobe_panel:
		return
	var sm = save_mgr if save_mgr != null else save_manager
	var pl = player_node if player_node != null else player_ref
	wardrobe_panel.open_wardrobe(sm, pl)

func close_wardrobe() -> void:
	if wardrobe_panel and wardrobe_panel.visible:
		wardrobe_panel.close_wardrobe()

# ==============================================================================
# BAZAR Y SISTEMA GACHA DE BOOSTER PACKS
# ==============================================================================

func is_bazaar_open() -> bool:
	return _is_bazaar_open

func open_bazaar(current_gold: int, current_chips: int, current_black_chips: int = 0, current_tickets: int = 0) -> void:
	hide_top_mini_reward()
	if not bazaar_panel:
		return
	_bazaar_gold = current_gold
	_bazaar_chips = current_chips
	_bazaar_black_chips = current_black_chips
	_bazaar_tickets = current_tickets
	_is_bazaar_open = true
	_is_bazaar_opening_anim = false
	_bazaar_pending_gold = 0
	_bazaar_pending_chips = 0
	_bazaar_pending_tickets = 0
	_bazaar_pending_black_chips = 0
	_bazaar_pending_cards.clear()
	_bazaar_pending_skins.clear()
	_bazaar_pending_stelas.clear()
	
	if bazaar_catalog_view:
		bazaar_catalog_view.visible = true
	if bazaar_opening_view:
		bazaar_opening_view.visible = false
	if bazaar_summary_bar:
		bazaar_summary_bar.visible = false
	if bazaar_godot_placeholder:
		bazaar_godot_placeholder.visible = false
	if bazaar_sunburst:
		bazaar_sunburst.stop_rays()
		
	_set_bazaar_reward_counters_visible(false)
	_apply_bazaar_styles()
	_update_bazaar_affordability_only()
	
	bazaar_panel.visible = true
	bazaar_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(bazaar_panel, "modulate:a", 1.0, 0.2)
	UIMotion.enter(bazaar_panel.get_node("VBox/HeaderHBox"), 0.0, Vector2(0, -50), 1.0)
	UIMotion.enter_all(bazaar_catalog_view.get_node("CatalogVBox/PacksHBox").get_children(), 0.05, 0.07, Vector2(0, 140), 0.8)

## El catálogo solo muestra las fichas (lo que cuesta un pack); oro y tickets aparecen al abrirlo.
func _set_bazaar_reward_counters_visible(vis: bool) -> void:
	for lbl in [bazaar_gold_label, bazaar_tickets_label]:
		if lbl:
			lbl.get_parent().visible = vis

func _apply_bazaar_styles() -> void:
	UIStyle.button(bazaar_buy_daily_btn, UIStyle.GREEN, 34)
	UIStyle.button(bazaar_buy_basic_btn, UIStyle.BLUE, 38)
	UIStyle.button(bazaar_buy_complete_btn, UIStyle.GOLD, 38)
	UIStyle.button(bazaar_buy_fortune_btn, UIStyle.PURPLE, 38)
	UIStyle.button(bazaar_claim_btn, UIStyle.GREEN, 36)
	UIStyle.button(bazaar_close_btn, UIStyle.DARK, 26)

func update_bazaar_state(current_gold: int, current_chips: int, current_black_chips: int = -1, current_tickets: int = -1) -> void:
	_bazaar_gold = current_gold
	_bazaar_chips = current_chips
	if current_black_chips >= 0:
		_bazaar_black_chips = current_black_chips
	if current_tickets >= 0:
		_bazaar_tickets = current_tickets
	if _is_bazaar_open:
		_update_bazaar_affordability_only()

func _update_bazaar_affordability_only() -> void:
	if bazaar_gold_label:
		bazaar_gold_label.text = str(_bazaar_gold)
	if bazaar_chips_label:
		bazaar_chips_label.text = str(_bazaar_chips)
	if bazaar_black_chips_label:
		bazaar_black_chips_label.text = str(_bazaar_black_chips)
	if bazaar_tickets_label:
		bazaar_tickets_label.text = str(_bazaar_tickets)
		
	_update_daily_pack_timer()
		
	if bazaar_buy_basic_btn:
		var can_afford_basic: bool = (_bazaar_chips >= 25)
		bazaar_buy_basic_btn.disabled = not can_afford_basic
		bazaar_buy_basic_btn.text = "25"
		
	if bazaar_buy_complete_btn:
		var can_afford_complete: bool = (_bazaar_chips >= 50)
		bazaar_buy_complete_btn.disabled = not can_afford_complete
		bazaar_buy_complete_btn.text = "50"
		
	if bazaar_buy_fortune_btn:
		var can_afford_fortune: bool = (_bazaar_black_chips >= 10)
		bazaar_buy_fortune_btn.disabled = not can_afford_fortune
		bazaar_buy_fortune_btn.text = "10"

## Late solo el botón del pack diario cuando está disponible.
func _update_daily_pack_pulse(available: bool) -> void:
	if available == _daily_pack_pulsing:
		return
	_daily_pack_pulsing = available
	if available:
		_motion.loop(bazaar_buy_daily_btn, UIMotion.Loop.PULSE)
	else:
		_motion.stop(bazaar_buy_daily_btn)

var _daily_pack_pulsing: bool = false

func _update_daily_pack_timer() -> void:
	if not bazaar_buy_daily_btn:
		return
	var remaining: int = 0
	if save_manager:
		remaining = save_manager.get_daily_pack_remaining_seconds()
	_update_daily_pack_pulse(remaining <= 0)
	if remaining <= 0:
		bazaar_buy_daily_btn.disabled = false
		bazaar_buy_daily_btn.text = tr("GRATIS")
	else:
		bazaar_buy_daily_btn.disabled = true
		var h: int = remaining / 3600
		var m: int = (remaining % 3600) / 60
		var s: int = remaining % 60
		bazaar_buy_daily_btn.text = "%02d:%02d:%02d" % [h, m, s]

func close_bazaar() -> void:
	if not _is_bazaar_open or _is_bazaar_opening_anim:
		return
	if _bazaar_pending_gold > 0 or _bazaar_pending_chips > 0 or _bazaar_pending_tickets > 0 or _bazaar_pending_black_chips > 0 or not _bazaar_pending_cards.is_empty() or not _bazaar_pending_skins.is_empty() or not _bazaar_pending_stelas.is_empty():
		bazaar_rewards_claimed.emit(_bazaar_pending_gold, _bazaar_pending_chips, _bazaar_pending_cards.duplicate(), _bazaar_pending_skins.duplicate(), _bazaar_pending_tickets, _bazaar_pending_black_chips, _bazaar_pending_stelas.duplicate())
		_bazaar_pending_gold = 0
		_bazaar_pending_chips = 0
		_bazaar_pending_tickets = 0
		_bazaar_pending_black_chips = 0
		_bazaar_pending_cards.clear()
		_bazaar_pending_skins.clear()
		_bazaar_pending_stelas.clear()
		
	if bazaar_sunburst:
		bazaar_sunburst.stop_rays()
	_is_bazaar_open = false
	if bazaar_panel:
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(bazaar_panel, "modulate:a", 0.0, 0.2)
		tween.tween_callback(func():
			bazaar_panel.visible = false
			if bazaar_opening_view:
				bazaar_opening_view.visible = false
			if bazaar_catalog_view:
				bazaar_catalog_view.visible = true
			bazaar_closed.emit()
		)
	else:
		bazaar_closed.emit()

func _on_bazaar_close_pressed() -> void:
	close_bazaar()

func _on_buy_daily_pack_pressed() -> void:
	if _is_bazaar_opening_anim:
		return
	if save_manager and save_manager.get_daily_pack_remaining_seconds() > 0:
		return
	bazaar_pack_purchased.emit("pack_diario", "free", 0)
	_start_gacha_opening("pack_diario", 5)

func _on_buy_basic_pack_pressed() -> void:
	if _is_bazaar_opening_anim or _bazaar_chips < 25:
		return
	bazaar_pack_purchased.emit("pack_aventurero_basico", "chip", 25)
	_start_gacha_opening("pack_aventurero_basico", 3)

func _on_buy_complete_pack_pressed() -> void:
	if _is_bazaar_opening_anim or _bazaar_chips < 50:
		return
	bazaar_pack_purchased.emit("pack_aventurero_completo", "chip", 50)
	_start_gacha_opening("pack_aventurero_completo", 6)

func _on_buy_fortune_pack_pressed() -> void:
	if _is_bazaar_opening_anim or _bazaar_black_chips < 10:
		return
	bazaar_pack_purchased.emit("pack_fortuna", "black_chip", 10)
	_start_gacha_opening("pack_fortuna", 8)

func _resolve_random_card() -> Dictionary:
	var cm: CardManager = card_manager
	if cm == null:
		cm = CardManager.new()
	var defs: Dictionary = cm.card_defs
	var keys: Array = defs.keys()
	if keys.is_empty():
		return {}
	var rand_key = keys[randi() % keys.size()]
	return defs[rand_key]

func _resolve_random_skin() -> Dictionary:
	var all_skins: Array[Dictionary] = SkinManager.get_all_skins()
	var locked_skins: Array[Dictionary] = []
	for s in all_skins:
		var s_id: String = s["id"]
		if s_id == "spr_player_00":
			continue
		var is_unlocked: bool = false
		if save_manager:
			is_unlocked = save_manager.is_skin_unlocked(s_id)
		if not is_unlocked:
			locked_skins.append(s)
	
	if locked_skins.is_empty():
		return {}
	return locked_skins[randi() % locked_skins.size()]

func _resolve_random_stela() -> Dictionary:
	var all_stelas: Array[Dictionary] = StelaManager.get_collectible_stelas()
	var locked_stelas: Array[Dictionary] = []
	for s in all_stelas:
		var s_id: String = s["id"]
		var is_unlocked: bool = false
		if save_manager:
			is_unlocked = save_manager.is_stela_unlocked(s_id)
		if not is_unlocked:
			locked_stelas.append(s)
	
	if locked_stelas.is_empty():
		return {}
	return locked_stelas[randi() % locked_stelas.size()]

func _roll_gacha_drop(pack_id: String) -> Dictionary:
	var pool: Array[Dictionary] = []
	if pack_id == "pack_fortuna":
		# Pack de la Fortuna: 10 premios, 10 fichas negras
		# +10 Oro (comun), +1 Ficha (poco comun), +3 Fichas (muy poco comun), +1 Carta (poco comun), +1 Skin (extremadamente raro), +1 Estela (muy raro)
		pool = [
			{
				"id": "gold_10",
				"type": "gold",
				"name": "+10 Oro",
				"amount": 10,
				"rarity": "comun",
				"weight": 50,
				"border_color": Color("ffd43b"),
				"bg_color": Color(0.18, 0.14, 0.08, 0.96)
			},
			{
				"id": "chip_1",
				"type": "chip",
				"name": "+1 Ficha",
				"amount": 1,
				"rarity": "poco comun",
				"weight": 25,
				"border_color": Color("c084fc"),
				"bg_color": Color(0.15, 0.08, 0.22, 0.96)
			},
			{
				"id": "chip_3",
				"type": "chip",
				"name": "+3 Fichas",
				"amount": 3,
				"rarity": "muy poco comun",
				"weight": 12,
				"border_color": Color("e879f9"),
				"bg_color": Color(0.20, 0.08, 0.26, 0.96)
			},
			{
				"id": "random_card",
				"type": "card",
				"name": "Carta al Azar",
				"rarity": "poco comun",
				"weight": 10,
				"border_color": Color("38bdf8"),
				"bg_color": Color(0.08, 0.14, 0.22, 0.96)
			},
			{
				"id": "random_skin",
				"type": "skin",
				"name": "Aspecto al Azar",
				"rarity": "extremadamente raro",
				"weight": 3,
				"border_color": Color("f43f5e"),
				"bg_color": Color(0.26, 0.08, 0.18, 0.96)
			},
			{
				"id": "random_stela",
				"type": "stela",
				"name": "Estela al Azar",
				"rarity": "muy raro",
				"weight": 5,
				"border_color": Color("38bdf8"),
				"bg_color": Color(0.12, 0.16, 0.28, 0.96)
			},
			{
				"id": "ticket_1",
				"type": "ticket",
				"name": "+1 Ticket",
				"amount": 1,
				"rarity": "poco comun",
				"weight": 14,
				"border_color": Color("f59e0b"),
				"bg_color": Color(0.25, 0.14, 0.05, 0.96)
			},
			{
				"id": "ticket_2",
				"type": "ticket",
				"name": "+2 Tickets",
				"amount": 2,
				"rarity": "muy poco comun",
				"weight": 7,
				"border_color": Color("f59e0b"),
				"bg_color": Color(0.25, 0.14, 0.05, 0.96)
			}
		]
	else:
		# Pack Diario, Pack Aventurero Básico, Pack Aventurero Completo
		# +5 Oro (comun), +1 Ficha (poco comun), +3 Fichas (muy poco comun), +1 Carta (muy poco comun), +1 Estela (muy raro)
		pool = [
			{
				"id": "gold_5",
				"type": "gold",
				"name": "+5 Oro",
				"amount": 5,
				"rarity": "comun",
				"weight": 60,
				"border_color": Color("ffd43b"),
				"bg_color": Color(0.18, 0.14, 0.08, 0.96)
			},
			{
				"id": "chip_1",
				"type": "chip",
				"name": "+1 Ficha",
				"amount": 1,
				"rarity": "poco comun",
				"weight": 25,
				"border_color": Color("c084fc"),
				"bg_color": Color(0.15, 0.08, 0.22, 0.96)
			},
			{
				"id": "chip_3",
				"type": "chip",
				"name": "+3 Fichas",
				"amount": 3,
				"rarity": "muy poco comun",
				"weight": 10,
				"border_color": Color("e879f9"),
				"bg_color": Color(0.20, 0.08, 0.26, 0.96)
			},
			{
				"id": "random_card",
				"type": "card",
				"name": "Carta al Azar",
				"rarity": "muy poco comun",
				"weight": 5,
				"border_color": Color("38bdf8"),
				"bg_color": Color(0.08, 0.14, 0.22, 0.96)
			},
			{
				"id": "random_stela",
				"type": "stela",
				"name": "Estela al Azar",
				"rarity": "muy raro",
				"weight": 3,
				"border_color": Color("38bdf8"),
				"bg_color": Color(0.12, 0.16, 0.28, 0.96)
			},
			{
				"id": "black_chip_1",
				"type": "black_chip",
				"name": "+1 Ficha Negra",
				"amount": 1,
				"rarity": "muy raro",
				"weight": 2,
				"border_color": Color("b39ddb"),
				"bg_color": Color(0.12, 0.10, 0.16, 0.96)
			},
			{
				"id": "black_chip_2",
				"type": "black_chip",
				"name": "+2 Fichas Negras",
				"amount": 2,
				"rarity": "legendario",
				"weight": 1,
				"border_color": Color("d8b4fe"),
				"bg_color": Color(0.14, 0.08, 0.20, 0.96)
			}
		]

	var total_weight: int = 0
	for item in pool:
		total_weight += int(item.get("weight", 1))

	var roll: int = randi() % total_weight
	var current: int = 0
	var chosen: Dictionary = pool[0].duplicate(true)
	for item in pool:
		current += int(item.get("weight", 1))
		if roll < current:
			chosen = item.duplicate(true)
			break

	# Resolver carta al azar
	if chosen.get("type", "") == "card":
		var card_def = _resolve_random_card()
		if not card_def.is_empty():
			var c_id: String = card_def.get("id", "")
			chosen["card_id"] = c_id
			chosen["name"] = card_def.get("name", "Carta")
			chosen["rarity"] = card_def.get("rarity", "comun").to_lower()
			if card_def.has("color"):
				chosen["border_color"] = card_def["color"]
			if CardManager.CARD_TEXTURES.has(c_id) and ResourceLoader.exists(CardManager.CARD_TEXTURES[c_id]):
				chosen["custom_texture"] = load(CardManager.CARD_TEXTURES[c_id])
			elif ResourceLoader.exists("res://sprites/ui/cards/backcardcarta.png"):
				chosen["custom_texture"] = load("res://sprites/ui/cards/backcardcarta.png")

	# Resolver skin al azar
	if chosen.get("type", "") == "skin":
		var skin_drop = _resolve_random_skin()
		if not skin_drop.is_empty():
			chosen["skin_id"] = skin_drop["id"]
			chosen["name"] = skin_drop["name"]
			chosen["rarity"] = "ext. raro"
			chosen["border_color"] = Color("f43f5e")
			chosen["bg_color"] = Color(0.26, 0.08, 0.18, 0.96)
			chosen["custom_texture"] = SkinManager.get_skin_texture(skin_drop["id"])
		else:
			# Si todas las skins ya fueron desbloqueadas, compensar con 20 fichas
			chosen["type"] = "chip"
			chosen["id"] = "chip_duplicate_skin"
			chosen["name"] = "+20 Fichas"
			chosen["amount"] = 20
			chosen["rarity"] = "muy poco comun"
			chosen["border_color"] = Color("e879f9")
			chosen["bg_color"] = Color(0.20, 0.08, 0.26, 0.96)

	# Resolver estela al azar
	if chosen.get("type", "") == "stela":
		var stela_drop = _resolve_random_stela()
		if not stela_drop.is_empty():
			chosen["stela_id"] = stela_drop["id"]
			chosen["name"] = stela_drop["name"]
			chosen["rarity"] = stela_drop.get("rarity", "muy raro")
			chosen["border_color"] = stela_drop.get("border_color", Color("38bdf8"))
			chosen["bg_color"] = stela_drop.get("bg_color", Color(0.12, 0.16, 0.28, 0.96))
			chosen["custom_texture"] = StelaManager.get_stela_texture(stela_drop["id"])
		else:
			# Si todas las estelas ya fueron desbloqueadas, compensar con 15 fichas
			chosen["type"] = "chip"
			chosen["id"] = "chip_duplicate_stela"
			chosen["name"] = "+15 Fichas"
			chosen["amount"] = 15
			chosen["rarity"] = "muy poco comun"
			chosen["border_color"] = Color("e879f9")
			chosen["bg_color"] = Color(0.20, 0.08, 0.26, 0.96)

	return chosen

func _start_gacha_opening(pack_id: String, prize_count: int = 10) -> void:
	if _is_bazaar_opening_anim:
		return
	_is_bazaar_opening_anim = true
	
	if bazaar_catalog_view:
		bazaar_catalog_view.visible = false
	if bazaar_opening_view:
		bazaar_opening_view.visible = true
	_set_bazaar_reward_counters_visible(true)
	if bazaar_summary_bar:
		bazaar_summary_bar.visible = false
		bazaar_summary_bar.modulate.a = 0.0

	# Limpiar casillas anteriores y configurar columnas para una simetría perfecta
	if bazaar_casillas_grid:
		match prize_count:
			3:
				bazaar_casillas_grid.columns = 3 # 1 fila de 3
			5:
				bazaar_casillas_grid.columns = 5 # 1 fila de 5
			6:
				bazaar_casillas_grid.columns = 3 # 2 filas de 3
			8:
				bazaar_casillas_grid.columns = 4 # 2 filas de 4
			_:
				bazaar_casillas_grid.columns = 5
		for child in bazaar_casillas_grid.get_children():
			child.queue_free()

	# Generar las recompensas
	var rolled_items: Array[Dictionary] = []
	_bazaar_pending_gold = 0
	_bazaar_pending_chips = 0
	_bazaar_pending_tickets = 0
	_bazaar_pending_black_chips = 0
	_bazaar_pending_cards.clear()
	_bazaar_pending_skins.clear()
	_bazaar_pending_stelas.clear()
	
	for i in range(prize_count):
		var item: Dictionary
		if pack_id == "pack_diario" and i == 0:
			# El pack de aventurero diario otorga 1 ticket garantizado (exactamente 1)
			item = {
				"id": "ticket_1",
				"type": "ticket",
				"name": "+1 Ticket",
				"amount": 1,
				"rarity": "especial",
				"border_color": Color("f59e0b"),
				"bg_color": Color(0.25, 0.14, 0.05, 0.96)
			}
		else:
			item = _roll_gacha_drop(pack_id)
		rolled_items.append(item)
		var it_type: String = item.get("type", "")
		if it_type == "gold":
			_bazaar_pending_gold += int(item.get("amount", 5))
		elif it_type == "chip":
			_bazaar_pending_chips += int(item.get("amount", 1))
		elif it_type == "ticket":
			_bazaar_pending_tickets += int(item.get("amount", 1))
		elif it_type == "black_chip":
			_bazaar_pending_black_chips += int(item.get("amount", 1))
		elif it_type == "card":
			var c_id: String = item.get("card_id", "")
			if c_id != "":
				_bazaar_pending_cards.append(c_id)
		elif it_type == "skin":
			var s_id: String = item.get("skin_id", "")
			if s_id != "":
				_bazaar_pending_skins.append(s_id)
		elif it_type == "stela":
			var st_id: String = item.get("stela_id", "")
			if st_id != "":
				_bazaar_pending_stelas.append(st_id)

	# Instanciar las casillas con escala 0
	var casillas: Array[BazaarCasilla] = []
	for i in range(prize_count):
		var casilla: BazaarCasilla = BAZAAR_CASILLA_SCENE.instantiate()
		casilla.modulate.a = 0.0 # el contenedor restablece la escala: se ocultan hasta que se abre el pack
		bazaar_casillas_grid.add_child(casilla)
		casilla.setup_item(rolled_items[i])
		casillas.append(casilla)

	# Animacion de anticipacion y estallido del icono del Bazar
	var pack_theme_color := Color(0.95, 0.82, 0.35, 1.0)
	if pack_id == "pack_fortuna":
		pack_theme_color = Color(0.85, 0.50, 1.0, 1.0)
	elif pack_id == "pack_diario":
		pack_theme_color = Color(0.35, 1.0, 0.70, 1.0)
	elif pack_id == "pack_aventurero_completo":
		pack_theme_color = Color(1.0, 0.80, 0.30, 1.0)
	elif pack_id == "pack_aventurero_basico":
		pack_theme_color = Color(0.40, 0.75, 1.0, 1.0)

	if bazaar_sunburst:
		bazaar_sunburst.start_rays(pack_theme_color * Color(1.0, 1.0, 1.0, 0.30), 0.55)

	if bazaar_godot_placeholder:
		bazaar_godot_placeholder.visible = true
		bazaar_godot_placeholder.scale = Vector2.ZERO
		bazaar_godot_placeholder.rotation = 0.0
		bazaar_godot_placeholder.modulate = Color.WHITE
		bazaar_godot_placeholder.texture = PACK_TEXTURES.get(pack_id, PACK_TEXTURES["pack_diario"])

		var pack_tween := create_tween()
		pack_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		
		# 1. Aparece con rebote
		pack_tween.tween_property(bazaar_godot_placeholder, "scale", Vector2(1.3, 1.3), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
		# 2. Temblor / vibracion con anticipacion e intensificacion de rayos
		if bazaar_sunburst:
			pack_tween.tween_callback(func(): bazaar_sunburst.set_flare(2.4, 0.55))
		for s in range(5):
			var rot_offset: float = deg_to_rad(randf_range(-10.0, 10.0))
			var sc_val: float = randf_range(1.2, 1.4)
			pack_tween.tween_property(bazaar_godot_placeholder, "rotation", rot_offset, 0.05)
			pack_tween.parallel().tween_property(bazaar_godot_placeholder, "scale", Vector2(sc_val, sc_val), 0.05)
			
		# 3. Estallido del orbe!
		pack_tween.tween_property(bazaar_godot_placeholder, "scale", Vector2(2.5, 2.5), 0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		pack_tween.parallel().tween_property(bazaar_godot_placeholder, "modulate:a", 0.0, 0.15)
		pack_tween.tween_callback(func():
			bazaar_godot_placeholder.visible = false
			if bazaar_opening_view:
				var center_pos: Vector2 = bazaar_godot_placeholder.global_position + bazaar_godot_placeholder.pivot_offset
				StarBurst.create_burst(bazaar_opening_view, center_pos, pack_theme_color, 1.1, 20)
			if bazaar_sunburst:
				bazaar_sunburst.set_flare(0.5, 0.35)
			if SoundManager:
				SoundManager.vibrate_heavy()
				SoundManager.play_card()
		)
		
		# 4. Salen las casillas desde el centro
		pack_tween.tween_callback(func():
			_animate_casillas_burst(casillas)
		)
	else:
		_animate_casillas_burst(casillas)

func _play_bazaar_casilla_sound(snd_type: String) -> void:
	if SoundManager:
		if snd_type == "chip" or snd_type == "skin" or snd_type == "black_chip":
			SoundManager.play_victory()
		elif snd_type == "card":
			SoundManager.play_card()
		else:
			SoundManager.play_coin()

func _animate_casillas_burst(casillas: Array[BazaarCasilla]) -> void:
	var burst_tween := create_tween()
	burst_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	
	# 1. Salen las casillas con rebote y ligero escalonado
	for i in range(casillas.size()):
		var casilla: BazaarCasilla = casillas[i]
		casilla.scale = Vector2.ZERO
		casilla.modulate.a = 1.0
		var delay: float = float(i) * 0.035
		burst_tween.parallel().tween_property(casilla, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)

	burst_tween.tween_interval(0.20)
	
	# 2. Separar casillas comunes vs alta rareza
	var regular_casillas: Array[BazaarCasilla] = []
	var high_tier_casillas: Array[BazaarCasilla] = []
	for c in casillas:
		if c.is_high_tier():
			high_tier_casillas.append(c)
		else:
			regular_casillas.append(c)

	# 3. Revelar casillas regulares escalonadamente
	for i in range(regular_casillas.size()):
		var casilla: BazaarCasilla = regular_casillas[i]
		burst_tween.tween_callback(func():
			if is_instance_valid(casilla):
				casilla.reveal(0.0)
				var it_type: String = casilla.item_data.get("type", "gold")
				_play_bazaar_casilla_sound(it_type)
		)
		burst_tween.tween_interval(0.09)

	# 4. Revelar casillas de alta rareza con suspenso dramático y partículas
	if not high_tier_casillas.is_empty():
		burst_tween.tween_interval(0.15)
		for casilla in high_tier_casillas:
			burst_tween.tween_callback(func():
				if is_instance_valid(casilla):
					casilla.play_suspense_shake(0.35)
					if SoundManager:
						SoundManager.play_card()
			)
			burst_tween.tween_interval(0.36)

			burst_tween.tween_callback(func():
				if is_instance_valid(casilla):
					casilla.reveal(0.0)
					if bazaar_opening_view:
						var burst_pos: Vector2 = casilla.global_position + (casilla.size * 0.5)
						var b_color: Color = casilla.item_data.get("border_color", Color("ffd43b"))
						StarBurst.create_burst(bazaar_opening_view, burst_pos, b_color, 0.85, 14)
					if SoundManager:
						SoundManager.play_victory()
			)
			burst_tween.tween_interval(0.25)
	else:
		burst_tween.tween_interval(0.20)
	
	# 5. Mostrar barra de resumen
	burst_tween.tween_callback(func():
		_show_bazaar_summary()
	)

func _show_bazaar_summary() -> void:
	# Las casillas ya muestran cada premio: aquí solo aparece el botón para reclamarlos
	if not bazaar_summary_bar:
		_is_bazaar_opening_anim = false
		return

	bazaar_summary_bar.visible = true
	bazaar_summary_bar.modulate.a = 0.0
	bazaar_summary_bar.scale = Vector2(0.85, 0.85)
	bazaar_summary_bar.pivot_offset = bazaar_summary_bar.size / 2.0
	
	var summary_tween := create_tween()
	summary_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	summary_tween.tween_property(bazaar_summary_bar, "modulate:a", 1.0, 0.25)
	summary_tween.parallel().tween_property(bazaar_summary_bar, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	summary_tween.tween_callback(func():
		_is_bazaar_opening_anim = false
		if SoundManager:
			SoundManager.play_victory()
	)

func _on_bazaar_claim_rewards_pressed() -> void:
	if _is_bazaar_opening_anim:
		return
	_is_bazaar_opening_anim = true

	if bazaar_sunburst:
		bazaar_sunburst.stop_rays()

	if bazaar_summary_bar:
		var summary_fade := create_tween()
		summary_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		summary_fade.tween_property(bazaar_summary_bar, "modulate:a", 0.0, 0.15)
		summary_fade.tween_callback(func(): bazaar_summary_bar.visible = false)

	# Obtener las casillas actuales para volar
	var casillas_to_fly: Array[BazaarCasilla] = []
	if bazaar_casillas_grid:
		for child in bazaar_casillas_grid.get_children():
			if child is BazaarCasilla and is_instance_valid(child):
				casillas_to_fly.append(child)

	if casillas_to_fly.is_empty():
		_finalize_bazaar_claim()
		return

	# Animación de vuelo de cada casilla hacia su respectivo contador en la cabecera
	var max_fly_time: float = 0.50
	for i in range(casillas_to_fly.size()):
		var casilla: BazaarCasilla = casillas_to_fly[i]
		var it_data: Dictionary = casilla.item_data
		var it_type: String = it_data.get("type", "gold")

		var target_node: Control = null
		var fly_tex: Texture2D = ICON_COIN
		match it_type:
			"gold":
				target_node = bazaar_gold_label
				fly_tex = ICON_COIN
			"chip":
				target_node = bazaar_chips_label
				fly_tex = ICON_FICHA
			"black_chip":
				target_node = bazaar_black_chips_label
				fly_tex = ICON_FICHA_NEGRA
			"ticket":
				target_node = bazaar_tickets_label
				fly_tex = ICON_TICKET
			_:
				target_node = bazaar_gold_label
				if casilla.has_method("get_icon_texture") and casilla.get_icon_texture() != null:
					fly_tex = casilla.get_icon_texture()
				elif "icon_rect" in casilla and casilla.icon_rect and casilla.icon_rect.texture:
					fly_tex = casilla.icon_rect.texture
				else:
					fly_tex = ICON_COIN

		var start_pos: Vector2 = casilla.global_position + (casilla.size * 0.5)
		var end_pos: Vector2 = target_node.global_position + (target_node.size * 0.5) if (target_node and is_instance_valid(target_node)) else start_pos + Vector2(0, -200)

		# Desvanecer casilla original
		var card_fade := create_tween()
		card_fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		card_fade.tween_property(casilla, "modulate:a", 0.35, 0.20)

		# Crear icono flotante
		var fly_icon := TextureRect.new()
		fly_icon.texture = fly_tex
		fly_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fly_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fly_icon.custom_minimum_size = Vector2(34, 34)
		fly_icon.size = Vector2(34, 34)
		fly_icon.pivot_offset = Vector2(17, 17)
		fly_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fly_icon.process_mode = Node.PROCESS_MODE_ALWAYS
		bazaar_panel.add_child(fly_icon)
		fly_icon.global_position = start_pos - fly_icon.pivot_offset

		# Curva Bézier
		var mid_pos: Vector2 = (start_pos + end_pos) * 0.5 + Vector2(randf_range(-40.0, 40.0), -randf_range(60.0, 110.0))
		var delay: float = float(i) * 0.035

		var fly_tween := create_tween()
		fly_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		if delay > 0.0:
			fly_tween.tween_interval(delay)

		fly_tween.parallel().tween_method(
			func(t: float):
				if is_instance_valid(fly_icon):
					var p0 = start_pos
					var p1 = mid_pos
					var p2 = end_pos
					var omt = 1.0 - t
					var cur_pos = (omt * omt * p0) + (2.0 * omt * t * p1) + (t * t * p2)
					fly_icon.global_position = cur_pos - fly_icon.pivot_offset,
			0.0, 1.0, 0.42
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

		fly_tween.parallel().tween_property(fly_icon, "scale", Vector2(0.5, 0.5), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

		fly_tween.tween_callback(func():
			if is_instance_valid(fly_icon):
				fly_icon.queue_free()
			if is_instance_valid(target_node):
				target_node.pivot_offset = target_node.size * 0.5
				var punch := create_tween()
				punch.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				punch.tween_property(target_node, "scale", Vector2(1.3, 1.3), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				punch.tween_property(target_node, "scale", Vector2.ONE, 0.12)
			if SoundManager:
				SoundManager.play_coin()
		)

	var total_time: float = max_fly_time + float(casillas_to_fly.size()) * 0.035
	var claim_finish_timer := get_tree().create_timer(total_time)
	claim_finish_timer.timeout.connect(_finalize_bazaar_claim)

func _finalize_bazaar_claim() -> void:
	bazaar_rewards_claimed.emit(_bazaar_pending_gold, _bazaar_pending_chips, _bazaar_pending_cards.duplicate(), _bazaar_pending_skins.duplicate(), _bazaar_pending_tickets, _bazaar_pending_black_chips, _bazaar_pending_stelas.duplicate())
	_bazaar_pending_gold = 0
	_bazaar_pending_chips = 0
	_bazaar_pending_tickets = 0
	_bazaar_pending_black_chips = 0
	_bazaar_pending_cards.clear()
	_bazaar_pending_skins.clear()
	_bazaar_pending_stelas.clear()

	if bazaar_casillas_grid:
		for child in bazaar_casillas_grid.get_children():
			child.queue_free()

	if bazaar_opening_view:
		bazaar_opening_view.visible = false
	if bazaar_catalog_view:
		bazaar_catalog_view.visible = true
	_set_bazaar_reward_counters_visible(false)
	_is_bazaar_opening_anim = false
	_update_bazaar_affordability_only()

func _debug_toggle_all_cosmetics() -> void:
	if not save_manager:
		return
	var msg: String = ""
	if save_manager.has_any_unlocked_cosmetics():
		save_manager.lock_all_cosmetics()
		if player_ref and is_instance_valid(player_ref):
			player_ref.set_skin(save_manager.get_equipped_skin())
			player_ref.set_stela(save_manager.get_equipped_stela())
			player_ref.set_projectile_variant(save_manager.get_equipped_projectile())
		msg = tr("Cosméticos bloqueados (solo predeterminados)")
		if SoundManager:
			SoundManager.play_click()
	else:
		save_manager.unlock_all_cosmetics()
		msg = tr("Todos los cosméticos desbloqueados")
		if SoundManager:
			SoundManager.play_victory()

	if wardrobe_panel and is_instance_valid(wardrobe_panel) and wardrobe_panel.visible:
		wardrobe_panel.refresh_cosmetics_state()

	print("[DEBUG Alt+Y] %s" % msg)
	show_debug_toast(msg)
