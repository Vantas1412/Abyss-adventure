extends Node

## SoundManager
## Gestor integral de audio para efectos de sonido (SFX) y música (BGM).
## Incluye protección anti-saturación de volumen (cooldowns dinámicos, limitación de polifonía
## y limitador DSP en el bus Master) y balance de decibelios entre efectos.

const SFX_PATHS: Dictionary = {
	"hit": "res://audio/sfx/323707__reitanna__ooh.wav",
	"explosion": "res://audio/sfx/402006__eardeer__explosion_high_to_low_1.wav",
	"fuse_beep": "res://audio/sfx/450614__breviceps__8-bit-collect-sound-timer-countdown.wav",
	"coin": "res://audio/sfx/734247__noisyredfox__coins3.ogg",
	"shoot": "res://audio/sfx/759830__noisyredfox__whoop2.ogg",
	"card": "res://audio/sfx/817551__silverdubloons__pickupcard05.wav",
	"victory": "res://audio/sfx/730339__sircartaux__old-school-brass-stab.mp3",
	"roulette_spin": "res://audio/sfx/482663__joao_janz__roulette-wheel-spin-loop-1_1.wav",
	"projectile_hit": "res://audio/sfx/569679__marokki__plop-effect.wav",
	"hazard_warning": "res://audio/sfx/audley_fergine-warning-alarm-loop-1-279206.mp3",
	"shop_buy": "res://audio/sfx/u_byub5wd934-cashier-quotka-chingquot-sound-effect-129698.mp3",
	"laser": "res://audio/sfx/laser.mp3",
	"robot_1": "res://audio/sfx/robot_1.wav",
	"robot_2": "res://audio/sfx/robot_2.wav",
	"robot_reload": "res://audio/sfx/robot_reload.wav",
	"enemy_hit_1": "res://audio/sfx/enemy_hit_1.wav",
	"enemy_hit_2": "res://audio/sfx/enemy_hit_2.wav",
	"enemy_hit_3": "res://audio/sfx/enemy_hit_3.wav",
	"enemy_attack": "res://audio/sfx/enemy_attack.wav",
	"222062__waveplaysfx__perc-metallic-robot-perc": "res://audio/sfx/enemy_attack.wav",
}

## Volúmenes calibrados en dB para nivelar todos los efectos y evitar que unos opaquen a otros
const BASE_VOLUMES_DB: Dictionary = {
	"hit": -3.5,
	"explosion": -5.0,
	"fuse_beep": -6.5,
	"coin": -4.5,
	"shoot": -7.0,
	"card": -3.0,
	"victory": -5.5,
	"roulette_spin": -8.0,
	"click": -4.0,
	"projectile_hit": -3.5,
	"hazard_warning": -13.0,
	"shop_buy": -3.5,
	"laser": 2.0,
	"robot_1": -2.5,
	"robot_2": -2.5,
	"robot_reload": 1.0,
	"enemy_hit_1": 3.5,
	"enemy_hit_2": 3.5,
	"enemy_hit_3": 3.5,
	"enemy_attack": -2.0,
	"222062__waveplaysfx__perc-metallic-robot-perc": -2.0,
}

## Cooldowns mínimos por efecto (en segundos) para evitar acumulación rápida y saturación sonora
const COOLDOWNS_SEC: Dictionary = {
	"shoot": 0.055,       # Evita saturar con proyectiles simultáneos o alta cadencia
	"coin": 0.045,        # Evita picos bruscos al absorber múltiples monedas a la vez
	"hit": 0.12,          # Evita acumulación en frames consecutivos de daño
	"fuse_beep": 0.10,    # Conteo limpio sin solapamientos
	"explosion": 0.08,    # Explosiones múltiples consecutivas
	"card": 0.05,         # Volteo rápido de cartas
	"victory": 0.30,      # Fanfarria triunfal sin duplicados
	"click": 0.04,
	"projectile_hit": 0.035,
	"hazard_warning": 0.5,
	"shop_buy": 0.1,
	"laser": 0.06,
	"robot_1": 0.05,
	"robot_2": 0.05,
	"robot_reload": 0.07,
	"enemy_hit_1": 0.04,
	"enemy_hit_2": 0.04,
	"enemy_hit_3": 0.04,
	"enemy_attack": 0.02,
	"222062__waveplaysfx__perc-metallic-robot-perc": 0.02,
}

