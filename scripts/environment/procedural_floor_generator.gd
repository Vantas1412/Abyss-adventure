class_name ProceduralFloorGenerator
extends RefCounted

const TILE_SIZE: float = 40.0
const COLOR_CEMENT_BASE: Color = Color("52585c") # Roca oscurecida sin outline (anteriormente #6d7478)

# Colores de terreno / bioma para el pasto (cambian cada 6 niveles o tras las salas de descanso)
const COLOR_GRASS_DEFAULT: Color = Color("1e7f4e") # Verde por defecto (Niveles 1-6)
const COLOR_GRASS_BLUE: Color = Color("206e86")    # Azul pastoso (Niveles 7-12)
const COLOR_GRASS_AUTUMN: Color = Color("8c3329")  # Rojo otoño (Niveles 13-18)
const COLOR_GRASS_CHERRY: Color = Color("8c325e")  # Rosa cerezo (Niveles 19-24)
const COLOR_GRASS: Color = COLOR_GRASS_DEFAULT       # Retrocompatibilidad

const GRASS_THEMES: Array[Color] = [
	COLOR_GRASS_DEFAULT,
	COLOR_GRASS_BLUE,
	COLOR_GRASS_AUTUMN,
	COLOR_GRASS_CHERRY,
]

# Sprites de tiles de pasto y roca para modo rendimiento (escalados a 100x100px en pantalla)
const PERF_TILE_SIZE: float = 100.0
const TEX_PERF_GRASS_1: Texture2D = preload("res://sprites/environment/grass/grass.jpg")
const TEX_PERF_GRASS_2: Texture2D = preload("res://sprites/environment/grass/grass2.jpg")
const TEX_PERF_ROCK_1: Texture2D = preload("res://sprites/environment/grass/rock1.jpg")
const TEX_PERF_ROCK_2: Texture2D = preload("res://sprites/environment/grass/rock2.jpg")
const TEX_PERF_ROCK_3: Texture2D = preload("res://sprites/environment/grass/rock3.jpg")

const PERF_GRASS_TEXTURES: Array[Texture2D] = [TEX_PERF_GRASS_1, TEX_PERF_GRASS_2]
const PERF_ROCK_TEXTURES: Array[Texture2D] = [TEX_PERF_ROCK_1, TEX_PERF_ROCK_2, TEX_PERF_ROCK_3]

# Tiles de pasto filtrados para alfombras en modo rendimiento (tono elegante, desaturado y oscurecido)
const TEX_PERF_RED_GRASS_1: Texture2D = preload("res://sprites/environment/grass/grass_red.png")
const TEX_PERF_RED_GRASS_2: Texture2D = preload("res://sprites/environment/grass/grass2_red.png")
const PERF_RED_GRASS_TEXTURES: Array[Texture2D] = [TEX_PERF_RED_GRASS_1, TEX_PERF_RED_GRASS_2]

const TEX_PERF_BLUE_GRASS_1: Texture2D = preload("res://sprites/environment/grass/grass_blue.png")
const TEX_PERF_BLUE_GRASS_2: Texture2D = preload("res://sprites/environment/grass/grass2_blue.png")
const PERF_BLUE_GRASS_TEXTURES: Array[Texture2D] = [TEX_PERF_BLUE_GRASS_1, TEX_PERF_BLUE_GRASS_2]

## Acumula polígonos de color y los dibuja como una sola lista de triángulos.
## El orden en que se agregan es el orden en que se pintan.
class FloorMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func add_polygon(poly: PackedVector2Array, color: Color) -> void:
		var poly_colors := PackedColorArray()
		poly_colors.resize(poly.size())
		poly_colors.fill(color)
		add_polygon_colors(poly, poly_colors)

	func add_polygon_colors(poly: PackedVector2Array, poly_colors: PackedColorArray) -> void:
		if poly.size() < 3:
			return
		var base: int = points.size()
		var tris := PackedInt32Array([0, 1, 2]) if poly.size() == 3 else Geometry2D.triangulate_polygon(poly)
		for t in tris:
			indices.append(base + t)
		points.append_array(poly)
		colors.append_array(poly_colors)

	func add_rect(rect: Rect2, color: Color) -> void:
		add_polygon(PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		]), color)

	func draw(canvas: CanvasItem) -> void:
		if not indices.is_empty():
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors)

static func get_grass_color_for_level(level_num: int) -> Color:
	if level_num <= 0:
		return COLOR_GRASS_DEFAULT
	var tier: int = int(floor(float(level_num - 1) / 6.0))
	return GRASS_THEMES[tier % GRASS_THEMES.size()]

static func get_grass_theme_name(level_num: int) -> String:
	var tier: int = int(floor(float(maxi(1, level_num) - 1) / 6.0)) % GRASS_THEMES.size()
	match tier:
		0: return "Verde por defecto"
		1: return "Azul pastoso"
		2: return "Rojo otoño"
		3: return "Rosa cerezo"
		_: return "Verde por defecto"

const CORNER_RADIUS: float = 12.0
const BOTTOM_OUTLINE_HEIGHT: float = 4.0
const COLOR_BOTTOM_OUTLINE: Color = Color("23272a") # Outline inferior oscuro para dar volumen a la roca

# Constantes de Oclusión Ambiental perimetral
const AO_MAX_DISTANCE: float = 80.0 # Rango de 2 tiles (2 * 40px)
const AO_MAX_DARKEN: float = 0.40   # 40% más oscuro en contacto directo con las paredes (sombra de contacto más visible)

# Constantes de piedras de transición sobre tiles de pasto
const GRASS_ROCK_MIN_SIZE: float = 10.0
const GRASS_ROCK_MAX_SIZE: float = 20.0

# Constantes de suelo para el Lobby y Sala de Descanso
const COLOR_CARPET_BASE: Color = Color("5c1421")      # Rojo vino profundo y elegante para el tapete del lobby
const COLOR_CARPET_BLUE: Color = Color("184275")      # Azul real profundo y elegante para el tapete de la sala de descanso
const COLOR_DARK_ROCK_BASE: Color = Color("23272b")   # Roca oscura para el suelo del lobby y descanso
const COLOR_DARK_ROCK_PEBBLE: Color = Color("3e444b") # Guijarros sobre la roca oscura
const COLOR_LOBBY_OUTLINE: Color = Color("141619")     # Outline inferior para roca oscura del lobby

