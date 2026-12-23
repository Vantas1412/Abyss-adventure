extends Control
class_name BazaarSunburst

## Rayos de luz giratorios para la apertura de packs del Bazar.
## Es una sola textura que rota: no se redibuja en cada frame.

const RAYS_TEXTURE: Texture2D = preload("res://sprites/ui/packs/rayos.png")
const RAYS_SIZE: float = 1500.0

var _rays: TextureRect = null
var _rot_speed: float = 0.55

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays = TextureRect.new()
	_rays.texture = RAYS_TEXTURE
	_rays.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.size = Vector2.ONE * RAYS_SIZE
	_rays.pivot_offset = _rays.size * 0.5
	add_child(_rays)
	resized.connect(_center_rays)
	_center_rays()
	set_process(false)

func _center_rays() -> void:
	_rays.position = size * 0.5 - _rays.size * 0.5

func start_rays(col: Color = Color(1.0, 0.85, 0.35, 0.30), speed: float = 0.55) -> void:
	_rays.modulate = col
	_rot_speed = speed
	visible = true
	set_process(true)

func set_flare(speed: float, alpha: float) -> void:
	_rot_speed = speed
	_rays.modulate.a = alpha

func stop_rays() -> void:
	visible = false
	set_process(false)

func _process(delta: float) -> void:
	_rays.rotation = fmod(_rays.rotation + _rot_speed * delta, TAU)