## Máximo número de reproducciones simultáneas permitidas por tipo de sonido
const MAX_CONCURRENT: Dictionary = {
	"shoot": 2,
	"coin": 3,
	"hit": 2,
	"fuse_beep": 2,
	"explosion": 2,
	"card": 2,
	"victory": 1,
	"click": 2,
	"projectile_hit": 4,
	"hazard_warning": 1,
	"shop_buy": 2,
	"laser": 3,
	"robot_1": 3,
	"robot_2": 3,
	"robot_reload": 3,
	"enemy_hit_1": 3,
	"enemy_hit_2": 3,
	"enemy_hit_3": 3,
	"enemy_attack": 6,
	"222062__waveplaysfx__perc-metallic-robot-perc": 6,
}

signal sfx_mute_changed(is_muted: bool)
signal music_mute_changed(is_muted: bool)
signal sfx_volume_changed(volume: float)
signal music_volume_changed(volume: float)
signal vibration_toggled(is_enabled: bool)

var sfx_muted: bool = false
var music_muted: bool = false
var sfx_volume: float = 1.0
var music_volume: float = 1.0
var vibration_enabled: bool = true
var _last_vibration_time: float = -999.0
const MIN_VIBRATION_COOLDOWN_SEC: float = 0.04

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
const POOL_SIZE: int = 12

var _last_play_time: Dictionary = {}
var _coin_streak_count: int = 0
var _last_coin_time: float = -999.0
var _last_enemy_pre_attack_time: float = -999.0

# Reproductor dedicado con control de fundido para el loop de ruleta
var _roulette_player: AudioStreamPlayer = null
var _roulette_tween: Tween = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_audio_settings()
	_setup_audio_bus_limiter()
	_init_player_pool()
	_init_roulette_player()
	_load_all_sounds()
	_init_music_system()
	_update_music_volumes(true)

## Configura un limitador en tiempo real en el bus Master para prevenir distorsión/clipping
func _setup_audio_bus_limiter() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var has_limiter: bool = false
		for i in range(AudioServer.get_bus_effect_count(master_idx)):
			if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var limiter := AudioEffectLimiter.new()
			limiter.ceiling_db = -1.0
			limiter.threshold_db = -2.5
			limiter.soft_clip_db = -1.5
			AudioServer.add_bus_effect(master_idx, limiter)

func _init_player_pool() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		p.set_meta("sound_type", "")
		add_child(p)
		_players.append(p)

func _init_roulette_player() -> void:
	_roulette_player = AudioStreamPlayer.new()
	_roulette_player.bus = "Master"
	_roulette_player.volume_db = -80.0
	add_child(_roulette_player)

func _load_all_sounds() -> void:
	for sname in SFX_PATHS:
		var path: String = SFX_PATHS[sname]
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is AudioStream:
				stream = res
		if stream == null and FileAccess.file_exists(path):
			if path.ends_with(".mp3"):
				var f = FileAccess.open(path, FileAccess.READ)
				if f:
					var s = AudioStreamMP3.new()
					s.data = f.get_buffer(f.get_length())
					f.close()
					stream = s
			elif path.ends_with(".wav"):
				stream = _load_raw_wav(path)
		if stream != null:
			_streams[sname] = stream
		else:
			push_warning("SoundManager: no se encontró archivo SFX para '%s' en %s" % [sname, path])
			
	# Generar sonido sintético auxiliar para clics de interfaz
	_streams["click"] = _synth_click()
	
	# Asegurar que el reproductor de ruleta tenga su stream listo
	if _streams.has("roulette_spin"):
		_roulette_player.stream = _streams["roulette_spin"]

