extends Node2D
class_name LobbyRoom

signal exit_door_entered(is_hard_mode: bool)
signal normal_door_entered
signal hard_door_entered
signal chest_pedestal_triggered
signal ad_pedestal_triggered
signal shield_pedestal_triggered
signal race_pedestal_triggered
signal shop_pedestal_triggered
signal dangerous_gold_triggered(uses_count: int)
signal credits_pedestal_triggered
signal wardrobe_pedestal_triggered
signal bazaar_pedestal_triggered

@onready var normal_door: DoorExit = $NormalDoor
@onready var hard_door: DoorExit = $HardDoor
@onready var chest_pedestal: ChestPedestal = get_node_or_null("ChestPedestal")
@onready var ad_pedestal: Node = get_node_or_null("AdCardPedestal")
@onready var shield_pedestal: ShieldPedestal = get_node_or_null("ShieldPedestal")
@onready var race_pedestal: RacePedestal = get_node_or_null("RacePedestal")
@onready var shop_pedestal: ShopPedestal = $ShopPedestal
@onready var dangerous_gold_pickup: DangerousGoldPickup = $DangerousGoldPickup
@onready var wardrobe_pedestal: WardrobePedestal = $WardrobePedestal
@onready var bazaar_pedestal: BazaarPedestal = $BazaarPedestal

var exit_door: DoorExit:
	get:
		return normal_door

var _current_target_room: int = 1

func _ready() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p and is_instance_valid(p):
		p.is_in_safe_zone = true
	if normal_door:
		normal_door.set_door_theme(Color(0.15, 0.65, 0.85, 0.75), Color(0.35, 0.85, 1.0))
		normal_door.door_triggered.connect(_on_normal_door_triggered)
	if hard_door:
		hard_door.set_door_theme(Color(0.85, 0.22, 0.15, 0.75), Color(1.0, 0.45, 0.3))
		hard_door.door_triggered.connect(_on_hard_door_triggered)
	_update_exit_doors_text()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_exit_doors_text())
	if chest_pedestal:
		chest_pedestal.pedestal_triggered.connect(func(): chest_pedestal_triggered.emit())
	if ad_pedestal and ad_pedestal.has_signal("pedestal_triggered"):
		ad_pedestal.pedestal_triggered.connect(_on_ad_pedestal_triggered)
	if shield_pedestal:
		shield_pedestal.shield_pedestal_triggered.connect(_on_shield_pedestal_triggered)
	if race_pedestal:
		race_pedestal.race_pedestal_triggered.connect(func(): race_pedestal_triggered.emit())
	if shop_pedestal:
		shop_pedestal.shop_pedestal_triggered.connect(func(): shop_pedestal_triggered.emit())
	if dangerous_gold_pickup:
		dangerous_gold_pickup.dangerous_gold_collected.connect(_on_dangerous_gold_collected)
	if wardrobe_pedestal:
		wardrobe_pedestal.wardrobe_triggered.connect(func(): wardrobe_pedestal_triggered.emit())
	if bazaar_pedestal:
		bazaar_pedestal.bazaar_triggered.connect(func(): bazaar_pedestal_triggered.emit())

func _update_exit_doors_text() -> void:
	if normal_door:
		if _current_target_room > 1:
			normal_door.set_door_state(true, tr("MODO NORMAL (HAB. %d)") % _current_target_room)
		else:
			normal_door.set_door_state(true, tr("MODO NORMAL"))
	if hard_door:
		if _current_target_room > 1:
			hard_door.set_door_state(true, tr("MODO DIFÍCIL (HAB. %d)") % _current_target_room)
		else:
			hard_door.set_door_state(true, tr("MODO DIFÍCIL"))

func _on_normal_door_triggered() -> void:
	normal_door_entered.emit()
	exit_door_entered.emit(false)

func _on_hard_door_triggered() -> void:
	hard_door_entered.emit()
	exit_door_entered.emit(true)

func _on_ad_pedestal_triggered() -> void:
	ad_pedestal_triggered.emit()

func _on_shield_pedestal_triggered() -> void:
	shield_pedestal_triggered.emit()

func _on_dangerous_gold_collected(uses_count: int) -> void:
	dangerous_gold_triggered.emit(uses_count)

func set_ad_claimed(claimed: bool) -> void:
	if ad_pedestal:
		ad_pedestal.set_claimed(claimed)

func set_shield_claimed(claimed: bool) -> void:
	if shield_pedestal:
		shield_pedestal.set_claimed(claimed)

func set_pact_active(active: bool) -> void:
	if dangerous_gold_pickup:
		dangerous_gold_pickup.set_pact_active(active)

func set_dangerous_gold_uses(uses: int) -> void:
	set_pact_active(uses > 0)

func _physics_process(_delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		var local_pos = to_local(player.global_position)
		if abs(local_pos.x) > 370.0 or abs(local_pos.y) > 470.0:
			player.global_position = to_global(Vector2.ZERO)
			if "velocity" in player:
				player.velocity = Vector2.ZERO