static func _build_rounded_tile_poly(rect: Rect2, tl: bool, tr: bool, br: bool, bl: bool, radius: float = 12.0, steps: int = 4) -> PackedVector2Array:
	var poly := PackedVector2Array()
	var rx: float = rect.position.x
	var ry: float = rect.position.y
	var rw: float = rect.size.x
	var rh: float = rect.size.y
	var r: float = minf(radius, minf(rw, rh) * 0.5)
	if steps < 1:
		steps = 1
		
	if r <= 0.2:
		return PackedVector2Array([
			Vector2(rx, ry),
			Vector2(rx + rw, ry),
			Vector2(rx + rw, ry + rh),
			Vector2(rx, ry + rh)
		])
	
	# 1. Borde Superior (de izquierda a derecha)
	if tl:
		poly.append(Vector2(rx + r, ry))
	else:
		poly.append(Vector2(rx, ry))
		
	if tr:
		poly.append(Vector2(rx + rw - r, ry))
		var c := Vector2(rx + rw - r, ry + r)
		for i in range(1, steps + 1):
			var a: float = -PI * 0.5 + (PI * 0.5) * (float(i) / float(steps))
			poly.append(c + Vector2(cos(a), sin(a)) * r)
	else:
		poly.append(Vector2(rx + rw, ry))
		
	# 2. Borde Derecho (de arriba a abajo)
	if br:
		poly.append(Vector2(rx + rw, ry + rh - r))
		var c := Vector2(rx + rw - r, ry + rh - r)
		for i in range(1, steps + 1):
			var a: float = 0.0 + (PI * 0.5) * (float(i) / float(steps))
			poly.append(c + Vector2(cos(a), sin(a)) * r)
	else:
		poly.append(Vector2(rx + rw, ry + rh))
		
	# 3. Borde Inferior (de derecha a izquierda)
	if bl:
		poly.append(Vector2(rx + r, ry + rh))
		var c := Vector2(rx + r, ry + rh - r)
		for i in range(1, steps + 1):
			var a: float = PI * 0.5 + (PI * 0.5) * (float(i) / float(steps))
			poly.append(c + Vector2(cos(a), sin(a)) * r)
	else:
		poly.append(Vector2(rx, ry + rh))
		
	# 4. Borde Izquierdo (de abajo hacia arriba)
	if tl:
		poly.append(Vector2(rx, ry + r))
		var c := Vector2(rx + r, ry + r)
		for i in range(1, steps):
			var a: float = PI + (PI * 0.5) * (float(i) / float(steps))
			poly.append(c + Vector2(cos(a), sin(a)) * r)
			
	return poly

static func _build_rock_outline_poly(rect: Rect2, rock_poly: PackedVector2Array) -> Array[PackedVector2Array]:
	var h: float = clampf(rect.size.y * 0.28, 1.2, 3.5)
	var strip := PackedVector2Array([
		Vector2(rect.position.x - 1.0, rect.end.y - h),
		Vector2(rect.end.x + 1.0, rect.end.y - h),
		Vector2(rect.end.x + 1.0, rect.end.y + 1.0),
		Vector2(rect.position.x - 1.0, rect.end.y + 1.0)
	])
	return Geometry2D.intersect_polygons(strip, rock_poly)

static func _get_dist_to_walls(pt: Vector2, polygon: PackedVector2Array, bounds: Rect2) -> float:
	var min_d: float = 999999.0
	if not polygon.is_empty():
		var count: int = polygon.size()
		for i in range(count):
			var p1 = polygon[i]
			var p2 = polygon[(i + 1) % count]
			var closest = Geometry2D.get_closest_point_to_segment(pt, p1, p2)
			var d = pt.distance_to(closest)
			if d < min_d:
				min_d = d
	else:
		var d_left = pt.x - bounds.position.x
		var d_right = bounds.end.x - pt.x
		var d_top = pt.y - bounds.position.y
		var d_bottom = bounds.end.y - pt.y
		min_d = minf(minf(d_left, d_right), minf(d_top, d_bottom))
	return maxf(0.0, min_d)

static func _calculate_ao_alpha(dist: float, max_dist: float = AO_MAX_DISTANCE, max_darken: float = AO_MAX_DARKEN) -> float:
	if dist >= max_dist:
		return 0.0
	var t: float = clampf(1.0 - (dist / max_dist), 0.0, 1.0)
	# Curva de interpolación suave (smoothstep):
	# dist = 0  -> 0.40 (40% más oscuro en contacto directo)
	# dist = 40 -> 0.20 (20% más oscuro en el tile aledaño)
	# dist = 80 -> 0.00 (0% sin quiebres ni líneas cuadradas)
	return max_darken * (t * t * (3.0 - 2.0 * t))

static func _generate_smooth_ao_polys(grid_map: Dictionary, polygon: PackedVector2Array, bounds: Rect2) -> Array[Dictionary]:
	var ao_polys: Array[Dictionary] = []
	var half_size: float = TILE_SIZE * 0.5 # 20.0px para muestreo de alta fidelidad continua
	var alpha_cache: Dictionary = {}
	
	# Pre-extracción de segmentos de pared para acelerar la distancia euclidiana
	var poly_count: int = polygon.size()
	var seg_p1: Array[Vector2] = []
	var seg_p2: Array[Vector2] = []
	if poly_count > 0:
		for i in range(poly_count):
			seg_p1.append(polygon[i])
			seg_p2.append(polygon[(i + 1) % poly_count])
	
	for coord in grid_map.keys():
		var info: Dictionary = grid_map[coord]
		var rect: Rect2 = info["rect"]
		
		# Optimización de descarte rápido: si el centro del tile está a más de (AO_MAX_DISTANCE + 35px),
		# ninguna esquina del tile puede estar a menos de AO_MAX_DISTANCE (80px).
		if _get_dist_to_walls(rect.get_center(), polygon, bounds) > (AO_MAX_DISTANCE + 35.0):
			continue
			
		# Comprobar si el tile completo está dentro del polígono para evitar intersecciones innecesarias
		var fully_inside: bool = true
		if poly_count > 0:
			var c0: Vector2 = rect.position
			var c1 := Vector2(rect.end.x, rect.position.y)
			var c2: Vector2 = rect.end
			var c3 := Vector2(rect.position.x, rect.end.y)
			fully_inside = (
				Geometry2D.is_point_in_polygon(c0, polygon) and
				Geometry2D.is_point_in_polygon(c1, polygon) and
				Geometry2D.is_point_in_polygon(c2, polygon) and
				Geometry2D.is_point_in_polygon(c3, polygon)
			)
			
		# Celda de AO directa del tile (40x40 con interpolación Gouraud de hardware: -75% polígonos con igual suavidad)
		var tile_poly := PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		])
		
		var sub_shapes: Array[PackedVector2Array] = []
		if fully_inside or poly_count == 0:
			sub_shapes = [tile_poly]
		else:
			sub_shapes = Geometry2D.intersect_polygons(tile_poly, polygon)
			
		for shape in sub_shapes:
			if shape.size() < 3:
				continue
			var has_ao: bool = false
			var ao_colors := PackedColorArray()
			for pt in shape:
				var key := Vector2i(int(round(pt.x)), int(round(pt.y)))
				var a: float
				if alpha_cache.has(key):
					a = float(alpha_cache[key])
				else:
					var min_d: float = 999999.0
					if poly_count > 0:
						for i in range(poly_count):
							var closest = Geometry2D.get_closest_point_to_segment(pt, seg_p1[i], seg_p2[i])
							var d = pt.distance_to(closest)
							if d < min_d:
								min_d = d
					else:
						var d_left = pt.x - bounds.position.x
						var d_right = bounds.end.x - pt.x
						var d_top = pt.y - bounds.position.y
						var d_bottom = bounds.end.y - pt.y
						min_d = minf(minf(d_left, d_right), minf(d_top, d_bottom))
						
					a = _calculate_ao_alpha(maxf(0.0, min_d))
					alpha_cache[key] = a
					
				if a > 0.001:
					has_ao = true
				ao_colors.append(Color(0.0, 0.0, 0.0, a))
				
			if has_ao:
				ao_polys.append({
					"poly": shape,
					"colors": ao_colors
				})
						
	return ao_polys

