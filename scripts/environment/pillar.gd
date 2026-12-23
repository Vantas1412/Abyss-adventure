extends StaticBody2D

@export var radius: float = 36.0

func _draw() -> void:
	# Sombra suave
	draw_circle(Vector2(4, 8), radius, Color(0.0, 0.0, 0.0, 0.35))
	# Base de piedra
	draw_circle(Vector2.ZERO, radius, Color(0.2, 0.23, 0.28, 1.0))
	# Borde de piedra
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(0.35, 0.4, 0.48, 1.0), 3.0, true)
	# Relieve superior
	draw_circle(Vector2(-6, -6), radius * 0.4, Color(0.4, 0.46, 0.55, 0.8))