func _load_raw_wav(path: String) -> AudioStreamWAV:
	var f = FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var bytes = f.get_buffer(f.get_length())
	f.close()
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	
	var pos = 12
	var channels = 1
	var sample_rate = 44100
	var bits_per_sample = 16
	var data_bytes: PackedByteArray = PackedByteArray()
	
	while pos < bytes.size() - 8:
		var chunk_id = bytes.slice(pos, pos + 4).get_string_from_ascii()
		var chunk_size = bytes.decode_u32(pos + 4)
		pos += 8
		if chunk_id == "fmt ":
			channels = bytes.decode_u16(pos + 2)
			sample_rate = bytes.decode_u32(pos + 4)
			bits_per_sample = bytes.decode_u16(pos + 14)
		elif chunk_id == "data":
			data_bytes = bytes.slice(pos, pos + chunk_size)
			break
		pos += chunk_size
		if chunk_size % 2 == 1:
			pos += 1
			
	if data_bytes.is_empty():
		return null
		
	var stream = AudioStreamWAV.new()
	stream.data = data_bytes
	stream.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = sample_rate
	stream.stereo = (channels == 2)
	return stream

func _get_available_player(sname: String = "") -> AudioStreamPlayer:
	# 1. Buscar reproductor inactivo
	for p in _players:
		if not p.playing:
			return p
	
	# 2. Si todos están ocupados, reutilizar uno que esté reproduciendo el mismo sonido
	if sname != "":
		for p in _players:
			if p.get_meta("sound_type", "") == sname:
				return p
				
	# 3. Fallback al primer reproductor
	return _players[0]

func _can_play_sound(sname: String, now: float) -> bool:
	# Chequeo de cooldown anti-saturación
	var min_cd: float = COOLDOWNS_SEC.get(sname, 0.0)
	if min_cd > 0.0:
		var last_t: float = _last_play_time.get(sname, -999.0)
		if (now - last_t) < min_cd:
			return false
			
	# Chequeo de polifonía máxima simultánea
	var max_active: int = MAX_CONCURRENT.get(sname, 4)
	var active_count: int = 0
	for p in _players:
		if p.playing and p.get_meta("sound_type", "") == sname:
			active_count += 1
			if active_count >= max_active:
				return false
				
	return true

