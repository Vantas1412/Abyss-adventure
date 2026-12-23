class_name SkinManager
extends RefCounted

## SkinManager
## Gestor dinámico de aspectos (skins) para el personaje.
## Escanea automáticamente la carpeta de personajes (res://sprites/characters/ y res://characters/)
## detectando archivos que coinciden con spr_player*.png (incluso exportados con .remap).
## Convención:
## - spr_player.png -> "spr_player_00" (Aspecto 00 / Clásico)
## - spr_player_01.png -> "spr_player_01" (Aspecto 01)
## - Cualquier skin añadida a futuro con el sufijo "_XX" se detecta automáticamente.

const DEFAULT_SKIN_ID: String = "spr_player_00"
const DEFAULT_SKIN_PATH: String = "res://sprites/characters/spr_player.png"

## Lista de aspectos garantizados por defecto (evita fallos de DirAccess en builds Web/PCK)
const KNOWN_SKINS: Array[Dictionary] = [
	{
		"id": "spr_player_00",
		"name": "Aspecto 00 (Clásico)",
		"path": "res://sprites/characters/spr_player.png",
		"suffix": "00"
	},
	{
		"id": "spr_player_01",
		"name": "Aspecto 01",
		"path": "res://sprites/characters/spr_player_01.png",
		"suffix": "01"
	}
]

static var _cached_skins: Array[Dictionary] = []
static var _cached_textures: Dictionary = {}

## Limpia la caché interna para forzar nuevo escaneo si se añaden skins en tiempo de ejecución
static func clear_cache() -> void:
	_cached_skins.clear()
	_cached_textures.clear()

## Devuelve la lista completa de aspectos disponibles en el proyecto
static func get_all_skins() -> Array[Dictionary]:
	if not _cached_skins.is_empty():
		return _cached_skins

	var discovered: Dictionary = {}

	# 1. Asegurar aspectos base conocidos garantizados
	for base_skin in KNOWN_SKINS:
		discovered[base_skin["id"]] = base_skin.duplicate()

	# 2. Escanear directorios posibles para descubrir skins adicionales
	var dirs_to_check: Array[String] = ["res://sprites/characters/", "res://characters/"]
	for dir_path in dirs_to_check:
		if not DirAccess.dir_exists_absolute(dir_path):
			continue
		var dir := DirAccess.open(dir_path)
		if not dir:
			continue
		var files := dir.get_files()
		for file in files:
			if file.ends_with(".import"):
				continue
			var clean_file: String = file.trim_suffix(".remap")
			if not clean_file.ends_with(".png"):
				continue
			if not clean_file.begins_with("spr_player"):
				continue

			var full_path: String = dir_path + clean_file
			if clean_file == "spr_player.png":
				discovered[DEFAULT_SKIN_ID]["path"] = full_path
				continue

			# Extraer ID y sufijo numérico (ej: spr_player_01 -> ID "spr_player_01", sufijo "01")
			var base_no_ext: String = clean_file.get_basename()
			var skin_id: String = base_no_ext
			var suffix: String = ""

			var underscore_idx: int = base_no_ext.rfind("_")
			if underscore_idx != -1 and underscore_idx < base_no_ext.length() - 1:
				suffix = base_no_ext.substr(underscore_idx + 1)
			else:
				suffix = base_no_ext.replace("spr_player", "")

			var display_name: String = "Aspecto " + (suffix if suffix != "" else "Especial")
			discovered[skin_id] = {
				"id": skin_id,
				"name": display_name,
				"path": full_path,
				"suffix": suffix
			}

	var list: Array[Dictionary] = []
	for k in discovered.keys():
		list.append(discovered[k])

	# Ordenar por ID para que spr_player_00 sea el primero, seguido de 01, 02...
	list.sort_custom(func(a, b): return a["id"] < b["id"])
	_cached_skins = list
	return _cached_skins

## Obtiene los metadatos de una skin por su ID
static func get_skin_data(skin_id: String) -> Dictionary:
	var skins: Array[Dictionary] = get_all_skins()
	for s in skins:
		if s["id"] == skin_id:
			return s
	return skins[0] if not skins.is_empty() else {}

## Carga y devuelve la textura de una skin (con caché)
static func get_skin_texture(skin_id: String) -> Texture2D:
	if _cached_textures.has(skin_id):
		return _cached_textures[skin_id]

	var data: Dictionary = get_skin_data(skin_id)
	var path: String = data.get("path", DEFAULT_SKIN_PATH)

	if ResourceLoader.exists(path):
		var tex = load(path) as Texture2D
		if tex:
			_cached_textures[skin_id] = tex
			return tex

	# Fallback a la textura clásica
	if ResourceLoader.exists(DEFAULT_SKIN_PATH):
		var default_tex = load(DEFAULT_SKIN_PATH) as Texture2D
		if default_tex:
			_cached_textures[skin_id] = default_tex
			return default_tex

	return null

## Devuelve el nombre visible formateado de la skin
static func get_skin_name(skin_id: String) -> String:
	var data: Dictionary = get_skin_data(skin_id)
	return data.get("name", skin_id)
