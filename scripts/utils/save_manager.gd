class_name SaveManager
extends Node

## SaveManager
## Gestor de guardado persistente compatible con YouTube Playables SDK (ytgame.game.loadData / saveData),
## navegadores web estándar (localStorage) y plataformas locales/escritorio (user://save_data.json).
##
## Cumple con las directrices oficiales de YouTube Playables:
## - Requiere que loadData() se resuelva antes de permitir saveData().
## - Envía firstFrameReady() y gameReady() en los momentos adecuados del ciclo de vida.
## - Almacena en formato JSON estructurado.

signal save_loaded(gold: int)
signal save_saved(gold: int)
signal chips_loaded(chips: int)
signal tickets_loaded(tickets: int)
signal black_chips_loaded(black_chips: int)
signal vault_gold_loaded(vault_gold: int)
signal skin_unlocked(skin_id: String)
signal skin_equipped(skin_id: String)
signal drone_unlocked(drone_id: String)
signal drone_equipped(drone_id: String)
signal stela_unlocked(stela_id: String)
signal stela_equipped(stela_id: String)
signal projectile_unlocked(proj_id: String)
signal projectile_equipped(proj_id: String)

const SAVE_FILE_PATH: String = "user://save_data.json"
const STORAGE_KEY: String = "abyss_adventure_save"

var _current_gold: int = 0
var _current_chips: int = 0
var _current_tickets: int = 0
var _current_black_chips: int = 0
var _current_vault_gold: int = 0
var _unlocked_skins: Array[String] = ["spr_player_00"]
var _equipped_skin: String = "spr_player_00"
var _unlocked_drones: Array[String] = ["drone_none", "drone_mini_shooter", "drone_mini_bull", "drone_mini_mage", "drone_mini_gunner", "drone_mini_freezer", "drone_mini_explosive"]
var _equipped_drone: String = "drone_mini_shooter"
var _unlocked_stelas: Array[String] = ["stela_none"]
var _equipped_stela: String = "stela_none"
var _unlocked_projectiles: Array[String] = ["proj_default"]
var _equipped_projectile: String = "proj_default"
var _last_daily_pack_timestamp: int = 0
var _is_cloud_loaded: bool = false
var _js_callback: JavaScriptObject = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_save_system()

## Inicializa el sistema de guardado según la plataforma
func _init_save_system() -> void:
	# 1. Carga inmediata de almacenamiento local (rápido y seguro como fallback inicial)
	_load_local_data()
	
	# 2. Si estamos en Web, configurar el SDK de YouTube Playables / localStorage
	if OS.has_feature("web"):
		_init_web_youtube_playables()