static func _generate_perf_floor_data(polygon: PackedVector2Array, bounds: Rect2, seed_val: int) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.003
	
	var min_x: float = floor(bounds.position.x / PERF_TILE_SIZE) * PERF_TILE_SIZE
	var max_x: float = ceil(bounds.end.x / PERF_TILE_SIZE) * PERF_TILE_SIZE
	var min_y: float = floor(bounds.position.y / PERF_TILE_SIZE) * PERF_TILE_SIZE
	var max_y: float = ceil(bounds.end.y / PERF_TILE_SIZE) * PERF_TILE_SIZE
	
	var cols: int = int(round((max_x - min_x) / PERF_TILE_SIZE))
	var rows: int = int(round((max_y - min_y) / PERF_TILE_SIZE))
	
	var tiles_by_texture: Dictionary = {
		TEX_PERF_GRASS_1: [],
		TEX_PERF_GRASS_2: [],
		TEX_PERF_ROCK_1: [],
		TEX_PERF_ROCK_2: [],
		TEX_PERF_ROCK_3: []
	}
	var border_tiles: Array[Dictionary] = []
	
	for gx in range(cols):
		for gy in range(rows):
			var rx: float = min_x + float(gx) * PERF_TILE_SIZE
			var ry: float = min_y + float(gy) * PERF_TILE_SIZE
			var rect := Rect2(rx, ry, PERF_TILE_SIZE, PERF_TILE_SIZE)
			var center: Vector2 = rect.get_center()
			
			var c0 := rect.position
			var c1 := Vector2(rect.end.x, rect.position.y)
			var c2 := rect.end
			var c3 := Vector2(rect.position.x, rect.end.y)
			
			var in0 := true
			var in1 := true
			var in2 := true
			var in3 := true
			
			if not polygon.is_empty():
				in0 = Geometry2D.is_point_in_polygon(c0, polygon)
				in1 = Geometry2D.is_point_in_polygon(c1, polygon)
				in2 = Geometry2D.is_point_in_polygon(c2, polygon)
				in3 = Geometry2D.is_point_in_polygon(c3, polygon)
				
				# Si ninguno de los 4 vértices ni el centro está dentro, descartar
				if not in0 and not in1 and not in2 and not in3 and not Geometry2D.is_point_in_polygon(center, polygon):
					continue
					
			# Ruido para agrupar baldosas en manchas orgánicas de pasto y roca
			var n: float = noise.get_noise_2d(center.x, center.y)
			var is_grass: bool = (n > -0.05) # ~60% pasto, ~40% roca
			
			var tile_hash: int = ((gx * 374761393) ^ (gy * 668265263) ^ (seed_val * 104729)) & 0x7FFFFFFF
			var chosen_tex: Texture2D
			if is_grass:
				var g_idx: int = (tile_hash >> 3) % PERF_GRASS_TEXTURES.size()
				chosen_tex = PERF_GRASS_TEXTURES[g_idx]
			else:
				var r_idx: int = (tile_hash >> 3) % PERF_ROCK_TEXTURES.size()
				chosen_tex = PERF_ROCK_TEXTURES[r_idx]
				
			if in0 and in1 and in2 and in3:
				# Totalmente dentro de la sala: dibujar como rectángulo completo sin recortar
				tiles_by_texture[chosen_tex].append(rect)
			else:
				# Baldosa en el borde de las paredes: recortar con el polígono para que no sobresalga de la pared
				var tile_poly := PackedVector2Array([c0, c1, c2, c3])
				var cuts: Array[PackedVector2Array] = Geometry2D.intersect_polygons(tile_poly, polygon)
				for cut in cuts:
					if cut.size() >= 3:
						var uvs := PackedVector2Array()
						for pt in cut:
							uvs.append((pt - rect.position) / rect.size)
						border_tiles.append({
							"poly": cut,
							"uvs": uvs,
							"texture": chosen_tex
						})
						
	return {
		"is_perf_mode": true,
		"tiles_by_texture": tiles_by_texture,
		"border_tiles": border_tiles,
		"tiles": [],
		"bottom_outlines": [],
		"rocks": [],
		"seams": [],
		"ao_polys": []
	}

