extends Node2D

@onready var player: Player = $Player
@onready var hud: GameHUD = $HUD

func _ready() -> void:
	if hud and player:
		hud.joystick_moved.connect(player.set_joystick_vector)