func _init_web_youtube_playables() -> void:
	# Registrar callback para recibir datos de la promesa de YouTube Playables
	_js_callback = JavaScriptBridge.create_callback(_on_web_data_loaded)
	var window = JavaScriptBridge.get_interface("window")
	if window:
		window._godotOnSaveLoaded = _js_callback
	
	var js_init_code := """
	(function() {
		if (window._ytPlayablesSave) return;
		
		window._ytPlayablesSave = {
			isLoaded: false,
			rawJson: "",
			pendingCallbacks: [],
			init: function() {
				var self = this;
				
				// 1. Notificar firstFrameReady a YouTube Playables
				if (window.ytgame && window.ytgame.game && typeof window.ytgame.game.firstFrameReady === 'function') {
					try {
						window.ytgame.game.firstFrameReady();
						console.log("[YouTube Playables] firstFrameReady() ejecutado.");
					} catch(e) {}
				}
				
				// 2. Cargar datos mediante el SDK de YouTube Playables
				if (window.ytgame && window.ytgame.game && typeof window.ytgame.game.loadData === 'function') {
					window.ytgame.game.loadData().then(function(savedData) {
						self.rawJson = savedData || "";
						self.isLoaded = true;
						console.log("[YouTube Playables] loadData() exitoso:", self.rawJson);
						self._dispatch();
					}).catch(function(err) {
						console.warn("[YouTube Playables] loadData() falló, usando localStorage:", err);
						self._fallback();
					});
				} else {
					self._fallback();
				}
			},
			_fallback: function() {
				try {
					this.rawJson = localStorage.getItem('""" + STORAGE_KEY + """') || "";
				} catch(e) {
					this.rawJson = "";
				}
				this.isLoaded = true;
				this._dispatch();
			},
			_dispatch: function() {
				if (window._godotOnSaveLoaded) {
					try { window._godotOnSaveLoaded(this.rawJson); } catch(e) {}
				}
				for (var i = 0; i < this.pendingCallbacks.length; i++) {
					try { this.pendingCallbacks[i](this.rawJson); } catch(e) {}
				}
				this.pendingCallbacks = [];
			},
			save: function(jsonStr) {
				var self = this;
				self.rawJson = jsonStr;
				
				// Guardar copia local de respaldo
				try {
					localStorage.setItem('""" + STORAGE_KEY + """', jsonStr);
				} catch(e) {}
				
				// Guardar en la nube de YouTube Playables si el SDK está presente
				if (window.ytgame && window.ytgame.game && typeof window.ytgame.game.saveData === 'function') {
					if (self.isLoaded) {
						window.ytgame.game.saveData(jsonStr).then(function() {
							console.log("[YouTube Playables] saveData() guardado en la nube correctamente.");
						}).catch(function(err) {
							console.error("[YouTube Playables] saveData() error:", err);
						});
					} else {
						// YouTube exige que loadData se resuelva antes de emitir saveData
						console.warn("[YouTube Playables] Esperando a que loadData() termine antes de emitir saveData()...");
						self.pendingCallbacks.push(function() {
							window.ytgame.game.saveData(jsonStr);
						});
					}
				}
			},
			notifyGameReady: function() {
				if (window.ytgame && window.ytgame.game && typeof window.ytgame.game.gameReady === 'function') {
					try {
						window.ytgame.game.gameReady();
						console.log("[YouTube Playables] gameReady() notificado con éxito.");
					} catch(e) {}
				}
			}
		};
		
		window._ytPlayablesSave.init();
	})();
	"""
	JavaScriptBridge.eval(js_init_code)

## Invocado desde JavaScript cuando YouTube Playables devuelve los datos de la nube
func _on_web_data_loaded(args: Array) -> void:
	_is_cloud_loaded = true
	if args.size() > 0 and args[0] != null:
		var raw_str: String = str(args[0]).strip_edges()
		if not raw_str.is_empty():
			_parse_and_apply_json(raw_str)
			save_loaded.emit(_current_gold)
			chips_loaded.emit(_current_chips)
			tickets_loaded.emit(_current_tickets)
			black_chips_loaded.emit(_current_black_chips)

## Notifica a YouTube Playables que el jugador puede interactuar en el juego
func notify_game_ready() -> void:
	if OS.has_feature("web"):
		var js_code := "if (window._ytPlayablesSave) window._ytPlayablesSave.notifyGameReady();"
		JavaScriptBridge.eval(js_code)

## Devuelve la cantidad de oro guardada en memoria
func get_saved_gold() -> int:
	return _current_gold

## Devuelve la cantidad de fichas guardada en memoria
func get_saved_chips() -> int:
	return _current_chips

## Devuelve la cantidad de tickets guardada en memoria
func get_saved_tickets() -> int:
	return _current_tickets

## Devuelve la cantidad de fichas negras guardada en memoria
func get_saved_black_chips() -> int:
	return _current_black_chips

## Devuelve la cantidad de oro guardada en el baúl
func get_saved_vault_gold() -> int:
	return _current_vault_gold

## Carga y devuelve la cantidad de oro guardada (sincrónico inicial)
func load_saved_gold() -> int:
	if OS.has_feature("web"):
		var js_check := "(window._ytPlayablesSave && window._ytPlayablesSave.isLoaded) ? window._ytPlayablesSave.rawJson : '__NOT_YET__'"
		var result = JavaScriptBridge.eval(js_check)
		if result != null and str(result) != "__NOT_YET__":
			_parse_and_apply_json(str(result))
			return _current_gold
			
	_load_local_data()
	return _current_gold

## Carga y devuelve la cantidad de oro en el baúl (sincrónico inicial)
func load_saved_vault_gold() -> int:
	if OS.has_feature("web"):
		var js_check := "(window._ytPlayablesSave && window._ytPlayablesSave.isLoaded) ? window._ytPlayablesSave.rawJson : '__NOT_YET__'"
		var result = JavaScriptBridge.eval(js_check)
		if result != null and str(result) != "__NOT_YET__":
			_parse_and_apply_json(str(result))
			return _current_vault_gold
			
	_load_local_data()
	return _current_vault_gold