static func generate_floor_data(polygon: PackedVector2Array, bounds: Rect2, seed_val: int = 1337, p_grass_color: Color = Color(0, 0, 0, 0), level_num: int = 1, tuft_spawn_chance: float = 0.0) -> Dictionary:
	var active_grass_col: Color = p_grass_color
	if active_grass_col == Color(0, 0, 0, 0) or active_grass_col == Color() or active_grass_col.a <= 0.0:
		active_grass_col = get_grass_color_for_level(level_num)
		
	# Modo Rendimiento: construcción exclusiva de tiles de 100x100px (grass y rock) en forma de manchas
	if GameSettings and GameSettings.is_performance_mode():
		return _generate_perf_floor_data(polygon, bounds, seed_val)
		
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.0035 # Manchas orgánicas amplias para sectores bien definidos de pasto y cemento
	
	var min_x: float = floor(bounds.position.x / TILE_SIZE) * TILE_SIZE
	var max_x: float = ceil(bounds.end.x / TILE_SIZE) * TILE_SIZE
	var min_y: float = floor(bounds.position.y / TILE_SIZE) * TILE_SIZE
	var max_y: float = ceil(bounds.end.y / TILE_SIZE) * TILE_SIZE
	
	var cols: int = int(round((max_x - min_x) / TILE_SIZE))
	var rows: int = int(round((max_y - min_y) / TILE_SIZE))
	
	var grid_map: Dictionary = {}
	
	# Paso 1: Muestreo de manchas (Sectores agrupados con ruido coherente)
	for gx in range(cols):
		for gy in range(rows):
			var rx: float = min_x + float(gx) * TILE_SIZE
			var ry: float = min_y + float(gy) * TILE_SIZE
			var rect := Rect2(rx, ry, TILE_SIZE, TILE_SIZE)
			var center: Vector2 = rect.get_center()
			
			var is_inside: bool = true
			if not polygon.is_empty():
				is_inside = Geometry2D.is_point_in_polygon(center, polygon)
				if not is_inside:
					# Comprobar si al menos una esquina o punto medio está dentro
					for pt in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
						if Geometry2D.is_point_in_polygon(pt, polygon):
							is_inside = true
							break
							
			if is_inside:
				var n: float = noise.get_noise_2d(center.x, center.y)
				# n > 0.0 produce manchas de pasto en sectores orgánicos
				var is_grass: bool = (n > 0.0)
				grid_map[Vector2i(gx, gy)] = {
					"is_grass": is_grass,
					"rect": rect,
					"center": center,
					"gx": gx,
					"gy": gy
				}
				
	# Paso 2: Generar datos de renderizado, colores, bordes, rocas de transición y Oclusión Ambiental suave
	var tiles_data: Array[Dictionary] = []
	var rocks_data: Array[Dictionary] = []
	var bottom_outlines: Array[PackedVector2Array] = []
	var seam_lines: Array[Dictionary] = []
	var ao_polys: Array[Dictionary] = []
	var grass_tufts_data: Array[Dictionary] = []
	
	for coord in grid_map.keys():
		var info: Dictionary = grid_map[coord]
		var rect: Rect2 = info["rect"]
		var center: Vector2 = rect.get_center()
		var is_grass: bool = bool(info["is_grass"])
		var gx: int = int(info["gx"])
		var gy: int = int(info["gy"])
		
		var tl_round: bool = false
		var tr_round: bool = false
		var br_round: bool = false
		var bl_round: bool = false
		var bottom_is_rock: bool = false
		
		if not is_grass:
			var top_is_grass: bool = grid_map.has(coord + Vector2i(0, -1)) and bool(grid_map[coord + Vector2i(0, -1)]["is_grass"])
			var bottom_is_grass: bool = grid_map.has(coord + Vector2i(0, 1)) and bool(grid_map[coord + Vector2i(0, 1)]["is_grass"])
			var left_is_grass: bool = grid_map.has(coord + Vector2i(-1, 0)) and bool(grid_map[coord + Vector2i(-1, 0)]["is_grass"])
			var right_is_grass: bool = grid_map.has(coord + Vector2i(1, 0)) and bool(grid_map[coord + Vector2i(1, 0)]["is_grass"])
			
			bottom_is_rock = grid_map.has(coord + Vector2i(0, 1)) and not bool(grid_map[coord + Vector2i(0, 1)]["is_grass"])
			
			tl_round = top_is_grass and left_is_grass
			tr_round = top_is_grass and right_is_grass
			br_round = bottom_is_grass and right_is_grass
			bl_round = bottom_is_grass and left_is_grass
			
		var has_rounded: bool = (tl_round or tr_round or br_round or bl_round)
		
		var full_rect_poly := PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		])
		
		var tile_poly := PackedVector2Array()
		if has_rounded:
			tile_poly = _build_rounded_tile_poly(rect, tl_round, tr_round, br_round, bl_round, CORNER_RADIUS)
		else:
			tile_poly = full_rect_poly
			
		# Clipping con el polígono del cuarto para respetar los muros
		var clipped_poly := PackedVector2Array()
		var bg_poly := PackedVector2Array()
		
		if not polygon.is_empty():
			var all_inside: bool = true
			for pt in tile_poly:
				if not Geometry2D.is_point_in_polygon(pt, polygon):
					all_inside = false
					break
			if not all_inside:
				var clipped: Array[PackedVector2Array] = Geometry2D.intersect_polygons(tile_poly, polygon)
				if clipped.size() > 0:
					clipped_poly = clipped[0]
				else:
					continue # Fuera de la sala
					
				if has_rounded:
					var bg_clipped: Array[PackedVector2Array] = Geometry2D.intersect_polygons(full_rect_poly, polygon)
					if bg_clipped.size() > 0:
						bg_poly = bg_clipped[0]
			else:
				if has_rounded:
					clipped_poly = tile_poly
		else:
			if has_rounded:
				clipped_poly = tile_poly
					
		# Determinación del color del tile (pasto sólido original y roca con variación sutil)
		var tile_color: Color
		
		if is_grass:
			tile_color = active_grass_col
		else:
			# Cemento/Roca: variación suave de brillo sin outline
			var tile_hash: int = (gx * 73856093) ^ (gy * 19349663) ^ (seed_val * 83492791)
			var rand_val: float = fposmod(float(tile_hash) * 0.0000001192092896, 1.0)
			var brightness_offset: float = (rand_val - 0.5) * 0.05 # Rango suave
			tile_color = COLOR_CEMENT_BASE.lightened(brightness_offset)
			
			# Si la roca tiene esquinas redondeadas, el fondo completo debe ser pasto para no dejar esquinas negras
			if has_rounded and bg_poly.is_empty():
				bg_poly = full_rect_poly
				
		tiles_data.append({
			"rect": rect,
			"clipped_poly": clipped_poly,
			"bg_poly": bg_poly,
			"bg_color": active_grass_col,
			"color": tile_color,
			"is_grass": is_grass,
			"has_rounded_corners": has_rounded
		})
		
		# Generar outline inferior en tiles de roca expuestos en su parte inferior
		if not is_grass and not bottom_is_rock:
			var outline_rect := Rect2(rect.position.x, rect.end.y - BOTTOM_OUTLINE_HEIGHT, rect.size.x, BOTTOM_OUTLINE_HEIGHT)
			var strip_poly := PackedVector2Array([
				outline_rect.position,
				Vector2(outline_rect.end.x, outline_rect.position.y),
				outline_rect.end,
				Vector2(outline_rect.position.x, outline_rect.end.y)
			])
			var target_shape: PackedVector2Array = clipped_poly if not clipped_poly.is_empty() else tile_poly
			var outline_cuts: Array[PackedVector2Array] = Geometry2D.intersect_polygons(strip_poly, target_shape)
			for op in outline_cuts:
				if not op.is_empty():
					bottom_outlines.append(op)
		
		# Paso 3: Rocas de transición sobre tiles de pasto (entre 0 y 1 piedra por tile)
		if is_grass:
			var tile_has_rock: bool = false
			
			var neighbors: Array[Dictionary] = [
				{"dir": Vector2i(-1, 0), "type": "left"},
				{"dir": Vector2i(1, 0), "type": "right"},
				{"dir": Vector2i(0, -1), "type": "top"},
				{"dir": Vector2i(0, 1), "type": "bottom"}
			]
			
			# Recolectar bordes que tocan cemento / roca
			var contact_neighbors: Array[Dictionary] = []
			for n in neighbors:
				var n_dir: Vector2i = n["dir"]
				var n_coord: Vector2i = coord + n_dir
				if grid_map.has(n_coord) and not bool(grid_map[n_coord]["is_grass"]):
					contact_neighbors.append(n)
			
			var tile_rock_hash: int = (gx * 374761393) ^ (gy * 668265263) ^ seed_val
			var r1: float = fposmod(float(tile_rock_hash) * 0.00000013, 1.0)
			var r2: float = fposmod(float(tile_rock_hash) * 0.000017, 1.0)
			var r3: float = fposmod(float(tile_rock_hash) * 0.0019, 1.0)
			var r4: float = fposmod(float(tile_rock_hash) * 0.037, 1.0)
			
			if not contact_neighbors.is_empty():
				# Borde de contacto con cemento: ~65% de probabilidad de tener exactamente 1 roca de transición (35% sin roca)
				var border_chance: float = fposmod(float(tile_rock_hash) * 0.00000017, 1.0)
				if border_chance < 0.65:
					# Elegir exactamente 1 borde de contacto para este tile
					var chosen_idx: int = int(fposmod(float(tile_rock_hash) * 0.000031, 1.0) * float(contact_neighbors.size())) % contact_neighbors.size()
					var chosen_neighbor: Dictionary = contact_neighbors[chosen_idx]
					var n_type: String = chosen_neighbor["type"]
					
					var dist_to_rock: float = clampf(r1 * 1.5, 0.0, 1.5)
					var rw: float
					var rh: float
					var along_edge: float
					
					if n_type == "left" or n_type == "right":
						rw = clampf(lerpf(GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE, r1), GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE)
						rh = clampf(lerpf(GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE, r2), GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE)
						along_edge = 1.0 + r3 * maxf(0.0, TILE_SIZE - rh - 2.0)
					else:
						rw = clampf(lerpf(GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE, r1), GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE)
						rh = clampf(lerpf(GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE, r2), GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE)
						along_edge = 1.0 + r3 * maxf(0.0, TILE_SIZE - rw - 2.0)
						
					var rx: float = rect.position.x
					var ry: float = rect.position.y
					
					match n_type:
						"left":
							rx += dist_to_rock
							ry += along_edge
						"right":
							rx += TILE_SIZE - rw - dist_to_rock
							ry += along_edge
						"top":
							rx += along_edge
							ry += dist_to_rock
						"bottom":
							rx += along_edge
							ry += TILE_SIZE - rh - dist_to_rock
							
					var rock_rect := Rect2(rx, ry, rw, rh)
					if polygon.is_empty() or Geometry2D.is_point_in_polygon(rock_rect.get_center(), polygon):
						var rock_radius: float = clampf(minf(rw, rh) * 0.35, 3.0, 6.0)
						var rock_poly: PackedVector2Array = _build_rounded_tile_poly(rock_rect, true, true, true, true, rock_radius, 4)
						var rock_outlines: Array[PackedVector2Array] = _build_rock_outline_poly(rock_rect, rock_poly)
						var rock_col: Color = COLOR_CEMENT_BASE.lightened((r3 - 0.5) * 0.05)
						
						rocks_data.append({
							"rect": rock_rect,
							"poly": rock_poly,
							"outlines": rock_outlines,
							"color": rock_col
						})
						tile_has_rock = true
			
			# Paso 4: Si el tile aún no tiene ninguna roca, puede tener como máximo 1 roca esparcida (~15% de probabilidad)
			var has_center_rock: bool = false
			if not tile_has_rock:
				var scatter_chance: float = fposmod(float(tile_rock_hash) * 0.00000071, 1.0)
				if scatter_chance < 0.15:
					has_center_rock = true
					var sw: float = clampf(lerpf(GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE, r1), GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE)
					var sh: float = clampf(lerpf(GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE, r2), GRASS_ROCK_MIN_SIZE, GRASS_ROCK_MAX_SIZE)
					var margin: float = 2.0
					var sx: float = rect.position.x + margin + r3 * maxf(0.0, TILE_SIZE - 2.0 * margin - sw)
					var sy: float = rect.position.y + margin + r4 * maxf(0.0, TILE_SIZE - 2.0 * margin - sh)
					var s_rect := Rect2(sx, sy, sw, sh)
					
					if polygon.is_empty() or Geometry2D.is_point_in_polygon(s_rect.get_center(), polygon):
						var s_radius: float = clampf(minf(sw, sh) * 0.35, 3.0, 6.0)
						var s_poly: PackedVector2Array = _build_rounded_tile_poly(s_rect, true, true, true, true, s_radius, 4)
						var s_outlines: Array[PackedVector2Array] = _build_rock_outline_poly(s_rect, s_poly)
						var s_col: Color = COLOR_CEMENT_BASE.lightened((r2 - 0.5) * 0.06)
						
						rocks_data.append({
							"rect": s_rect,
							"poly": s_poly,
							"outlines": s_outlines,
							"color": s_col
						})
						
	ao_polys = _generate_smooth_ao_polys(grid_map, polygon, bounds)
	
	return {
		"tiles": tiles_data,
		"bottom_outlines": bottom_outlines,
		"rocks": rocks_data,
		"seams": seam_lines,
		"ao_polys": ao_polys,
		"grass_color": active_grass_col,
		"grass_tufts": grass_tufts_data
	}

