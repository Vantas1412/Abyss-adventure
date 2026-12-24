extends SubViewport
class_name BakedFloor

## Suelo "horneado" para el modo rendimiento: pinta el suelo detallado una sola vez en una
## textura. Después cada frame dibuja un único rectángulo en vez de miles de triángulos
## superpuestos, así que se ve igual que en modo normal y cuesta mucho menos.

const PIXELS_PER_UNIT: float = 1.5 # la cámara usa zoom 1.38
const MAX_SIDE: float = 2048.0

var area: Rect2 = Rect2()
var is_ready_to_draw: bool = false

## painter recibe el CanvasItem donde pintar, en coordenadas locales de host.
static func create(host: CanvasItem, p_area: Rect2, painter: Callable, on_ready: Callable) -> BakedFloor:
	var b := BakedFloor.new()
	b.name = "BakedFloor"
	b.area = p_area
	var k: float = minf(PIXELS_PER_UNIT, MAX_SIDE / maxf(p_area.size.x, p_area.size.y))
	b.size = Vector2i((p_area.size * k).ceil())
	b.disable_3d = true
	b.transparent_bg = true
	b.gui_disable_input = true
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	b.render_target_update_mode = SubViewport.UPDATE_ONCE
	var canvas := Node2D.new()
	canvas.scale = Vector2(b.size) / p_area.size
	canvas.position = -p_area.position * canvas.scale
	canvas.draw.connect(func(): painter.call(canvas))
	b.add_child(canvas)
	host.add_child(b)
	b._wait_render(canvas, on_ready)
	return b

func _wait_render(canvas: Node2D, on_ready: Callable) -> void:
	for i in range(3):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	canvas.queue_free() # la imagen ya quedó en la textura
	is_ready_to_draw = true
	if on_ready.is_valid():
		on_ready.call()

func draw_on(host: CanvasItem) -> void:
	host.draw_texture_rect(get_texture(), area, false)