func play_sound(sname: String, pitch_scale: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if sfx_muted or sfx_volume <= 0.001:
		return
	if not _streams.has(sname) or _streams[sname] == null:
		return
		
	var now: float = Time.get_ticks_msec() / 1000.0
	if not _can_play_sound(sname, now):
		return
		
	_last_play_time[sname] = now
	
	var base_vol: float = BASE_VOLUMES_DB.get(sname, 0.0)
	var vol_scale_db: float = linear_to_db(sfx_volume)
	var target_vol: float = base_vol + volume_offset_db + vol_scale_db
	
	var player := _get_available_player(sname)
	player.stream = _streams[sname]
	player.pitch_scale = pitch_scale
	player.volume_db = target_vol
	player.set_meta("sound_type", sname)
	player.play()

## ====================================================================
## MÉTODOS DE REPRODUCCIÓN ESPECÍFICOS
## ====================================================================

## Sonido al recibir daño el personaje (323707__reitanna__ooh)
func play_hit() -> void:
	play_sound("hit", randf_range(0.96, 1.05))

## Sonido de impacto de proyectil contra enemigo (569679__marokki__plop-effect)
func play_projectile_hit() -> void:
	play_sound("projectile_hit", randf_range(0.92, 1.12), 0.0)

## Sonido al recibir daño los enemigos (enemy_hit_1, enemy_hit_2, enemy_hit_3)
func play_enemy_hit() -> void:
	var sname: String = "enemy_hit_%d" % randi_range(1, 3)
	play_sound(sname, randf_range(0.95, 1.05))

## Sonido de disparo láser para el enemigo y mascota mago (laser.mp3)
## Mascotas: tono normal (0.96 a 1.05). Enemigos: levemente ralentizado (0.80 a 0.88).
func play_laser(is_enemy: bool = false) -> void:
	var pitch: float = randf_range(0.80, 0.88) if is_enemy else randf_range(0.96, 1.05)
	play_sound("laser", pitch)

## Sonido de acción para enemigos y mascotas (robot_1 / robot_2)
## Mascotas: tono normal (0.96 a 1.05). Enemigos: levemente ralentizado (0.78 a 0.86).
func play_robot_action(is_enemy: bool = false, variant: int = 0) -> void:
	var sname: String = "robot_1"
	if variant == 1:
		sname = "robot_1"
	elif variant == 2:
		sname = "robot_2"
	else:
		sname = "robot_1" if randf() < 0.5 else "robot_2"
	var pitch: float = randf_range(0.78, 0.86) if is_enemy else randf_range(0.96, 1.05)
	play_sound(sname, pitch)

## Sonido misceláneo de recarga / preparación para enemigos, drones, etc. (robot_reload.wav)
## Mascotas: tono normal (0.96 a 1.05).
## Enemigos: levemente ralentizado (0.80 a 0.88), volumen atenuado (-6.5 dB) y baja frecuencia para no saturar.
func play_robot_reload(is_enemy: bool = false) -> void:
	if is_enemy:
		var now: float = Time.get_ticks_msec() / 1000.0
		if (now - _last_enemy_pre_attack_time) < 0.9 or randf() > 0.40:
			return
		_last_enemy_pre_attack_time = now
		var pitch: float = randf_range(0.80, 0.88)
		play_sound("robot_reload", pitch, -6.5)
	else:
		var pitch: float = randf_range(0.96, 1.05)
		play_sound("robot_reload", pitch)

## Sonido de ataque para enemigos (enemy_attack.wav)
func play_enemy_attack() -> void:
	play_sound("enemy_attack", randf_range(0.92, 1.08))

## Sonido de explosión del enemigo explosivo (402006__eardeer__explosion_high_to_low_1)
func play_explosion() -> void:
	play_sound("explosion", randf_range(0.94, 1.04))
	vibrate_heavy()

## Impacto de meteoro en peligro ambiental (atenuado considerablemente)
func play_meteor() -> void:
	play_sound("explosion", randf_range(0.85, 1.02), -15.0)

## Conteo/mecha rítmica del enemigo explosivo (450614__breviceps__8-bit-collect-sound-timer-countdown)
func play_fuse_beep(pulse_idx: int = 0) -> void:
	var pitch: float = 1.0 + float(pulse_idx) * 0.12
	play_sound("fuse_beep", pitch)

## Sonido al recolectar oro (734247__noisyredfox__coins3)
## Posee racha ascendente de tono y protección anti-saturación en absorciones múltiples
func play_coin() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_coin_time < 0.28:
		_coin_streak_count = mini(_coin_streak_count + 1, 6)
	else:
		_coin_streak_count = 0
	_last_coin_time = now
	
	var pitch: float = 1.0 + float(_coin_streak_count) * 0.04
	play_sound("coin", pitch)

## Sonido de disparo del jugador (759830__noisyredfox__whoop2)
func play_shoot() -> void:
	play_sound("shoot", randf_range(0.95, 1.05))

## Sonido para el juego de cartas al voltear o escoger carta (817551__silverdubloons__pickupcard05)
func play_card() -> void:
	play_sound("card", randf_range(0.97, 1.06))

## Fanfarria al despejar sala, ganar ruleta, ganar poker o minibono (730339__sircartaux__old-school-brass-stab)
func play_victory() -> void:
	play_sound("victory", 1.0)
	vibrate_success()

## Alerta sonora de peligro ambiental (audley_fergine-warning-alarm-loop-1-279206)
func play_hazard_warning() -> void:
	play_sound("hazard_warning", 1.0)

## Sonido de caja registradora al comprar en la tienda (u_byub5wd934-cashier-quotka-chingquot-sound-effect-129698)
func play_shop_buy() -> void:
	play_sound("shop_buy", 1.0)

## Inicia el sonido en loop del giro de la ruleta (482663__joao_janz__roulette-wheel-spin-loop-1_1)
func start_roulette_spin() -> void:
	if sfx_muted or sfx_volume <= 0.001:
		return
	if not _roulette_player or not _streams.has("roulette_spin"):
		return
	if _roulette_tween and _roulette_tween.is_valid():
		_roulette_tween.kill()
		
	var base_db: float = BASE_VOLUMES_DB.get("roulette_spin", -8.0)
	var target_db: float = base_db + linear_to_db(sfx_volume)
	if not _roulette_player.playing:
		_roulette_player.volume_db = -32.0
		_roulette_player.play()
		
	_roulette_tween = create_tween()
	_roulette_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_roulette_tween.tween_property(_roulette_player, "volume_db", target_db, 0.14)

## Detiene suavemente el giro de la ruleta
func stop_roulette_spin() -> void:
	if not _roulette_player or not _roulette_player.playing:
		return
	if _roulette_tween and _roulette_tween.is_valid():
		_roulette_tween.kill()
		
	_roulette_tween = create_tween()
	_roulette_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_roulette_tween.tween_property(_roulette_player, "volume_db", -40.0, 0.16)
	_roulette_tween.tween_callback(func():
		_roulette_player.stop()
		_roulette_player.volume_db = -80.0
	)

func play_click() -> void:
	play_sound("click", 1.0)
	vibrate_click()

## Sonido sintetizado corto para clics
func _synth_click() -> AudioStreamWAV:
	var sample_rate: int = 22050
	var duration: float = 0.04
	var total_samples: int = int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total_samples * 2)
	
	for i in range(total_samples):
		var t: float = float(i) / float(sample_rate)
		var freq: float = 800.0 - t * 6000.0
		var tone: float = sin(TAU * freq * t)
		var env: float = 1.0 - (float(i) / float(total_samples))
		var amp: float = tone * env * 0.35
		var int_val: int = int(clamp(amp * 32767.0, -32768.0, 32767.0))
		data.encode_s16(i * 2, int_val)
		
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = data
	return wav