static func _is_lobby_carpet_tile(pt: Vector2) -> bool:
	var x: float = pt.x
	var y: float = pt.y
	
	# 1. Pasillo central principal (desde el sur hasta antes de las puertas)
	if absf(x) <= 42.0 and y >= -340.0 and y <= 300.0:
		return true
		
	# 2. Alfombra de bienvenida / inicio (alrededor de spawn en y=150)
	if absf(x) <= 62.0 and y >= 110.0 and y <= 190.0:
		return true
		
	# 3. Bifurcación norte hacia las dos puertas (Normal en x=-120, Difícil en x=120, y=-410)
	# Barra horizontal conectora entre x=-140 y x=140
	if absf(x) <= 145.0 and y >= -350.0 and y <= -310.0:
		return true
	# Pasillo hacia Puerta Normal (x=-120, y=-410)
	if absf(x - (-120.0)) <= 42.0 and y >= -435.0 and y <= -310.0:
		return true
	# Pasillo hacia Puerta Difícil (x=120, y=-410)
	if absf(x - 120.0) <= 42.0 and y >= -435.0 and y <= -310.0:
		return true
		
	# 4. Ramales hacia pedestales superiores (Tienda en x=-180, Oro Peligroso en x=180, ambos y=-220)
	if y >= -242.0 and y <= -198.0:
		if x >= -205.0 and x <= 42.0:
			return true
		if x >= -42.0 and x <= 205.0:
			return true
			
	# 5. Ramales hacia pedestales medios (Escudo en x=-180, Carta Anuncio en x=180, ambos y=-30)
	if y >= -52.0 and y <= -8.0:
		if x >= -205.0 and x <= 42.0:
			return true
		if x >= -42.0 and x <= 205.0:
			return true
			
	# 6. Ramal hacia pedestales inferiores (Bazar en x=-200, Créditos en x=200, ambos y=240)
	if y >= 218.0 and y <= 262.0:
		if x >= -225.0 and x <= 225.0:
			return true
			
	return false