## Carga y devuelve la cantidad de fichas guardada (sincrónico inicial)
func load_saved_chips() -> int:
	if OS.has_feature("web"):
		var js_check := "(window._ytPlayablesSave && window._ytPlayablesSave.isLoaded) ? window._ytPlayablesSave.rawJson : '__NOT_YET__'"
		var result = JavaScriptBridge.eval(js_check)
		if result != null and str(result) != "__NOT_YET__":
			_parse_and_apply_json(str(result))
			return _current_chips
			
	_load_local_data()
	return _current_chips

## Carga y devuelve la cantidad de tickets guardada (sincrónico inicial)
func load_saved_tickets() -> int:
	if OS.has_feature("web"):
		var js_check := "(window._ytPlayablesSave && window._ytPlayablesSave.isLoaded) ? window._ytPlayablesSave.rawJson : '__NOT_YET__'"
		var result = JavaScriptBridge.eval(js_check)
		if result != null and str(result) != "__NOT_YET__":
			_parse_and_apply_json(str(result))
			return _current_tickets
			
	_load_local_data()
	return _current_tickets

## Carga y devuelve la cantidad de fichas negras guardada (sincrónico inicial)
func load_saved_black_chips() -> int:
	if OS.has_feature("web"):
		var js_check := "(window._ytPlayablesSave && window._ytPlayablesSave.isLoaded) ? window._ytPlayablesSave.rawJson : '__NOT_YET__'"
		var result = JavaScriptBridge.eval(js_check)
		if result != null and str(result) != "__NOT_YET__":
			_parse_and_apply_json(str(result))
			return _current_black_chips
			
	_load_local_data()
	return _current_black_chips

## Guarda la cantidad total de oro del jugador
func save_gold(gold_amount: int) -> void:
	_current_gold = maxi(0, gold_amount)
	_persist_data()
	save_saved.emit(_current_gold)
	print("[SaveManager] Oro total guardado: ", _current_gold)

## Guarda la cantidad de oro guardada en el baúl
func save_vault_gold(vault_amount: int) -> void:
	_current_vault_gold = maxi(0, vault_amount)
	_persist_data()
	print("[SaveManager] Oro en baúl guardado: ", _current_vault_gold)

## Guarda la cantidad total de fichas del jugador
func save_chips(chips_amount: int) -> void:
	_current_chips = maxi(0, chips_amount)
	_persist_data()
	print("[SaveManager] Fichas totales guardadas: ", _current_chips)

## Guarda la cantidad total de tickets del jugador
func save_tickets(tickets_amount: int) -> void:
	_current_tickets = maxi(0, tickets_amount)
	_persist_data()
	print("[SaveManager] Tickets totales guardados: ", _current_tickets)

## Guarda la cantidad total de fichas negras del jugador
func save_black_chips(black_chips_amount: int) -> void:
	_current_black_chips = maxi(0, black_chips_amount)
	_persist_data()
	print("[SaveManager] Fichas negras totales guardadas: ", _current_black_chips)

## Guarda ambas monedas en una sola operación
func save_all_currency(gold_amount: int, chips_amount: int) -> void:
	_current_gold = maxi(0, gold_amount)
	_current_chips = maxi(0, chips_amount)
	_persist_data()
	save_saved.emit(_current_gold)

## Métodos de gestión de skins
func get_unlocked_skins() -> Array[String]:
	return _unlocked_skins.duplicate()

func is_skin_unlocked(skin_id: String) -> bool:
	if skin_id == "spr_player_00":
		return true
	return _unlocked_skins.has(skin_id)

func unlock_skin(skin_id: String) -> bool:
	if not _unlocked_skins.has(skin_id):
		_unlocked_skins.append(skin_id)
		_persist_data()
		skin_unlocked.emit(skin_id)
		print("[SaveManager] Aspecto desbloqueado: ", skin_id)
		return true
	return false

func get_equipped_skin() -> String:
	return _equipped_skin

func set_equipped_skin(skin_id: String) -> void:
	_equipped_skin = skin_id
	_persist_data()
	skin_equipped.emit(skin_id)
	print("[SaveManager] Aspecto equipado: ", skin_id)

