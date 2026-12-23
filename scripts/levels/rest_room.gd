extends Node2D
class_name RestRoom

signal exit_door_entered
signal shop_encountered
signal beggar_encountered(beggar: DungeonBeggar)
signal poker_triggered(table: PokerTable)

@onready var exit_door: DoorExit = $ExitDoor
@onready var shop_pedestal: ShopPedestal = $ShopPedestal
@onready var beggar: DungeonBeggar = $DungeonBeggar
@onready var poker_table: PokerTable = $PokerTable
@onready var title_label: Label = $TitleLabel

var _can_exit: bool = false

func _ready() -> void:
	var p = get_tree().get_first_node_in_group("player")
	if p and is_instance_valid(p):
		p.is_in_safe_zone = true
	_can_exit = false
	if exit_door:
		exit_door.set_door_theme(Color(0.18, 0.68, 0.52, 0.8), Color(0.38, 0.92, 0.72))
		exit_door.set_door_state(true, tr("CONTINUAR AVENTURA"))
		exit_door.door_triggered.connect(_on_exit_door_triggered)
	if shop_pedestal:
		shop_pedestal.shop_pedestal_triggered.connect(func(): shop_encountered.emit())
	if beggar:
		beggar.beggar_interaction_requested.connect(func(): beggar_encountered.emit(beggar))
	if poker_table:
		poker_table.poker_triggered.connect(func(tbl): poker_triggered.emit(tbl))
	_update_texts()
	if LocalizationManager:
		LocalizationManager.language_changed.connect(func(_l): _update_texts())
		
	# Tiempo de gracia al entrar a la sala de descanso (0.8s) para evitar triggers accidentales
	var arm_timer := get_tree().create_timer(0.8)
	arm_timer.timeout.connect(func(): _can_exit = true)

func _update_texts() -> void:
	if title_label:
		title_label.text = tr("ZONA DE DESCANSO")
	if exit_door:
		exit_door.set_door_state(true, tr("CONTINUAR AVENTURA"))

func _on_exit_door_triggered() -> void:
	if not _can_exit:
		return
	exit_door_entered.emit()

func _physics_process(_delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player") as Node2D
	if player and is_instance_valid(player):
		var local_pos = to_local(player.global_position)
		if abs(local_pos.x) > 370.0 or abs(local_pos.y) > 470.0:
			player.global_position = to_global(Vector2.ZERO)
			if "velocity" in player:
				player.velocity = Vector2.ZERO