static func _is_rest_room_carpet_tile(pt: Vector2) -> bool:
	var x: float = pt.x
	var y: float = pt.y
	
	# 1. Pasillo central vertical principal (desde entrada sur hasta la puerta norte)
	if absf(x) <= 42.0 and y >= -435.0 and y <= 380.0:
		return true
		
	# 2. Alfombra de bienvenida / entrada sur
	if absf(x) <= 62.0 and y >= 220.0 and y <= 380.0:
		return true
		
	# 3. Plaza central y alas laterales hacia Tienda, Poker y Mendigo (y=-80)
	# Barra horizontal conectando ShopPedestal (x=-190), PokerTable (x=0) y DungeonBeggar (x=190)
	if absf(x) <= 225.0 and y >= -125.0 and y <= -35.0:
		return true
		
	# 4. Plaza central alrededor de la mesa de poker
	if absf(x) <= 85.0 and y >= -145.0 and y <= -15.0:
		return true
		
	# 5. Alfombra frente a la puerta norte de salida (x=0, y=-410)
	if absf(x) <= 62.0 and y >= -435.0 and y <= -370.0:
		return true
		
	return false

static func generate_lobby_floor_data(bounds: Rect2, seed_val: int = 1337) -> Dictionary:
	if GameSettings and GameSettings.is_performance_mode():
		return _generate_perf_carpet_room_floor_data(bounds, seed_val, false)
	return _generate_carpet_room_floor_data(bounds, seed_val, COLOR_CARPET_BASE, false)

static func generate_rest_room_floor_data(bounds: Rect2, seed_val: int = 1337) -> Dictionary:
	if GameSettings and GameSettings.is_performance_mode():
		return _generate_perf_carpet_room_floor_data(bounds, seed_val, true)
	return _generate_carpet_room_floor_data(bounds, seed_val, COLOR_CARPET_BLUE, true)

static func _generate_perf_carpet_room_floor_data(bounds: Rect2, seed_val: int = 1337, is_rest_room: bool = false) -> Dictionary:
	var center_pos: Vector2 = bounds.get_center()
	var num_cols: int = int(ceil(bounds.size.x / PERF_TILE_SIZE))
	if num_cols % 2 == 0:
		num_cols += 1
	var num_rows: int = int(ceil(bounds.size.y / PERF_TILE_SIZE))
	if num_rows % 2 == 0:
		num_rows += 1
		
	var start_x: float = center_pos.x - (float(num_cols) * 0.5) * PERF_TILE_SIZE
	var start_y: float = center_pos.y - (float(num_rows) * 0.5) * PERF_TILE_SIZE
	
	var perf_rock_tiles: Array[Dictionary] = []
	var perf_carpet_tiles: Array[Dictionary] = []
	
	for gx in range(num_cols):
		for gy in range(num_rows):
			var rx: float = start_x + float(gx) * PERF_TILE_SIZE
			var ry: float = start_y + float(gy) * PERF_TILE_SIZE
			var rect := Rect2(rx, ry, PERF_TILE_SIZE, PERF_TILE_SIZE)
			
			var clipped_rect := rect.intersection(bounds)
			if clipped_rect.size.x <= 0.0 or clipped_rect.size.y <= 0.0:
				continue
				
			var is_carpet: bool = false
			var test_points := [
				rect.get_center(),
				Vector2(rect.position.x + 25.0, rect.position.y + 25.0),
				Vector2(rect.end.x - 25.0, rect.position.y + 25.0),
				Vector2(rect.end.x - 25.0, rect.end.y - 25.0),
				Vector2(rect.position.x + 25.0, rect.end.y - 25.0),
				Vector2(rect.get_center().x, rect.position.y + 25.0),
				Vector2(rect.get_center().x, rect.end.y - 25.0),
				Vector2(rect.position.x + 25.0, rect.get_center().y),
				Vector2(rect.end.x - 25.0, rect.get_center().y),
			]
			for pt in test_points:
				if is_rest_room:
					if _is_rest_room_carpet_tile(pt):
						is_carpet = true
						break
				else:
					if _is_lobby_carpet_tile(pt):
						is_carpet = true
						break
						
			var tile_hash: int = ((gx * 374761393) ^ (gy * 668265263) ^ (seed_val * 104729)) & 0x7FFFFFFF
			if is_carpet:
				var carpet_pool := PERF_BLUE_GRASS_TEXTURES if is_rest_room else PERF_RED_GRASS_TEXTURES
				var g_idx: int = (tile_hash >> 3) % carpet_pool.size()
				var chosen_tex: Texture2D = carpet_pool[g_idx]
				perf_carpet_tiles.append({
					"rect": clipped_rect,
					"texture": chosen_tex,
					"tint": Color.WHITE
				})
			else:
				var r_idx: int = (tile_hash >> 3) % PERF_ROCK_TEXTURES.size()
				var chosen_tex: Texture2D = PERF_ROCK_TEXTURES[r_idx]
				perf_rock_tiles.append({
					"rect": clipped_rect,
					"texture": chosen_tex,
					"tint": Color.WHITE
				})
				
	return {
		"is_perf_mode": true,
		"is_carpet_room": true,
		"perf_rock_tiles": perf_rock_tiles,
		"perf_carpet_tiles": perf_carpet_tiles,
		"tiles_by_texture": {},
		"border_tiles": [],
		"tiles": [],
		"bottom_outlines": [],
		"rocks": [],
		"seams": [],
		"ao_polys": []
	}