## ====================================================================
## SISTEMA DE MÚSICA DE FONDO (BGM)
## ====================================================================

var _normal_music_player: AudioStreamPlayer = null
var _hazard_music_player: AudioStreamPlayer = null
var _normal_music_playlist: Array[AudioStream] = []
var _current_normal_track_idx: int = 0
var _hazard_music_stream: AudioStream = null

var _normal_music_tween: Tween = null
var _hazard_music_tween: Tween = null

var _is_in_lobby: bool = true
var _is_low_enemies: bool = false
var _current_active_music: String = "" # "normal" o "hazard"
var _last_playback_pos: float = 0.0 # Posición continua guardada para evitar reinicios en navegador Web

func _process(_delta: float) -> void:
	if _normal_music_player and _normal_music_player.playing:
		var pos: float = _normal_music_player.get_playback_position()
		if pos > 0.05:
			_last_playback_pos = pos

func is_normal_music_playing() -> bool:
	return _normal_music_player != null and _normal_music_player.playing

# 80% del nivel base = -1.94 dB (o 0.8 en factor lineal)
const BASE_MUSIC_LINEAR: float = 0.80
const LOBBY_MUSIC_LINEAR: float = 0.40 # Volumen bajo en el lobby
const LOW_ENEMIES_REDUCTION: float = 0.75 # Reducción leve cuando quedan 4 o menos enemigos

func _get_target_music_db(music_type: String = "normal") -> float:
	if music_muted or music_volume <= 0.001:
		return -80.0
	if music_type == "hazard":
		return linear_to_db(maxf(BASE_MUSIC_LINEAR * music_volume, 0.0001))
	
	var target_linear: float = BASE_MUSIC_LINEAR * music_volume
	if _is_in_lobby:
		target_linear = LOBBY_MUSIC_LINEAR * music_volume
	elif _is_low_enemies:
		target_linear = BASE_MUSIC_LINEAR * LOW_ENEMIES_REDUCTION * music_volume
	return linear_to_db(maxf(target_linear, 0.0001))

