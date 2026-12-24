extends Control
class_name ModularStatBar

## Barra de vida / escudo del jugador, dibujada con los sprites de res://sprites/ui/barras/.
## Una sola fila: el ancho de cada celda se adapta a la vida máxima para que la barra nunca
## ocupe media pantalla.
## Movimiento (solo visual): el corazón late y se acelera con poca vida, un brillo recorre las celdas,
## al recibir daño la barra tiembla y las celdas se rompen en pedazos, y al curarse vuelven a crecer.
## En modo rendimiento solo se anima cuando cambia el valor o la vida está baja.

enum BarType {
	HEALTH,
	SHIELD
}

@export var bar_type: BarType = BarType.HEALTH

var current_value: int = 3
var max_value: int = 3

const TEX_FRAME: Texture2D = preload("res://sprites/ui/barras/marco.png")
const TEX_CELL_EMPTY: Texture2D = preload("res://sprites/ui/barras/celda_vacia.png")
const TEX_CELL_GREEN: Texture2D = preload("res://sprites/ui/barras/celda_verde.png")
const TEX_CELL_YELLOW: Texture2D = preload("res://sprites/ui/barras/celda_amarilla.png")
const TEX_CELL_RED: Texture2D = preload("res://sprites/ui/barras/celda_roja.png")
const TEX_CELL_BLUE: Texture2D = preload("res://sprites/ui/barras/celda_azul.png")
const TEX_CELL_FLASH: Texture2D = preload("res://sprites/ui/barras/celda_blanca.png")
const TEX_HEART_GREEN: Texture2D = preload("res://sprites/ui/barras/corazon_verde.png")
const TEX_HEART_YELLOW: Texture2D = preload("res://sprites/ui/barras/corazon_amarillo.png")
const TEX_HEART_RED: Texture2D = preload("res://sprites/ui/barras/corazon_rojo.png")
const TEX_SHIELD: Texture2D = preload("res://sprites/ui/barras/escudo.png")

const ICON_SIZE: Vector2 = Vector2(62.0, 60.0)
const FRAME_H: float = 42.0
const CELL_H: float = 26.0
const CELLS_X: float = 60.0          # inicio de las celdas (a la derecha del icono)
const CELL_OVERLAP: float = 5.0      # las celdas son inclinadas: se encajan entre sí
const MAX_CELLS_WIDTH: float = 270.0
const MAX_CELL_WIDTH: float = 58.0
const MAX_SEPARATE_CELLS: int = 14   # con más vida se dibuja un relleno continuo
const NUMBER_FONT_SIZE: int = 26
const FLASH_TIME: float = 0.45
const FILL_TIME: float = 0.35
const SHAKE_TIME: float = 0.35
const SHINE_PERIOD: float = 3.6
const SHINE_TIME: float = 0.9
const SHARD_GRAVITY: float = 620.0

var _boxes: Dictionary = {}
var _flash_from: int = 0             # valor anterior al daño (celdas que destellan)
var _flash_left: float = 0.0
var _time: float = 0.0
var _fill_from: int = 0              # primera celda recién ganada (crece al aparecer)
var _fill_left: float = 0.0
var _shake_left: float = 0.0
var _shards: Array[Dictionary] = []  # pedazos de las celdas perdidas
var _beat_phase: float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_update_dimensions()
	queue_redraw()

func setup(p_type: BarType) -> void:
	bar_type = p_type
	_update_dimensions()
	queue_redraw()

func set_values(current: int, max_val: int) -> void:
	var new_value: int = maxi(0, current)
	var new_max: int = maxi(0, max_val)
	if new_value == current_value and new_max == max_value:
		if bar_type == BarType.SHIELD:
			visible = current_value > 0
		return
	var had_values: bool = max_value > 0 and is_inside_tree()
	if had_values and new_value < current_value:
		_flash_from = current_value
		_flash_left = FLASH_TIME
		_shake_left = SHAKE_TIME
		_spawn_shards(new_value, current_value)
	elif new_value > current_value:
		_fill_from = current_value
		_fill_left = FILL_TIME
	current_value = new_value
	max_value = new_max
	visible = bar_type == BarType.HEALTH or current_value > 0

	_update_dimensions()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_beat_phase += delta * (2.1 if _is_low() else 0.85)
	_flash_left = maxf(0.0, _flash_left - delta)
	_fill_left = maxf(0.0, _fill_left - delta)
	_shake_left = maxf(0.0, _shake_left - delta)
	for i in range(_shards.size() - 1, -1, -1):
		var sh: Dictionary = _shards[i]
		sh["life"] -= delta
		if sh["life"] <= 0.0:
			_shards.remove_at(i)
			continue
		sh["vel"].y += SHARD_GRAVITY * delta
		sh["pos"] += sh["vel"] * delta
		sh["rot"] += sh["spin"] * delta
	if GameSettings.is_performance_mode() and _flash_left <= 0.0 and _fill_left <= 0.0 and _shards.is_empty() and not _is_low():
		return
	queue_redraw()