static func _generate_carpet_room_floor_data(bounds: Rect2, seed_val: int = 1337, carpet_color: Color = COLOR_CARPET_BASE, is_rest_room: bool = false) -> Dictionary:
	var min_x: float = bounds.position.x
	var max_x: float = bounds.end.x
	var min_y: float = bounds.position.y
	var max_y: float = bounds.end.y
	
	var cols: int = int(round((max_x - min_x) / TILE_SIZE))
	var rows: int = int(round((max_y - min_y) / TILE_SIZE))
	
	var grid_map: Dictionary = {}
	
	# Paso 1: Mapear baldosas (tapete vs roca oscura)
	for gx in range(cols):
		for gy in range(rows):
			var rx: float = min_x + float(gx) * TILE_SIZE
			var ry: float = min_y + float(gy) * TILE_SIZE
			var rect := Rect2(rx, ry, TILE_SIZE, TILE_SIZE)
			var center: Vector2 = rect.get_center()
			var is_carpet: bool = _is_rest_room_carpet_tile(center) if is_rest_room else _is_lobby_carpet_tile(center)
			
			grid_map[Vector2i(gx, gy)] = {
				"is_carpet": is_carpet,
				"rect": rect,
				"center": center,
				"gx": gx,
				"gy": gy
			}
			
	# Paso 2: Generar datos de renderizado, colores, bordes y rocas de transición
	var tiles_data: Array[Dictionary] = []
	var rocks_data: Array[Dictionary] = []
	var bottom_outlines: Array[PackedVector2Array] = []
	var seam_lines: Array[Dictionary] = []
	
	for coord in grid_map.keys():
		var info: Dictionary = grid_map[coord]
		var rect: Rect2 = info["rect"]
		var is_carpet: bool = bool(info["is_carpet"])
		var gx: int = int(info["gx"])
		var gy: int = int(info["gy"])
		
		var tl_round: bool = false
		var tr_round: bool = false
		var br_round: bool = false
		var bl_round: bool = false
		var bottom_is_rock: bool = false
		
		if not is_carpet:
			var top_is_carpet: bool = grid_map.has(coord + Vector2i(0, -1)) and bool(grid_map[coord + Vector2i(0, -1)]["is_carpet"])
			var bottom_is_carpet: bool = grid_map.has(coord + Vector2i(0, 1)) and bool(grid_map[coord + Vector2i(0, 1)]["is_carpet"])
			var left_is_carpet: bool = grid_map.has(coord + Vector2i(-1, 0)) and bool(grid_map[coord + Vector2i(-1, 0)]["is_carpet"])
			var right_is_carpet: bool = grid_map.has(coord + Vector2i(1, 0)) and bool(grid_map[coord + Vector2i(1, 0)]["is_carpet"])
			
			bottom_is_rock = grid_map.has(coord + Vector2i(0, 1)) and not bool(grid_map[coord + Vector2i(0, 1)]["is_carpet"])
			
			tl_round = top_is_carpet and left_is_carpet
			tr_round = top_is_carpet and right_is_carpet
			br_round = bottom_is_carpet and right_is_carpet
			bl_round = bottom_is_carpet and left_is_carpet
			
		var has_rounded: bool = (tl_round or tr_round or br_round or bl_round)
		
		var tile_poly := PackedVector2Array()
		if has_rounded:
			tile_poly = _build_rounded_tile_poly(rect, tl_round, tr_round, br_round, bl_round, CORNER_RADIUS)
		else:
			tile_poly = PackedVector2Array([
				rect.position,
				Vector2(rect.end.x, rect.position.y),
				rect.end,
				Vector2(rect.position.x, rect.end.y)
			])
			
		# Variación de color
		var tile_color: Color
		var tile_hash: int = (gx * 73856093) ^ (gy * 19349663) ^ (seed_val * 83492791)
		var rand_val: float = fposmod(float(tile_hash) * 0.0000001192092896, 1.0)
		
		if is_carpet:
			# Tapete con variación sutil
			var brightness_offset: float = (rand_val - 0.5) * 0.035
			tile_color = carpet_color.lightened(brightness_offset)
		else:
			# Roca oscura (#23272b) con variación sutil
			var brightness_offset: float = (rand_val - 0.5) * 0.045
			tile_color = COLOR_DARK_ROCK_BASE.lightened(brightness_offset)
			
		var room_carpet_bg: Color = carpet_color
			
		tiles_data.append({
			"rect": rect,
			"clipped_poly": tile_poly,
			"bg_poly": PackedVector2Array(),
			"bg_color": room_carpet_bg,
			"color": tile_color,
			"is_grass": false,
			"is_carpet": is_carpet,
			"has_rounded_corners": has_rounded
		})
		
		# Outline inferior en roca oscura expuesta al tapete o al borde
		if not is_carpet and not bottom_is_rock:
			var outline_rect := Rect2(rect.position.x, rect.end.y - BOTTOM_OUTLINE_HEIGHT, rect.size.x, BOTTOM_OUTLINE_HEIGHT)
			var strip_poly := PackedVector2Array([
				outline_rect.position,
				Vector2(outline_rect.end.x, outline_rect.position.y),
				outline_rect.end,
				Vector2(outline_rect.position.x, outline_rect.end.y)
			])
			var outline_cuts: Array[PackedVector2Array] = Geometry2D.intersect_polygons(strip_poly, tile_poly)
			for op in outline_cuts:
				if not op.is_empty():
					bottom_outlines.append(op)
					
		# Rocas de transición SOLO sobre la roca oscura (NUNCA sobre el tapete)
		if not is_carpet:
			var neighbors: Array[Dictionary] = [
				{"dir": Vector2i(-1, 0), "type": "left"},
				{"dir": Vector2i(1, 0), "type": "right"},
				{"dir": Vector2i(0, -1), "type": "top"},
				{"dir": Vector2i(0, 1), "type": "bottom"}
			]
			
			for n in neighbors:
				var n_dir: Vector2i = n["dir"]
				var n_type: String = n["type"]
				var n_coord: Vector2i = coord + n_dir
				if grid_map.has(n_coord) and bool(grid_map[n_coord]["is_carpet"]):
					# Este borde toca tapete: piedritas sobre la roca oscura pegadas al borde del tapete
					for r_idx in range(2):
						var rock_hash: int = (gx * 374761393) ^ (gy * 668265263) ^ (r_idx * 127412617) ^ (n_dir.x * 7919) ^ (n_dir.y * 6271) ^ seed_val
						var r1: float = fposmod(float(rock_hash) * 0.00000013, 1.0)
						var r2: float = fposmod(float(rock_hash) * 0.000017, 1.0)
						var r3: float = fposmod(float(rock_hash) * 0.0019, 1.0)
						
						var is_double_size: bool = (r3 > 0.72)
						var size_mult: float = 1.9 if is_double_size else (0.85 + r1 * 0.3)
						var dist_to_carpet: float = 3.0 + r1 * 3.0
						
						var rw: float
						var rh: float
						var along_edge: float
						
						if n_type == "left" or n_type == "right":
							rw = ((3.6 if r_idx == 0 else 2.8) + r1 * 1.4) * size_mult
							rh = ((5.0 if r_idx == 0 else 3.8) + r2 * 1.6) * size_mult
							var start_y: float = (14.0 if r_idx == 0 else 22.0)
							along_edge = start_y + r2 * maxf(0.0, 36.0 - start_y - rh)
						else:
							rw = ((5.0 if r_idx == 0 else 3.8) + r1 * 1.6) * size_mult
							rh = ((3.6 if r_idx == 0 else 2.8) + r2 * 1.4) * size_mult
							var start_x: float = (14.0 if r_idx == 0 else 22.0)
							along_edge = start_x + r2 * maxf(0.0, 36.0 - start_x - rw)
							
						var rx: float = rect.position.x
						var ry: float = rect.position.y
						
						match n_type:
							"left":
								rx += dist_to_carpet
								ry += along_edge
							"right":
								rx += TILE_SIZE - rw - dist_to_carpet
								ry += along_edge
							"top":
								rx += along_edge
								ry += dist_to_carpet
							"bottom":
								rx += along_edge
								ry += TILE_SIZE - rh - dist_to_carpet
								
						var rock_rect := Rect2(rx, ry, rw, rh)
						var rock_radius: float = minf(2.5, minf(rw, rh) * 0.42)
						var rock_poly: PackedVector2Array = _build_rounded_tile_poly(rock_rect, true, true, true, true, rock_radius, 4)
						var rock_outlines: Array[PackedVector2Array] = _build_rock_outline_poly(rock_rect, rock_poly)
						var rock_col: Color = COLOR_DARK_ROCK_PEBBLE.lightened((r3 - 0.5) * 0.06)
						
						rocks_data.append({
							"rect": rock_rect,
							"poly": rock_poly,
							"outlines": rock_outlines,
							"outline_color": COLOR_LOBBY_OUTLINE,
							"color": rock_col
						})
						
			# Piedras esparcidas al azar sobre la roca oscura
			var scatter_hash: int = (gx * 92837111) ^ (gy * 68928749) ^ (seed_val * 2654435761)
			var scatter_chance: float = fposmod(float(scatter_hash) * 0.00000017, 1.0)
			if scatter_chance < 0.25: # ~25% de los bloques de roca oscura
				var count: int = 1 + int(fposmod(float(scatter_hash) * 0.000031, 1.0) * 2.8)
				for s_idx in range(count):
					var s_hash: int = (scatter_hash ^ (s_idx * 15485863)) * 16807
					var sr1: float = fposmod(float(s_hash) * 0.00000013, 1.0)
					var sr2: float = fposmod(float(s_hash) * 0.000019, 1.0)
					var sr3: float = fposmod(float(s_hash) * 0.0023, 1.0)
					var sr4: float = fposmod(float(s_hash) * 0.037, 1.0)
					
					var is_large: bool = (sr3 > 0.72)
					var s_mult: float = 1.8 if is_large else (0.8 + sr1 * 0.35)
					var sw: float = (3.5 + sr1 * 2.2) * s_mult
					var sh: float = (3.0 + sr2 * 1.8) * s_mult
					
					var margin: float = 5.0
					var sx: float = rect.position.x + margin + sr3 * maxf(0.0, TILE_SIZE - 2.0 * margin - sw)
					var sy: float = rect.position.y + margin + sr4 * maxf(0.0, TILE_SIZE - 2.0 * margin - sh)
					var s_rect := Rect2(sx, sy, sw, sh)
					
					var s_radius: float = minf(2.5, minf(sw, sh) * 0.42)
					var s_poly: PackedVector2Array = _build_rounded_tile_poly(s_rect, true, true, true, true, s_radius, 4)
					var s_outlines: Array[PackedVector2Array] = _build_rock_outline_poly(s_rect, s_poly)
					var s_col: Color = COLOR_DARK_ROCK_PEBBLE.lightened((sr2 - 0.5) * 0.06)
					
					rocks_data.append({
						"rect": s_rect,
						"poly": s_poly,
						"outlines": s_outlines,
						"outline_color": COLOR_LOBBY_OUTLINE,
						"color": s_col
					})
					
	var ao_polys: Array[Dictionary] = _generate_smooth_ao_polys(grid_map, PackedVector2Array(), bounds)
	
	return {
		"tiles": tiles_data,
		"bottom_outlines": bottom_outlines,
		"outline_color": COLOR_LOBBY_OUTLINE,
		"rocks": rocks_data,
		"seams": seam_lines,
		"ao_polys": ao_polys,
		"is_carpet_room": true
	}