func _init_music_system() -> void:
	if ResourceLoader.exists("res://audio/music/Ethernight Club.mp3"):
		_normal_music_playlist.append(load("res://audio/music/Ethernight Club.mp3"))
	if ResourceLoader.exists("res://audio/music/Laser Groove.mp3"):
		_normal_music_playlist.append(load("res://audio/music/Laser Groove.mp3"))
	if ResourceLoader.exists("res://audio/music/Brain Dance.mp3"):
		_normal_music_playlist.append(load("res://audio/music/Brain Dance.mp3"))
		_hazard_music_stream = load("res://audio/music/Brain Dance.mp3")
		
	var initial_normal_db: float = _get_target_music_db("normal")
	
	_normal_music_player = AudioStreamPlayer.new()
	_normal_music_player.bus = "Master"
	# Inicializar de inmediato al volumen guardado para evitar el salto por defecto (0 dB) al boot
	_normal_music_player.volume_db = initial_normal_db
	if not _normal_music_playlist.is_empty():
		randomize()
		_current_normal_track_idx = randi() % _normal_music_playlist.size()
		_normal_music_player.stream = _normal_music_playlist[_current_normal_track_idx]
	add_child(_normal_music_player)
	_normal_music_player.finished.connect(func():
		_last_playback_pos = 0.0
		if _current_active_music == "normal":
			_play_next_normal_track()
	)
	
	_hazard_music_player = AudioStreamPlayer.new()
	_hazard_music_player.bus = "Master"
	_hazard_music_player.volume_db = -80.0
	_hazard_music_player.stream = _hazard_music_stream
	add_child(_hazard_music_player)
	_hazard_music_player.finished.connect(func():
		if _current_active_music == "hazard":
			_hazard_music_player.play()
	)

func _play_next_normal_track() -> void:
	if _normal_music_playlist.is_empty() or not _normal_music_player:
		return
	_last_playback_pos = 0.0
	_current_normal_track_idx = (_current_normal_track_idx + 1) % _normal_music_playlist.size()
	_normal_music_player.stream = _normal_music_playlist[_current_normal_track_idx]
	_normal_music_player.volume_db = _get_target_music_db("normal")
	_normal_music_player.play()

func set_low_volume_mode(is_low: bool) -> void:
	_is_in_lobby = is_low
	_update_music_volumes()

func play_normal_music(in_lobby: bool = false) -> void:
	_is_in_lobby = in_lobby
	_is_low_enemies = false
	
	# Si la música de peligro estaba sonando, la detenemos
	if _hazard_music_player and _hazard_music_player.playing:
		_hazard_music_player.stop()
		
	_current_active_music = "normal"
	
	if _normal_music_player:
		var target_db: float = _get_target_music_db("normal")
		if not _normal_music_player.playing:
			# Si estaba en pausa, se despausa y continúa desde donde quedó
			if _normal_music_player.stream_paused:
				_normal_music_player.volume_db = target_db
				_normal_music_player.stream_paused = false
			else:
				if not _normal_music_playlist.is_empty():
					_normal_music_player.stream = _normal_music_playlist[_current_normal_track_idx]
				_normal_music_player.volume_db = target_db
				if not music_muted and music_volume > 0.001:
					# Si se interrumpió por pico de carga en el navegador Web, reanudar desde su segundo exacto
					if _last_playback_pos > 0.5:
						_normal_music_player.play(_last_playback_pos)
					else:
						_normal_music_player.play()
		else:
			_normal_music_player.stream_paused = false
			_update_music_volumes()

func play_hazard_music() -> void:
	# El tema Brain Dance ahora forma parte de la lista de reproducción principal en bucle.
	# Ya no es exclusivo de los peligros ambientales, por lo que la música normal continúa en curso.
	play_normal_music(false)

func set_remaining_enemies_music(remaining: int) -> void:
	var should_reduce: bool = (remaining > 0 and remaining <= 4)
	if _is_low_enemies != should_reduce:
		_is_low_enemies = should_reduce
		_update_music_volumes()

