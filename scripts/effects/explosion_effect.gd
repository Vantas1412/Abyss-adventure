extends Node2D
class_name ExplosionEffect

const SCENE: PackedScene = preload("res://scenes/effects/explosion_effect.tscn")
const RANGE_EXP_TEX: Texture2D = preload("res://sprites/particles/range exp.png")

## A partir de este número de explosiones a la vez, las nuevas muestran solo la onda expansiva (sin humo ni chispas)
const MAX_WITH_PARTICLES: int = 6
const MAX_WITH_PARTICLES_PERFORMANCE: int = 3
static var _active: int = 0

@onready var smoke_particles: CPUParticles2D = $SmokeParticles
@onready var spark_particles: CPUParticles2D = $SparkParticles
@onready var blast_sprite: Sprite2D = $BlastSprite

var _explosion_scale: float = 1.0

func _enter_tree() -> void:
	_active += 1

func _exit_tree() -> void:
	_active -= 1

func _ensure_nodes() -> void:
	if not smoke_particles:
		smoke_particles = get_node_or_null("SmokeParticles")
	if not spark_particles:
		spark_particles = get_node_or_null("SparkParticles")
	if not blast_sprite:
		blast_sprite = get_node_or_null("BlastSprite")
	if not blast_sprite:
		blast_sprite = Sprite2D.new()
		blast_sprite.name = "BlastSprite"
		blast_sprite.texture = RANGE_EXP_TEX
		blast_sprite.visible = false
		add_child(blast_sprite)
		move_child(blast_sprite, 0)

func play_explosion(pos: Vector2, p_scale: float = 1.0, play_sfx: bool = false) -> void:
	top_level = true
	global_position = pos
	if has_method("reset_physics_interpolation"):
		reset_physics_interpolation()
	_explosion_scale = p_scale
	_ensure_nodes()
	
	if play_sfx and is_inside_tree() and get_tree().root.has_node("SoundManager"):
		get_tree().root.get_node("SoundManager").play_explosion()
		
	var particle_scale: float = clampf(p_scale, 0.7, 1.8)
	var is_perf: bool = GameSettings.is_performance_mode()
	var with_particles: bool = _active <= (MAX_WITH_PARTICLES_PERFORMANCE if is_perf else MAX_WITH_PARTICLES)
	if is_perf and with_particles:
		# Menos piezas, el mismo tamaño de explosión
		if smoke_particles:
			smoke_particles.amount = 5
		if spark_particles:
			spark_particles.amount = 4
	# 1. Configurar y disparar partículas de humo/fuego amarillo-naranja
	if smoke_particles and with_particles:
		smoke_particles.scale_amount_min = 1.25 * particle_scale
		smoke_particles.scale_amount_max = 2.45 * particle_scale
		smoke_particles.initial_velocity_min = 70.0 * particle_scale
		smoke_particles.initial_velocity_max = 175.0 * particle_scale
		smoke_particles.restart()
		smoke_particles.emitting = true
		
	# 2. Configurar y disparar chispas ardientes
	if spark_particles and with_particles:
		spark_particles.scale_amount_min = 0.22 * particle_scale
		spark_particles.scale_amount_max = 0.42 * particle_scale
		spark_particles.initial_velocity_min = 160.0 * particle_scale
		spark_particles.initial_velocity_max = 320.0 * particle_scale
		spark_particles.restart()
		spark_particles.emitting = true
		
	# 3. Onda expansiva con Sprite2D usando "range exp.png" (eliminando círculos dibujados por CPU)
	if blast_sprite:
		blast_sprite.visible = true
		blast_sprite.scale = Vector2.ZERO
		blast_sprite.modulate = Color(1.5, 1.25, 0.45, 0.95)
		var target_scale: Vector2 = Vector2.ONE * p_scale
		var tw_blast := create_tween()
		tw_blast.parallel().tween_property(blast_sprite, "scale", target_scale, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_blast.parallel().tween_property(blast_sprite, "modulate:a", 0.0, 0.38)
		tw_blast.tween_callback(func(): if is_instance_valid(blast_sprite): blast_sprite.visible = false)
		
	# Auto-destrucción al terminar el humo (1.1s)
	if is_inside_tree():
		var timer := get_tree().create_timer(1.1)
		timer.timeout.connect(func(): if is_instance_valid(self): queue_free())
	else:
		ready.connect(func():
			var timer := get_tree().create_timer(1.1)
			timer.timeout.connect(func(): if is_instance_valid(self): queue_free())
		)

static func create_explosion(parent: Node, pos: Vector2, p_scale: float = 1.0, play_sfx: bool = false) -> ExplosionEffect:
	if not parent or not is_instance_valid(parent):
		return null
	var eff: ExplosionEffect = SCENE.instantiate()
	eff.top_level = true
	eff.global_position = pos
	if eff.has_method("reset_physics_interpolation"):
		eff.reset_physics_interpolation()
	parent.add_child(eff)
	eff.play_explosion(pos, p_scale, play_sfx)
	return eff