func _spawn_shards(from_cell: int, to_cell: int) -> void:
	if _cell_count() > MAX_SEPARATE_CELLS:
		return
	var step: float = _cell_width(_cell_count()) - CELL_OVERLAP
	var color: Color = Color("37b1ff") if bar_type == BarType.SHIELD else Color("ff4a55")
	for cell in range(from_cell, mini(to_cell, from_cell + 4)):
		for i in range(3 if GameSettings.is_performance_mode() else 6):
			_shards.append({
				"pos": Vector2(CELLS_X + (float(cell) + randf_range(0.15, 0.95)) * step, ICON_SIZE.y * 0.5 + randf_range(-9.0, 9.0)),
				"vel": Vector2(randf_range(-90.0, 130.0), randf_range(-210.0, -60.0)),
				"rot": randf() * TAU,
				"spin": randf_range(-12.0, 12.0),
				"size": randf_range(4.0, 8.5),
				"life": randf_range(0.45, 0.75),
				"color": color.lightened(randf_range(0.0, 0.5))
			})

## Vida baja: menos de la mitad y todavía con vida.
func _is_low() -> bool:
	return bar_type == BarType.HEALTH and current_value > 0 and max_value > 1 and current_value * 2 < max_value

func _cell_count() -> int:
	return max_value if bar_type == BarType.HEALTH else current_value

func _cell_width(count: int) -> float:
	return clampf(floorf(MAX_CELLS_WIDTH / float(maxi(1, count))), 20.0, MAX_CELL_WIDTH)

func _cells_width() -> float:
	var count: int = _cell_count()
	if count <= 0:
		return 0.0
	if count > MAX_SEPARATE_CELLS:
		return MAX_CELLS_WIDTH
	return float(count) * (_cell_width(count) - CELL_OVERLAP) + CELL_OVERLAP

func _number_text() -> String:
	return "%d/%d" % [current_value, max_value] if bar_type == BarType.HEALTH else str(current_value)

func _calc_dimensions() -> Vector2:
	if _cell_count() <= 0:
		return Vector2.ZERO
	return Vector2(CELLS_X + _cells_width() + 90.0, ICON_SIZE.y)

func _update_dimensions() -> void:
	custom_minimum_size = _calc_dimensions()

func _get_minimum_size() -> Vector2:
	return _calc_dimensions()

func _box(tex: Texture2D, margin: float) -> StyleBoxTexture:
	if not _boxes.has(tex):
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = margin
		sb.texture_margin_right = margin
		_boxes[tex] = sb
	return _boxes[tex]

func _draw_cell(tex: Texture2D, x: float, y: float, w: float, grow: float = 1.0) -> void:
	var rect := Rect2(x, y, w, CELL_H)
	if grow != 1.0:
		var sz: Vector2 = Vector2(maxf(20.0, w * grow), CELL_H * grow)
		rect = Rect2(rect.get_center() - sz * 0.5, sz)
	draw_style_box(_box(tex, 10.0), rect)

## Franja de luz que cruza las celdas llenas de izquierda a derecha.
func _draw_shine(y: float, filled_w: float) -> void:
	var t: float = fmod(_time, SHINE_PERIOD) / SHINE_TIME
	if t >= 1.0 or filled_w < 24.0:
		return
	var x: float = CELLS_X + t * (filled_w + 30.0) - 15.0
	for band in [[16.0, 0.22], [7.0, 0.40]]:
		var half: float = band[0]
		var pts := PackedVector2Array()
		# inclinada igual que las celdas y recortada al tramo lleno
		for corner in [Vector2(x - half + 4.0, y + 2.0), Vector2(x + half + 4.0, y + 2.0), Vector2(x + half - 4.0, y + CELL_H - 2.0), Vector2(x - half - 4.0, y + CELL_H - 2.0)]:
			pts.append(Vector2(clampf(corner.x, CELLS_X + 4.0, CELLS_X + filled_w - 4.0), corner.y))
		if pts[1].x - pts[0].x > 1.0 and pts[2].x - pts[3].x > 1.0:
			draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, band[1] * sin(t * PI)))

