extends RefCounted
class_name LightTail

## Estela barata para los proyectiles en modo rendimiento: un solo sprite con un degradado
## compartido, en vez de una Line2D que se recalcula en cada frame.

const LENGTH: float = 92.0
const WIDTH: float = 20.0

static var _texture: ImageTexture = null

static func create(projectile: Node2D, color: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "LightTail"
	s.texture = _get_texture()
	s.centered = false
	s.offset = Vector2(-64.0, -8.0) # el extremo brillante queda en el centro del proyectil
	s.scale = Vector2(LENGTH / 64.0, WIDTH / 16.0)
	s.modulate = color
	s.z_index = 2
	s.z_as_relative = false
	projectile.add_child(s)
	return s

## Cometa blanco: ancho y opaco a la derecha, fino y transparente a la izquierda
static func _get_texture() -> ImageTexture:
	if not _texture:
		var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
		for x in range(64):
			var t: float = (float(x) + 0.5) / 64.0
			var half: float = maxf(0.6, 7.5 * t)
			for y in range(16):
				var edge: float = clampf(half - absf(float(y) - 7.5) + 0.5, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, edge * t * t))
		_texture = ImageTexture.create_from_image(img)
	return _texture