## Métodos de gestión de Drone (Mascota)
func get_unlocked_drones() -> Array[String]:
	return _unlocked_drones.duplicate()

func is_drone_unlocked(drone_id: String) -> bool:
	if drone_id == "drone_none" or drone_id == "drone_mini_shooter" or drone_id == "drone_mini_bull" or drone_id == "drone_mini_mage" or drone_id == "drone_mini_gunner" or drone_id == "drone_mini_freezer" or drone_id == "drone_mini_explosive":
		return true
	return _unlocked_drones.has(drone_id)

func unlock_drone(drone_id: String) -> bool:
	if not _unlocked_drones.has(drone_id):
		_unlocked_drones.append(drone_id)
		_persist_data()
		drone_unlocked.emit(drone_id)
		print("[SaveManager] Drone desbloqueado: ", drone_id)
		return true
	return false

func get_equipped_drone() -> String:
	return _equipped_drone

func set_equipped_drone(drone_id: String) -> void:
	_equipped_drone = drone_id
	_persist_data()
	drone_equipped.emit(drone_id)
	print("[SaveManager] Drone equipado: ", drone_id)

## Métodos de gestión de Estela (Trail / Partículas)
func get_unlocked_stelas() -> Array[String]:
	return _unlocked_stelas.duplicate()

func is_stela_unlocked(stela_id: String) -> bool:
	if stela_id == "stela_none":
		return true
	return _unlocked_stelas.has(stela_id)

func unlock_stela(stela_id: String) -> bool:
	if not _unlocked_stelas.has(stela_id):
		_unlocked_stelas.append(stela_id)
		_persist_data()
		stela_unlocked.emit(stela_id)
		print("[SaveManager] Estela desbloqueada: ", stela_id)
		return true
	return false

func get_equipped_stela() -> String:
	return _equipped_stela

func set_equipped_stela(stela_id: String) -> void:
	_equipped_stela = stela_id
	_persist_data()
	stela_equipped.emit(stela_id)
	print("[SaveManager] Estela equipada: ", stela_id)

## Métodos de gestión de Proyectil (Variante)
func get_unlocked_projectiles() -> Array[String]:
	return _unlocked_projectiles.duplicate()

func is_projectile_unlocked(proj_id: String) -> bool:
	if proj_id == "proj_default":
		return true
	return _unlocked_projectiles.has(proj_id)

func unlock_projectile(proj_id: String) -> bool:
	if not _unlocked_projectiles.has(proj_id):
		_unlocked_projectiles.append(proj_id)
		_persist_data()
		projectile_unlocked.emit(proj_id)
		print("[SaveManager] Proyectil desbloqueado: ", proj_id)
		return true
	return false

func get_equipped_projectile() -> String:
	return _equipped_projectile

func set_equipped_projectile(proj_id: String) -> void:
	_equipped_projectile = proj_id
	_persist_data()
	projectile_equipped.emit(proj_id)
	print("[SaveManager] Proyectil equipado: ", proj_id)

## Métodos Debug de cosméticos (Alt + Y)
func has_any_unlocked_cosmetics() -> bool:
	for s in _unlocked_skins:
		if s != "spr_player_00":
			return true
	for st in _unlocked_stelas:
		if st != "stela_none":
			return true
	for pr in _unlocked_projectiles:
		if pr != "proj_default":
			return true
	return false

func unlock_all_cosmetics() -> void:
	for s in SkinManager.get_all_skins():
		var sid: String = s.get("id", "")
		if sid != "" and not _unlocked_skins.has(sid):
			_unlocked_skins.append(sid)
			skin_unlocked.emit(sid)

	for st in StelaManager.get_all_stelas():
		var st_id: String = st.get("id", "")
		if st_id != "" and not _unlocked_stelas.has(st_id):
			_unlocked_stelas.append(st_id)
			stela_unlocked.emit(st_id)

	var all_drones: Array[String] = [
		"drone_none", "drone_mini_shooter", "drone_mini_bull",
		"drone_mini_mage", "drone_mini_gunner", "drone_mini_freezer", "drone_mini_explosive"
	]
	for d_id in all_drones:
		if not _unlocked_drones.has(d_id):
			_unlocked_drones.append(d_id)
			drone_unlocked.emit(d_id)

	for pr_id in ["proj_default", "proj_red"]:
		if not _unlocked_projectiles.has(pr_id):
			_unlocked_projectiles.append(pr_id)
			projectile_unlocked.emit(pr_id)

	_persist_data()
	print("[SaveManager] Todos los cosméticos desbloqueados.")

