class_name StelaManager
extends RefCounted

## StelaManager
## Catálogo y configuración centralizada de las estelas cosméticas del juego.
## Define texturas de partículas existentes, gradientes de Line2D, colores y metadatos
## para el vestuario, el jugador en movimiento y las recompensas del bazar.

const STELAS: Array[Dictionary] = [
	{
		"id": "stela_none",
		"name": "Sin Estela",
		"texture_path": "",
		"color_primary": Color(1.0, 1.0, 1.0, 0.0),
		"color_secondary": Color(1.0, 1.0, 1.0, 0.0),
		"color_particle": Color(1.0, 1.0, 1.0, 0.0),
		"particle_scale": 0.10,
		"rarity": "comun",
		"border_color": Color("94a3b8"),
		"bg_color": Color(0.10, 0.10, 0.15, 0.96)
	},
	{
		"id": "stela_stars",
		"name": "Estela Estelar",
		"texture_path": "res://sprites/particles/star.png",
		"color_primary": Color(1.0, 0.90, 0.35, 0.95),
		"color_secondary": Color(1.0, 0.45, 0.10, 0.0),
		"color_particle": Color(1.0, 0.92, 0.40, 0.95),
		"particle_scale": 0.11,
		"rarity": "poco comun",
		"border_color": Color("f59e0b"),
		"bg_color": Color(0.22, 0.14, 0.05, 0.96)
	},
	{
		"id": "stela_frost",
		"name": "Estela Glacial",
		"texture_path": "res://sprites/particles/snow.png",
		"color_primary": Color(0.50, 0.90, 1.0, 0.95),
		"color_secondary": Color(0.15, 0.45, 0.95, 0.0),
		"color_particle": Color(0.70, 0.95, 1.0, 0.95),
		"particle_scale": 0.12,
		"rarity": "poco comun",
		"border_color": Color("38bdf8"),
		"bg_color": Color(0.06, 0.16, 0.24, 0.96)
	},
	{
		"id": "stela_fire",
		"name": "Estela de Fuego",
		"texture_path": "res://sprites/particles/part_smoke.png",
		"color_primary": Color(1.0, 0.42, 0.08, 0.95),
		"color_secondary": Color(0.85, 0.10, 0.02, 0.0),
		"color_particle": Color(1.0, 0.48, 0.12, 0.90),
		"particle_scale": 0.24,
		"rarity": "raro",
		"border_color": Color("ea580c"),
		"bg_color": Color(0.25, 0.08, 0.04, 0.96)
	},
	{
		"id": "stela_toxic",
		"name": "Estela Radioactiva",
		"texture_path": "res://sprites/particles/part_smoke.png",
		"color_primary": Color(0.48, 1.0, 0.18, 0.95),
		"color_secondary": Color(0.12, 0.60, 0.05, 0.0),
		"color_particle": Color(0.55, 1.0, 0.25, 0.88),
		"particle_scale": 0.24,
		"rarity": "raro",
		"border_color": Color("84cc16"),
		"bg_color": Color(0.10, 0.20, 0.05, 0.96)
	},
	{
		"id": "stela_shadow",
		"name": "Estela Sombría",
		"texture_path": "res://sprites/particles/part_smoke.png",
		"color_primary": Color(0.75, 0.35, 1.0, 0.92),
		"color_secondary": Color(0.30, 0.08, 0.55, 0.0),
		"color_particle": Color(0.78, 0.40, 1.0, 0.85),
		"particle_scale": 0.24,
		"rarity": "raro",
		"border_color": Color("c084fc"),
		"bg_color": Color(0.18, 0.08, 0.24, 0.96)
	},
	{
		"id": "stela_holy",
		"name": "Estela Sagrada",
		"texture_path": "res://sprites/particles/cross.png",
		"color_primary": Color(0.40, 1.0, 0.65, 0.95),
		"color_secondary": Color(0.10, 0.65, 0.35, 0.0),
		"color_particle": Color(0.55, 1.0, 0.75, 0.95),
		"particle_scale": 0.12,
		"rarity": "raro",
		"border_color": Color("4ade80"),
		"bg_color": Color(0.06, 0.20, 0.12, 0.96)
	},
	{
		"id": "stela_electric",
		"name": "Estela Eléctrica",
		"texture_path": "res://sprites/particles/glitter.png",
		"color_primary": Color(0.20, 0.85, 1.0, 0.98),
		"color_secondary": Color(0.10, 0.35, 0.95, 0.0),
		"color_particle": Color(0.40, 0.95, 1.0, 0.98),
		"particle_scale": 0.13,
		"rarity": "muy raro",
		"border_color": Color("06b6d4"),
		"bg_color": Color(0.04, 0.18, 0.24, 0.96)
	},
	{
		"id": "stela_glitter",
		"name": "Estela Cósmica",
		"texture_path": "res://sprites/particles/glitter.png",
		"color_primary": Color(1.0, 0.38, 0.68, 0.95),
		"color_secondary": Color(0.70, 0.12, 0.38, 0.0),
		"color_particle": Color(1.0, 0.50, 0.78, 0.95),
		"particle_scale": 0.13,
		"rarity": "muy raro",
		"border_color": Color("f472b6"),
		"bg_color": Color(0.24, 0.08, 0.16, 0.96)
	},
	{
		"id": "stela_vampire",
		"name": "Estela Vampírica",
		"texture_path": "res://sprites/ui/corazon.png",
		"color_primary": Color(0.95, 0.12, 0.28, 0.95),
		"color_secondary": Color(0.45, 0.02, 0.10, 0.0),
		"color_particle": Color(1.0, 0.30, 0.40, 0.95),
		"particle_scale": 0.22,
		"rarity": "muy raro",
		"border_color": Color("f43f5e"),
		"bg_color": Color(0.26, 0.06, 0.10, 0.96)
	},
	{
		"id": "stela_gold",
		"name": "Estela de Fortuna",
		"texture_path": "res://sprites/ui/Coin.png",
		"color_primary": Color(1.0, 0.85, 0.20, 0.95),
		"color_secondary": Color(0.75, 0.50, 0.05, 0.0),
		"color_particle": Color(1.0, 0.95, 0.50, 0.95),
		"particle_scale": 0.055,
		"rarity": "muy raro",
		"border_color": Color("eab308"),
		"bg_color": Color(0.24, 0.18, 0.04, 0.96)
	},
	{
		"id": "stela_aurora",
		"name": "Estela de Aurora",
		"texture_path": "res://sprites/particles/cold aura.png",
		"color_primary": Color(0.35, 1.0, 0.85, 0.95),
		"color_secondary": Color(0.65, 0.20, 0.95, 0.0),
		"color_particle": Color(0.45, 1.0, 0.90, 0.90),
		"particle_scale": 0.12,
		"rarity": "legendario",
		"border_color": Color("2dd4bf"),
		"bg_color": Color(0.06, 0.22, 0.20, 0.96)
	},
	{
		"id": "stela_celestial",
		"name": "Estela Celestial",
		"texture_path": "res://sprites/particles/cross.png",
		"color_primary": Color(1.0, 0.98, 0.85, 0.98),
		"color_secondary": Color(0.40, 0.80, 1.0, 0.0),
		"color_particle": Color(1.0, 1.0, 0.90, 0.98),
		"particle_scale": 0.13,
		"rarity": "legendario",
		"border_color": Color("fef08a"),
		"bg_color": Color(0.25, 0.22, 0.10, 0.96)
	},
	{
		"id": "stela_amethyst",
		"name": "Estela de Amatista",
		"texture_path": "res://sprites/particles/glitter.png",
		"color_primary": Color(0.85, 0.30, 0.95, 0.95),
		"color_secondary": Color(0.40, 0.05, 0.65, 0.0),
		"color_particle": Color(0.92, 0.42, 1.0, 0.95),
		"particle_scale": 0.13,
		"rarity": "legendario",
		"border_color": Color("a855f7"),
		"bg_color": Color(0.20, 0.06, 0.26, 0.96)
	}
]