static func draw_floor_tiles(canvas: CanvasItem, data: Dictionary) -> void:
	if data.is_empty():
		return
		
	# 1. Modo rendimiento
	if bool(data.get("is_perf_mode", false)):
		# Si es lobby o sala de descanso (tiles de roca sin filtro + tiles de pasto con filtro rojo para adornar)
		if data.has("perf_carpet_tiles"):
			var rocks: Array = data.get("perf_rock_tiles", [])
			for r in rocks:
				canvas.draw_texture_rect(r["texture"], r["rect"], false, Color.WHITE)
				
			var carpet: Array = data.get("perf_carpet_tiles", [])
			for c in carpet:
				canvas.draw_texture_rect(c["texture"], c["rect"], false, Color.WHITE)
			return

		# En combate / mazmorra normal: tiles de pasto y roca por textura
		var tiles_by_tex: Dictionary = data.get("tiles_by_texture", {})
		for tex in tiles_by_tex.keys():
			var rect_list: Array = tiles_by_tex[tex]
			for r in rect_list:
				canvas.draw_texture_rect(tex, r, false)
				
		var border_tiles: Array = data.get("border_tiles", [])
		for b in border_tiles:
			canvas.draw_colored_polygon(b["poly"], Color.WHITE, b["uvs"], b["texture"])
		return
		
	# Todo el suelo se junta en una sola malla con color por vértice: 1 llamada de dibujo
	# en vez de una por baldosa/piedra (el lobby pasaba de 1200 por frame en GPU).
	var mesh := FloorMesh.new()
	var default_outline_col: Color = data.get("outline_color", COLOR_BOTTOM_OUTLINE)
	var tiles: Array = data.get("tiles", [])
	
	# Pasa 1: Dibujar fondo de pasto unificado (permite batching continuo en GPU)
	for t in tiles:
		if bool(t.get("has_rounded_corners", false)):
			var bg: PackedVector2Array = t.get("bg_poly", PackedVector2Array())
			var bg_color: Color = t.get("bg_color", COLOR_GRASS)
			if not bg.is_empty():
				mesh.add_polygon(bg, bg_color)
			else:
				mesh.add_rect(t["rect"], bg_color)
		elif bool(t.get("is_grass", false)):
			var poly: PackedVector2Array = t.get("clipped_poly", PackedVector2Array())
			if not poly.is_empty():
				mesh.add_polygon(poly, t["color"])
			else:
				mesh.add_rect(t["rect"], t["color"])
				
	# Pasa 2: Dibujar tiles de roca sobre el fondo
	for t in tiles:
		if not bool(t.get("is_grass", false)):
			var poly: PackedVector2Array = t.get("clipped_poly", PackedVector2Array())
			if not poly.is_empty():
				mesh.add_polygon(poly, t["color"])
			else:
				mesh.add_rect(t["rect"], t["color"])
				
	# Pasa 3: Dibujar outlines inferiores en rocas (mismo color en ráfaga continua)
	var outlines: Array = data.get("bottom_outlines", [])
	for out_poly in outlines:
		mesh.add_polygon(out_poly, default_outline_col)
		
	# Pasa 4: Dibujar rocas de transición
	var rocks: Array = data.get("rocks", [])
	for r in rocks:
		var poly: PackedVector2Array = r.get("poly", PackedVector2Array())
		if not poly.is_empty():
			mesh.add_polygon(poly, r["color"])
		else:
			mesh.add_rect(r["rect"], r["color"])
			
		var r_outlines: Array = r.get("outlines", [])
		var r_outline_col: Color = r.get("outline_color", default_outline_col)
		for op in r_outlines:
			mesh.add_polygon(op, r_outline_col)

	mesh.draw(canvas)

static func draw_ao_overlay(canvas: CanvasItem, data: Dictionary) -> void:
	if data.is_empty() or (GameSettings and GameSettings.is_performance_mode()):
		return
		
	# 4. Dibujar degradado suave de Oclusión Ambiental perimetral
	var mesh := FloorMesh.new()
	var ao_polys: Array = data.get("ao_polys", [])
	for ao in ao_polys:
		var poly: PackedVector2Array = ao.get("poly", PackedVector2Array())
		var colors: PackedColorArray = ao.get("colors", PackedColorArray())
		if poly.size() >= 3 and colors.size() == poly.size():
			mesh.add_polygon_colors(poly, colors)
	mesh.draw(canvas)

static func draw_floor(canvas: CanvasItem, data: Dictionary) -> void:
	draw_floor_tiles(canvas, data)
	draw_ao_overlay(canvas, data)