func _draw() -> void:
	var count: int = _cell_count()
	if count <= 0:
		return

	var ratio: float = clampf(float(current_value) / float(maxi(1, max_value)), 0.0, 1.0)
	var low: bool = _is_low()
	var fill_tex: Texture2D = TEX_CELL_BLUE
	var icon_tex: Texture2D = TEX_SHIELD
	if bar_type == BarType.HEALTH:
		if low or current_value == 0:
			fill_tex = TEX_CELL_RED
			icon_tex = TEX_HEART_RED
		elif ratio < 0.75 and max_value > 1:
			fill_tex = TEX_CELL_YELLOW
			icon_tex = TEX_HEART_YELLOW
		else:
			fill_tex = TEX_CELL_GREEN
			icon_tex = TEX_HEART_GREEN

	# Temblor por daño: se mueve todo el dibujo, no el nodo
	var shake := Vector2.ZERO
	if _shake_left > 0.0:
		var k: float = _shake_left / SHAKE_TIME
		shake = Vector2(sin(_time * 70.0) * 7.0, cos(_time * 57.0) * 3.0) * k
	draw_set_transform(shake)

	# 1. Marco
	var cells_w: float = _cells_width()
	var frame_y: float = (ICON_SIZE.y - FRAME_H) * 0.5
	draw_style_box(_box(TEX_FRAME, 18.0), Rect2(26.0, frame_y, CELLS_X - 26.0 + cells_w + 13.0, FRAME_H))

	# 2. Celdas
	var cell_y: float = frame_y + (FRAME_H - CELL_H) * 0.5
	if count > MAX_SEPARATE_CELLS:
		_draw_cell(TEX_CELL_EMPTY, CELLS_X, cell_y, cells_w)
		if _flash_left > 0.0:
			_box(TEX_CELL_FLASH, 10.0).modulate_color.a = _flash_left / FLASH_TIME
			_draw_cell(TEX_CELL_FLASH, CELLS_X, cell_y, maxf(24.0, cells_w * minf(1.0, float(_flash_from) / float(max_value))))
		if current_value > 0:
			_draw_cell(fill_tex, CELLS_X, cell_y, maxf(24.0, cells_w * ratio))
			_draw_shine(cell_y, cells_w * ratio)
	else:
		var cw: float = _cell_width(count)
		for i in range(count):
			var x: float = CELLS_X + float(i) * (cw - CELL_OVERLAP)
			var grow: float = 1.0
			if _fill_left > 0.0 and i >= _fill_from and i < current_value:
				_draw_cell(TEX_CELL_EMPTY, x, cell_y, cw)
				var g: float = 1.0 - _fill_left / FILL_TIME
				grow = g * (1.0 + 0.9 * sin(g * PI) * (1.0 - g)) # crece y se pasa un poco
			_draw_cell(fill_tex if i < current_value else TEX_CELL_EMPTY, x, cell_y, cw, grow)
			if _flash_left > 0.0 and i >= current_value and i < _flash_from:
				_box(TEX_CELL_FLASH, 10.0).modulate_color.a = _flash_left / FLASH_TIME
				_draw_cell(TEX_CELL_FLASH, x, cell_y, cw)
		if current_value > 0:
			_draw_shine(cell_y, float(current_value) * (cw - CELL_OVERLAP) + CELL_OVERLAP)

	# 3. Icono: latido doble, más rápido y fuerte con poca vida; salta al ganar o perder
	var b: float = fmod(_beat_phase, 1.0)
	var pulse: float = maxf(0.0, 1.0 - absf(b - 0.10) / 0.10) + 0.6 * maxf(0.0, 1.0 - absf(b - 0.34) / 0.10)
	var beat: float = 1.0 + pulse * (0.13 if low else 0.055)
	if bar_type == BarType.SHIELD:
		beat = 1.0 + 0.03 * sin(_time * 2.2)
	beat += 0.22 * sin(_fill_left / FILL_TIME * PI) if _fill_left > 0.0 else 0.0
	beat -= 0.16 * (_shake_left / SHAKE_TIME)
	var icon_size: Vector2 = ICON_SIZE * beat
	draw_texture_rect(icon_tex, Rect2(ICON_SIZE * 0.5 - icon_size * 0.5, icon_size), false)

	# 4. Número
	var font: Font = get_theme_default_font()
	var pos := Vector2(CELLS_X + cells_w + 22.0, ICON_SIZE.y * 0.5 + float(NUMBER_FONT_SIZE) * 0.36)
	var num_scale: float = 1.0 + 0.35 * maxf(_flash_left / FLASH_TIME, _fill_left / FILL_TIME)
	var num_color: Color = Color.WHITE.lerp(Color(1.0, 0.35, 0.4), _flash_left / FLASH_TIME).lerp(Color(0.5, 1.0, 0.55), _fill_left / FILL_TIME)
	draw_set_transform(shake + pos, 0.0, Vector2.ONE * num_scale)
	pos = Vector2.ZERO
	draw_string_outline(font, pos, _number_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT_SIZE, 8, Color(0.04, 0.05, 0.09))
	draw_string(font, pos, _number_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT_SIZE, num_color)

	# 5. Pedazos de las celdas perdidas
	for sh in _shards:
		draw_set_transform(sh["pos"], sh["rot"])
		var r: float = sh["size"]
		var c: Color = sh["color"]
		c.a = clampf(float(sh["life"]) / 0.3, 0.0, 1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-r, -r * 0.5), Vector2(r * 0.8, -r * 0.7), Vector2(r * 0.3, r * 0.8)]), c)
	draw_set_transform(Vector2.ZERO)
