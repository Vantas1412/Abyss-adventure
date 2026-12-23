extends RefCounted
class_name PedestalMotion

## Movimiento de los pedestales del lobby y la sala de descanso (solo visual).
## La base respira con luz y el icono flota; cuando el jugador se acerca, el icono crece y se mueve más.

const NEAR_DISTANCE: float = 150.0

static func animate(pedestal: Node2D, base: Sprite2D, icon: Sprite2D, base_icon_y: float, speed: float, amplitude: float, delta: float) -> void:
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	var phase: float = pedestal.position.x * 0.013 + pedestal.position.y * 0.021 # que no floten todos a la vez

	var player := pedestal.get_tree().get_first_node_in_group("player") as Node2D
	var target: float = 0.0
	if player:
		target = clampf(1.0 - (player.global_position.distance_to(pedestal.global_position) - 60.0) / (NEAR_DISTANCE - 60.0), 0.0, 1.0)
	var near: float = lerpf(pedestal.get_meta("near", 0.0), target, minf(1.0, delta * 7.0))
	pedestal.set_meta("near", near)

	if base:
		var glow: float = 1.0 + 0.10 * sin(t * 2.0 + phase) + 0.35 * near
		base.self_modulate = Color(glow, glow, glow)
	if icon:
		if not pedestal.has_meta("icon_scale"):
			pedestal.set_meta("icon_scale", icon.scale)
		icon.position.y = base_icon_y - 6.0 * near + sin(t * speed + phase) * amplitude * (1.0 + 0.5 * near)
		icon.rotation = deg_to_rad(sin(t * speed * 0.65 + phase) * (4.0 + 5.0 * near))
		if not pedestal.has_meta("icon_busy"):
			icon.scale = (pedestal.get_meta("icon_scale") as Vector2) * (1.0 + 0.18 * near)