func _update_music_volumes(immediate: bool = false) -> void:
	var normal_target_db: float = _get_target_music_db("normal")
	var hazard_target_db: float = _get_target_music_db("hazard")
	
	if _normal_music_player:
		if _normal_music_tween and _normal_music_tween.is_valid():
			_normal_music_tween.kill()
			_normal_music_tween = null
			
		if immediate or not _normal_music_player.playing:
			_normal_music_player.volume_db = normal_target_db
		else:
			_normal_music_tween = create_tween()
			_normal_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_normal_music_tween.tween_property(_normal_music_player, "volume_db", normal_target_db, 0.35)
			
	if _hazard_music_player:
		if _hazard_music_tween and _hazard_music_tween.is_valid():
			_hazard_music_tween.kill()
			_hazard_music_tween = null
			
		if immediate or not _hazard_music_player.playing:
			_hazard_music_player.volume_db = hazard_target_db
		else:
			_hazard_music_tween = create_tween()
			_hazard_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			_hazard_music_tween.tween_property(_hazard_music_player, "volume_db", hazard_target_db, 0.3)

## ====================================================================
## CONTROL DE SILENCIO (MUTE SFX / MÚSICA), VOLUMEN Y PERSISTENCIA
## ====================================================================

func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	_save_audio_settings()
	sfx_volume_changed.emit(sfx_volume)

func set_music_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	_update_music_volumes(true) # Actualización inmediata al mover el slider
	_save_audio_settings()
	music_volume_changed.emit(music_volume)

func toggle_sfx_mute() -> bool:
	set_sfx_muted(not sfx_muted)
	return sfx_muted

func set_sfx_muted(muted: bool) -> void:
	sfx_muted = muted
	if sfx_muted:
		for p in _players:
			if p.playing:
				p.stop()
		if _roulette_player and _roulette_player.playing:
			_roulette_player.stop()
	_save_audio_settings()
	sfx_mute_changed.emit(sfx_muted)

func toggle_music_mute() -> bool:
	set_music_muted(not music_muted)
	return music_muted

func set_music_muted(muted: bool) -> void:
	music_muted = muted
	_update_music_volumes(true) # Aplicar silencio de inmediato
	_save_audio_settings()
	music_mute_changed.emit(music_muted)

## ====================================================================
## CONTROL DE VIBRACIÓN HÁPTICA (MÓVILES)
## ====================================================================

func set_vibration_enabled(enabled: bool) -> void:
	vibration_enabled = enabled
	_save_audio_settings()
	vibration_toggled.emit(vibration_enabled)
	if vibration_enabled:
		vibrate(30, 0.4)

func toggle_vibration() -> bool:
	set_vibration_enabled(not vibration_enabled)
	return vibration_enabled

func vibrate(duration_ms: int = 40, amplitude: float = -1.0) -> void:
	if not vibration_enabled:
		return
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - _last_vibration_time < MIN_VIBRATION_COOLDOWN_SEC:
		return
	_last_vibration_time = now
	Input.vibrate_handheld(duration_ms, amplitude)

func vibrate_click() -> void:
	vibrate(20, 0.25)

func vibrate_light() -> void:
	vibrate(35, 0.4)

func vibrate_medium() -> void:
	vibrate(80, 0.7)

func vibrate_heavy() -> void:
	vibrate(130, 0.95)

func vibrate_death() -> void:
	vibrate(220, 1.0)

func vibrate_success() -> void:
	if not vibration_enabled:
		return
	vibrate(35, 0.5)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.09)
	tw.tween_callback(func():
		if vibration_enabled:
			Input.vibrate_handheld(65, 0.75)
	)

func _save_audio_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sfx_muted", sfx_muted)
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "vibration_enabled", vibration_enabled)
	cfg.save("user://audio_settings.cfg")

func _load_audio_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://audio_settings.cfg") == OK:
		sfx_muted = cfg.get_value("audio", "sfx_muted", false)
		music_muted = cfg.get_value("audio", "music_muted", false)
		sfx_volume = cfg.get_value("audio", "sfx_volume", 1.0)
		music_volume = cfg.get_value("audio", "music_volume", 1.0)
		vibration_enabled = cfg.get_value("audio", "vibration_enabled", true)
	else:
		vibration_enabled = true
