extends Node

## GameSettings
## Gestor global de configuraciones del juego, incluyendo el "Modo Rendimiento"
## para optimizar el rendimiento y FPS en dispositivos móviles y navegadores WebGL.

signal performance_mode_changed(enabled: bool)

const SETTINGS_FILE_PATH: String = "user://game_settings.cfg"
const STORAGE_KEY_PERF: String = "abyss_perf_mode"

var _performance_mode: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Por defecto al iniciar el juego, el modo rendimiento siempre inicia desactivado
	_performance_mode = false
	_load_settings()

func is_performance_mode() -> bool:
	return _performance_mode

func set_performance_mode(enabled: bool) -> void:
	if _performance_mode == enabled:
		return
	_performance_mode = enabled
	_save_settings()
	performance_mode_changed.emit(_performance_mode)
	print("[GameSettings] Modo rendimiento cambiado a: ", _performance_mode)

func toggle_performance_mode() -> bool:
	set_performance_mode(not _performance_mode)
	return _performance_mode

func _save_settings() -> void:
	# 1. Guardar en Web (localStorage) para persistencia en navegadores móviles
	if OS.has_feature("web"):
		var val_str := "true" if _performance_mode else "false"
		var js_code := "try { window.localStorage.setItem('%s', '%s'); } catch(e) {}" % [STORAGE_KEY_PERF, val_str]
		JavaScriptBridge.eval(js_code)
	
	# 2. Guardar en ConfigFile local
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_FILE_PATH) # conserva el resto de los datos guardados
	cfg.set_value("graphics", "performance_mode", _performance_mode)
	cfg.save(SETTINGS_FILE_PATH)

func _load_settings() -> void:
	# Por directiva del juego: al iniciar el juego siempre debe iniciar con modo rendimiento desactivado
	_performance_mode = false
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { window.localStorage.removeItem('%s'); } catch(e) {}" % STORAGE_KEY_PERF)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_FILE_PATH) == OK:
		cfg.set_value("graphics", "performance_mode", false)
		cfg.save(SETTINGS_FILE_PATH)

## Ayudas que solo salen la primera vez (por ejemplo, el tutorial del póker)
func was_seen(id: String) -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(SETTINGS_FILE_PATH) == OK and bool(cfg.get_value("seen", id, false))

func mark_seen(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_FILE_PATH)
	cfg.set_value("seen", id, true)
	cfg.save(SETTINGS_FILE_PATH)