static var _cached_textures: Dictionary = {}

## Devuelve todas las estelas registradas (incluyendo "stela_none" para el menú del vestuario)
static func get_all_stelas() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in STELAS:
		var item: Dictionary = s.duplicate()
		item["texture"] = get_stela_texture(s["id"])
		item["category"] = "stela"
		list.append(item)
	return list

## Devuelve únicamente las estelas coleccionables (excluyendo "stela_none" para paquetes del bazar)
static func get_collectible_stelas() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in STELAS:
		if s["id"] == "stela_none":
			continue
		var item: Dictionary = s.duplicate()
		item["texture"] = get_stela_texture(s["id"])
		item["category"] = "stela"
		list.append(item)
	return list

## Obtiene la definición completa de una estela por su ID
static func get_stela_def(stela_id: String) -> Dictionary:
	for s in STELAS:
		if s["id"] == stela_id:
			return s
	return STELAS[0]

## Carga u obtiene de caché la textura del icono/partícula de la estela
static func get_stela_texture(stela_id: String) -> Texture2D:
	if _cached_textures.has(stela_id):
		return _cached_textures[stela_id]
	for s in STELAS:
		if s["id"] == stela_id:
			var path: String = s.get("texture_path", "")
			if path != "" and ResourceLoader.exists(path):
				var tex: Texture2D = load(path)
				_cached_textures[stela_id] = tex
				return tex
	return null

## Obtiene el nombre legible y traducido de la estela
static func get_stela_name(stela_id: String) -> String:
	for s in STELAS:
		if s["id"] == stela_id:
			var n: String = s.get("name", "Estela")
			return str(TranslationServer.translate(n))
	return str(TranslationServer.translate("Sin Estela"))