func lock_all_cosmetics() -> void:
	_unlocked_skins = ["spr_player_00"]
	_unlocked_stelas = ["stela_none"]
	_unlocked_projectiles = ["proj_default"]

	if _equipped_skin != "spr_player_00":
		_equipped_skin = "spr_player_00"
		skin_equipped.emit(_equipped_skin)
	if _equipped_stela != "stela_none":
		_equipped_stela = "stela_none"
		stela_equipped.emit(_equipped_stela)
	if _equipped_projectile != "proj_default":
		_equipped_projectile = "proj_default"
		projectile_equipped.emit(_equipped_projectile)

	_persist_data()
	print("[SaveManager] Cosméticos bloqueados (reiniciados a predeterminados).")

## Métodos de gestión de Pack Diario
func get_last_daily_pack_timestamp() -> int:
	return _last_daily_pack_timestamp

func get_daily_pack_remaining_seconds() -> int:
	if _last_daily_pack_timestamp <= 0:
		return 0
	var now: int = int(Time.get_unix_time_from_system())
	var elapsed: int = now - _last_daily_pack_timestamp
	var cooldown: int = 8 * 3600 # 8 horas = 28800 segundos
	if elapsed >= cooldown:
		return 0
	return cooldown - elapsed

func claim_daily_pack() -> void:
	_last_daily_pack_timestamp = int(Time.get_unix_time_from_system())
	_persist_data()
	print("[SaveManager] Pack diario reclamado a timestamp: ", _last_daily_pack_timestamp)

func _persist_data() -> void:
	var data := {
		"gold": _current_gold,
		"chips": _current_chips,
		"tickets": _current_tickets,
		"black_chips": _current_black_chips,
		"vault_gold": _current_vault_gold,
		"unlocked_skins": _unlocked_skins,
		"equipped_skin": _equipped_skin,
		"unlocked_drones": _unlocked_drones,
		"equipped_drone": _equipped_drone,
		"unlocked_stelas": _unlocked_stelas,
		"equipped_stela": _equipped_stela,
		"unlocked_projectiles": _unlocked_projectiles,
		"equipped_projectile": _equipped_projectile,
		"last_daily_pack": _last_daily_pack_timestamp,
		"version": 3,
		"timestamp": Time.get_unix_time_from_system()
	}
	var json_str := JSON.stringify(data)
	
	# 1. Guardar en Web (YouTube Playables / localStorage)
	if OS.has_feature("web"):
		var safe_json := json_str.replace("\\", "\\\\").replace("'", "\\'")
		var js_save := "if (window._ytPlayablesSave) window._ytPlayablesSave.save('" + safe_json + "');"
		JavaScriptBridge.eval(js_save)
	
	# 2. Guardar en archivo local (user://save_data.json)
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(json_str)
		file.close()

func _load_local_data() -> void:
	if not FileAccess.file_exists(SAVE_FILE_PATH):
		return
	var file := FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	if file:
		var content := file.get_as_text()
		file.close()
		_parse_and_apply_json(content)

