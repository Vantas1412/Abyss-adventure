extends Control
class_name ChestModal

signal closed

var player: Player = null
var save_manager: SaveManager = null
var hud: GameHUD = null

var vault_gold: int = 0

# Elementos de la interfaz
@onready var backdrop: ColorRect = $Backdrop
@onready var modal_card: PanelContainer = $Center/Card
@onready var title_label: Label = $Center/Card/VBox/Header/Title
@onready var btn_close: Button = $Center/Card/VBox/Header/BtnClose

@onready var pocket_header_label: Label = $Center/Card/VBox/BalanceRow/PocketCard/VBox/HeaderLabel
@onready var pocket_gold_label: Label = $Center/Card/VBox/BalanceRow/PocketCard/VBox/HBox/AmountLabel
@onready var vault_header_label: Label = $Center/Card/VBox/BalanceRow/VaultCard/VBox/HeaderLabel
@onready var vault_gold_label: Label = $Center/Card/VBox/BalanceRow/VaultCard/VBox/HBox/AmountLabel

@onready var btn_deposit: Button = $Center/Card/VBox/ButtonsRow/BtnDeposit
@onready var btn_withdraw: Button = $Center/Card/VBox/ButtonsRow/BtnWithdraw
@onready var status_label: Label = $Center/Card/VBox/Footer/StatusLabel

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if btn_close:
		btn_close.pressed.connect(_on_close_pressed)

	if btn_deposit:
		btn_deposit.pressed.connect(_on_deposit_pressed)
	if btn_withdraw:
		btn_withdraw.pressed.connect(_on_withdraw_pressed)

	_update_texts()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_texts())

	_update_ui()

	var motion := UIMotion.new()
	add_child(motion)
	motion.loop($Center/Card/VBox/BalanceRow/PocketCard/VBox/HBox/Icon, UIMotion.Loop.FLIP)
	motion.loop($Center/Card/VBox/BalanceRow/VaultCard/VBox/HBox/Icon, UIMotion.Loop.BOB, 0.5)
	UIMotion.enter(modal_card, 0.0, Vector2(0, 60), 0.8)
	UIMotion.enter_all($Center/Card/VBox/BalanceRow.get_children(), 0.12, 0.06, Vector2(0, 24), 0.8)

func setup(p_player: Player, p_save_manager: SaveManager, p_hud: GameHUD) -> void:
	player = p_player
	save_manager = p_save_manager
	hud = p_hud

	if save_manager:
		vault_gold = save_manager.load_saved_vault_gold()
		if not save_manager.vault_gold_loaded.is_connected(_on_vault_gold_cloud_loaded):
			save_manager.vault_gold_loaded.connect(_on_vault_gold_cloud_loaded)
	else:
		vault_gold = 0

	_update_ui()

func _on_vault_gold_cloud_loaded(new_vault_gold: int) -> void:
	vault_gold = new_vault_gold
	_update_ui()

func _update_texts() -> void:
	if title_label:
		title_label.text = tr("📦 BAÚL")
	if pocket_header_label:
		pocket_header_label.text = tr("En Bolsillo")
	if vault_header_label:
		vault_header_label.text = tr("Ahorrado en Baúl")
	if btn_deposit:
		btn_deposit.text = tr("Guardar")
	if btn_withdraw:
		btn_withdraw.text = tr("Retirar")

func _update_ui() -> void:
	var pocket_amt := player.gold if player else 0
	if pocket_gold_label:
		pocket_gold_label.text = str(pocket_amt)
	if vault_gold_label:
		vault_gold_label.text = str(vault_gold)

	if btn_deposit:
		btn_deposit.disabled = (pocket_amt <= 0)
	if btn_withdraw:
		btn_withdraw.disabled = (vault_gold <= 0)

func _on_deposit_pressed() -> void:
	if not player or player.gold <= 0:
		return
	var total = player.gold
	player.set_gold(0)
	vault_gold += total

	_sync_and_save()
	UIMotion.punch(vault_gold_label, 1.5)
	_show_status(tr("¡Guardaste todo tu oro (%d) en el baúl!") % total, Color(0.35, 0.95, 0.45))
	if SoundManager:
		SoundManager.play_coin()

func _on_withdraw_pressed() -> void:
	if not player or vault_gold <= 0:
		return
	var total = vault_gold
	vault_gold = 0
	player.add_gold(total)

	_sync_and_save()
	UIMotion.punch(pocket_gold_label, 1.5)
	_show_status(tr("¡Retiraste todo el oro (%d) del baúl!") % total, Color(1.0, 0.88, 0.35))
	if SoundManager:
		SoundManager.play_coin()

func _sync_and_save() -> void:
	if save_manager and player:
		save_manager.save_gold(player.gold)
		save_manager.save_vault_gold(vault_gold)
	if hud and player:
		hud.update_gold(player.gold)
	_update_ui()

func _show_status(msg: String, col: Color) -> void:
	if status_label:
		status_label.text = msg
		status_label.modulate = col

func _on_close_pressed() -> void:
	if SoundManager:
		SoundManager.play_click()
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
