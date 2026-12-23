extends Node2D

const ProceduralFloorGenerator = preload("res://scripts/environment/procedural_floor_generator.gd")

@export var arena_size: Vector2 = Vector2(2400, 3200)
@export var grid_step: float = 40.0
@export var floor_seed: int = 9999
@export var is_lobby: bool = false
@export var is_rest_room: bool = false
@export var room_number: int = 1
@export var custom_grass_color: Color = Color(0, 0, 0, 0)

var _floor_data: Dictionary = {}

func _ready() -> void:
	if GameSettings:
		GameSettings.performance_mode_changed.connect(_on_performance_mode_changed)
	_generate_floor()
	AmbientMotes.create(self, arena_size, Color(0.45, 0.8, 1.0) if is_rest_room else Color(1.0, 0.72, 0.35))

func _on_performance_mode_changed(_enabled: bool) -> void:
	_generate_floor()
	queue_redraw()

func _generate_floor() -> void:
	var rect := Rect2(-arena_size / 2.0, arena_size)
	if is_rest_room:
		_floor_data = ProceduralFloorGenerator.generate_rest_room_floor_data(rect, floor_seed)
	elif is_lobby:
		_floor_data = ProceduralFloorGenerator.generate_lobby_floor_data(rect, floor_seed)
	else:
		var grass_col: Color = custom_grass_color if custom_grass_color.a > 0.0 else ProceduralFloorGenerator.get_grass_color_for_level(room_number)
		_floor_data = ProceduralFloorGenerator.generate_floor_data(PackedVector2Array(), rect, floor_seed, grass_col, room_number)

func _draw() -> void:
	# Fondo base: color #11211e solicitado (o gris sólido COLOR_DARK_ROCK_BASE en lobby/descanso en modo rendimiento)
	var base_bg: Color
	if (is_lobby or is_rest_room) and GameSettings and GameSettings.is_performance_mode():
		base_bg = ProceduralFloorGenerator.COLOR_DARK_ROCK_BASE
	else:
		base_bg = Color("11211e")
	draw_rect(Rect2(-arena_size / 2.0, arena_size), base_bg)
	
	# Suelo procedural: tapete/roca oscura en lobby y sala de descanso, o roca/pasto en mazmorra
	if _floor_data.is_empty():
		_generate_floor()
		
	ProceduralFloorGenerator.draw_floor(self, _floor_data)
	
	# Borde delimitador de la arena (línea limpia que corta el mapa)
	var border_col: Color = Color("11211e").lightened(0.25)
	draw_rect(Rect2(-arena_size / 2.0, arena_size), border_col, false, 2.0)

