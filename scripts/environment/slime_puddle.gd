extends Area2D
class_name SlimePuddle

@export var duration: float = 2.8
@export var puddle_radius: float = 24.0
@export var slow_intensity: float = 0.35 # Reduce 35% de velocidad
@export var slow_duration: float = 1.2

var _current_radius: float = 0.0
var _current_alpha: float = 0.85

var _player_stepping: bool = false
var _tracked_player: Player = null
var _visual_drag_offset: Vector2 = Vector2.ZERO
const MAX_DRAG: float = 12.0

# Textura de degradado radial compartida (suave de verde a transparente)
static var _gradient_tex: GradientTexture2D = null

static func _get_gradient_texture() -> GradientTexture2D:
	if not _gradient_tex:
		var grad := Gradient.new()
		grad.offsets = [0.0, 0.35, 0.70, 1.0]
		# Centro verde brillante -> verde viscoso intermedio -> verde translúcido -> transparente total
		grad.colors = [
			Color(0.40, 0.88, 0.20, 0.88),
			Color(0.28, 0.68, 0.16, 0.72),
			Color(0.20, 0.52, 0.12, 0.35),
			Color(0.16, 0.45, 0.10, 0.0) # Desvanecimiento a alfa 0 sin borde ni contorno duro
		]
		_gradient_tex = GradientTexture2D.new()
		_gradient_tex.gradient = grad
		_gradient_tex.fill = GradientTexture2D.FILL_RADIAL
		_gradient_tex.fill_from = Vector2(0.5, 0.5)
		_gradient_tex.fill_to = Vector2(0.5, 0.0)
		_gradient_tex.width = 64
		_gradient_tex.height = 64
	return _gradient_tex

func _ready() -> void:
	z_index = 1
	z_as_relative = false
	collision_layer = 0
	collision_mask = 33 # Jugador (1 y 32)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	# La hitbox permanece estrictamente como un círculo estático en Vector2.ZERO
	var col = get_node_or_null("CollisionShape2D")
	if col and col.shape:
		col.shape = col.shape.duplicate()
		if col.shape is CircleShape2D:
			col.shape.radius = puddle_radius * 0.65
		col.position = Vector2.ZERO
		
	# Aparición orgánica suave
	var tw := create_tween()
	tw.tween_property(self, "_current_radius", puddle_radius, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, 0.16)
	
	# Desvanecimiento suave en GPU mediante modulate al expirar
	var lifetime_tw := create_tween()
	var fade_delay: float = maxf(0.1, duration - 0.7)
	lifetime_tw.tween_interval(fade_delay)
	lifetime_tw.tween_property(self, "modulate:a", 0.0, 0.7)
	lifetime_tw.tween_callback(queue_free)
	
	# Desactivar procesamiento de físicas por defecto para optimizar CPU (solo se activa cuando el jugador la pisa)
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	if _player_stepping and is_instance_valid(_tracked_player):
		# Mantiene la ralentización mientras el jugador permanezca pisando la mancha
		if _tracked_player.has_method("apply_slow"):
			_tracked_player.apply_slow(slow_intensity, 0.25)
			
		# Arrastre visual: la mancha se estira suavemente en la dirección de la pisada
		var p_vel: Vector2 = _tracked_player.velocity
		if p_vel.length_squared() > 100.0:
			var p_dir := p_vel.normalized()
			var target_drag := _visual_drag_offset + p_dir * delta * 42.0
			_visual_drag_offset = target_drag.limit_length(MAX_DRAG)
			queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_player_stepping = true
		_tracked_player = body
		set_physics_process(true)
		if body.has_method("apply_slow"):
			body.apply_slow(slow_intensity, slow_duration)

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_player_stepping = false
		if _tracked_player == body:
			_tracked_player = null
		set_physics_process(false)

func _draw() -> void:
	if _current_radius <= 0.1:
		return
		
	var tex := _get_gradient_texture()
	var r: float = _current_radius * 1.25
	var base_rect := Rect2(-r, -r, r * 2.0, r * 2.0)
	var tint := Color(1.0, 1.0, 1.0, _current_alpha)
	
	# 1. Dibujar mancha suave con degradado radial de verde a transparente (sin trazo ni contorno duro)
	draw_texture_rect(tex, base_rect, false, tint)
	
	# 2. Si el jugador pisó la mancha, dibujar la estela arrastrada suave (máximo 2 pasos para alto rendimiento)
	var drag_len: float = _visual_drag_offset.length()
	if drag_len > 1.2:
		var steps: int = mini(2, int(ceil(drag_len / 6.0)))
		for s in range(1, steps + 1):
			var t_step: float = float(s) / float(steps)
			var step_pos: Vector2 = _visual_drag_offset * t_step
			var step_r: float = r * (1.0 - t_step * 0.14)
			var step_alpha: float = _current_alpha * (1.0 - t_step * 0.22)
			var step_rect := Rect2(step_pos.x - step_r, step_pos.y - step_r, step_r * 2.0, step_r * 2.0)
			draw_texture_rect(tex, step_rect, false, Color(1.0, 1.0, 1.0, step_alpha))