func _parse_and_apply_json(json_str: String) -> void:
	if json_str.is_empty():
		return
	var parsed = JSON.parse_string(json_str)
	if parsed is Dictionary:
		var raw_gold: int = maxi(0, int(parsed["gold"])) if parsed.has("gold") else 0
		var raw_vault: int = maxi(0, int(parsed["vault_gold"])) if parsed.has("vault_gold") else 0
		
		# Las monedas guardadas pertenecen al baúl para no exponerlas al peligro de la run ni
		# mostrarlas en la casilla de monedas del bolsillo en el HUD.
		# Si existe oro guardado de partidas previas y el baúl estaba en 0 (o no existía la clave),
		# se traslada de forma segura al baúl:
		if (not parsed.has("vault_gold") or raw_vault == 0) and raw_gold > 0:
			_current_vault_gold = raw_gold
			_current_gold = 0
			_persist_data()
		else:
			_current_vault_gold = raw_vault
			_current_gold = raw_gold
			
		print("[SaveManager] Datos de oro cargados - Baúl: %d, Bolsillo: %d" % [_current_vault_gold, _current_gold])
		vault_gold_loaded.emit(_current_vault_gold)
		
		if parsed.has("chips"):
			_current_chips = maxi(0, int(parsed["chips"]))
			print("[SaveManager] Fichas cargadas: %d" % _current_chips)
			chips_loaded.emit(_current_chips)
		else:
			_current_chips = 0
			
		if parsed.has("tickets"):
			_current_tickets = maxi(0, int(parsed["tickets"]))
			print("[SaveManager] Tickets cargados: %d" % _current_tickets)
			tickets_loaded.emit(_current_tickets)
		else:
			_current_tickets = 0

		if parsed.has("black_chips"):
			_current_black_chips = maxi(0, int(parsed["black_chips"]))
			print("[SaveManager] Fichas negras cargadas: %d" % _current_black_chips)
			black_chips_loaded.emit(_current_black_chips)
		else:
			_current_black_chips = 0

		if parsed.has("unlocked_skins"):
			var skins_val = parsed["unlocked_skins"]
			if skins_val is Array:
				_unlocked_skins.clear()
				for s in skins_val:
					_unlocked_skins.append(str(s))
				if not _unlocked_skins.has("spr_player_00"):
					_unlocked_skins.append("spr_player_00")
				print("[SaveManager] Aspectos desbloqueados cargados: ", _unlocked_skins)
		if parsed.has("equipped_skin"):
			var eq_skin: String = str(parsed["equipped_skin"])
			_equipped_skin = eq_skin if is_skin_unlocked(eq_skin) else "spr_player_00"
			print("[SaveManager] Aspecto equipado cargado: ", _equipped_skin)

		if parsed.has("unlocked_drones"):
			var d_val = parsed["unlocked_drones"]
			if d_val is Array:
				_unlocked_drones.clear()
				for d in d_val:
					_unlocked_drones.append(str(d))
				if not _unlocked_drones.has("drone_none"):
					_unlocked_drones.append("drone_none")
				if not _unlocked_drones.has("drone_mini_shooter"):
					_unlocked_drones.append("drone_mini_shooter")
				if not _unlocked_drones.has("drone_mini_bull"):
					_unlocked_drones.append("drone_mini_bull")
				if not _unlocked_drones.has("drone_mini_mage"):
					_unlocked_drones.append("drone_mini_mage")
				if not _unlocked_drones.has("drone_mini_gunner"):
					_unlocked_drones.append("drone_mini_gunner")
				if not _unlocked_drones.has("drone_mini_freezer"):
					_unlocked_drones.append("drone_mini_freezer")
				if not _unlocked_drones.has("drone_mini_explosive"):
					_unlocked_drones.append("drone_mini_explosive")
		if parsed.has("equipped_drone"):
			_equipped_drone = str(parsed["equipped_drone"])

		if parsed.has("unlocked_stelas"):
			var st_val = parsed["unlocked_stelas"]
			if st_val is Array:
				_unlocked_stelas.clear()
				for s in st_val:
					_unlocked_stelas.append(str(s))
				if not _unlocked_stelas.has("stela_none"):
					_unlocked_stelas.append("stela_none")

		# Migración a versión 3: inhabilitar por defecto todas las estelas seleccionables incluso la que se tenía
		var save_ver: int = int(parsed.get("version", 1))
		if save_ver < 3:
			_unlocked_stelas = ["stela_none"]
			_equipped_stela = "stela_none"
		elif parsed.has("equipped_stela"):
			var eq_stela: String = str(parsed["equipped_stela"])
			if is_stela_unlocked(eq_stela):
				_equipped_stela = eq_stela
			else:
				_equipped_stela = "stela_none"

		if parsed.has("unlocked_projectiles"):
			var pr_val = parsed["unlocked_projectiles"]
			if pr_val is Array:
				_unlocked_projectiles.clear()
				for p in pr_val:
					_unlocked_projectiles.append(str(p))
				if not _unlocked_projectiles.has("proj_default"):
					_unlocked_projectiles.append("proj_default")
		if parsed.has("equipped_projectile"):
			_equipped_projectile = str(parsed["equipped_projectile"])

		if parsed.has("last_daily_pack"):
			_last_daily_pack_timestamp = int(parsed["last_daily_pack"])
			print("[SaveManager] Último pack diario cargado: ", _last_daily_pack_timestamp)
