extends RefCounted
class_name CardManager

var card_stacks: Dictionary = {}

var card_defs: Dictionary = {
	# --- Comunes / Estándar ---
	"valerosa": {
		"id": "valerosa",
		"name": "Valerosa",
		"desc": "+1 vida máxima (máx. 3).",
		"rarity": "Común",
		"color": Color(0.9, 0.3, 0.35),
		"icon": "💖",
		"max_stacks": 3
	},
	"codiciosa": {
		"id": "codiciosa",
		"name": "Codiciosa",
		"desc": "+1 oro cada 6 bajas (-1 baja por nivel, mín. 2).",
		"rarity": "Común",
		"color": Color(1.0, 0.85, 0.2),
		"icon": "res://sprites/ui/Coin.png",
		"is_coin": true,
		"max_stacks": 5
	},
	"vampiresa": {
		"id": "vampiresa",
		"name": "Vampiresa",
		"desc": "+2% soltar corazón por baja.",
		"rarity": "Común",
		"color": Color(0.85, 0.15, 0.45),
		"icon": "🩸",
		"max_stacks": 10
	},
	"precisa": {
		"id": "precisa",
		"name": "Frenética",
		"desc": "+5% velocidad de ataque.",
		"rarity": "Común",
		"color": Color(0.25, 0.75, 1.0),
		"icon": "⚡",
		"max_stacks": 10
	},
	"furiosa": {
		"id": "furiosa",
		"name": "Dañina",
		"desc": "+1 daño de ataque.",
		"rarity": "Común",
		"color": Color(1.0, 0.4, 0.15),
		"icon": "🔥",
		"max_stacks": -1
	},
	"perforadora": {
		"id": "perforadora",
		"name": "Perforadora",
		"desc": "Proyectiles atraviesan +1 enemigo.",
		"rarity": "Común",
		"color": Color(0.9, 0.5, 0.2),
		"icon": "🗡️",
		"max_stacks": 5
	},
	"rebote": {
		"id": "rebote",
		"name": "Rebote",
		"desc": "Proyectiles rebotan +1 vez en muros.",
		"rarity": "Común",
		"color": Color(0.25, 0.85, 0.95),
		"icon": "🪃",
		"max_stacks": 4
	},
	"ligera": {
		"id": "ligera",
		"name": "Rápida",
		"desc": "+8% velocidad de movimiento.",
		"rarity": "Común",
		"color": Color(0.4, 0.9, 0.7),
		"icon": "👟",
		"max_stacks": 5
	},

	# --- Raras ---
	"entropica": {
		"id": "entropica",
		"name": "Entrópica",
		"desc": "+1 proyectil en arco.",
		"rarity": "RARA",
		"color": Color(0.85, 0.4, 1.0),
		"icon": "🌀",
		"max_stacks": -1
	},
	"suertuda": {
		"id": "suertuda",
		"name": "Suertuda",
		"desc": "+7% doble ruleta.",
		"rarity": "RARA",
		"color": Color(1.0, 0.75, 0.1),
		"icon": "🍀",
		"max_stacks": 3
	},
	"caotica": {
		"id": "caotica",
		"name": "Caótica",
		"desc": "+1 orbe arcano protector.",
		"rarity": "RARA",
		"color": Color(0.4, 0.9, 1.0),
		"icon": "🔮",
		"max_stacks": 5
	},
	"sabia": {
		"id": "sabia",
		"name": "Sabia",
		"desc": "+1 carta a elegir.",
		"rarity": "RARA",
		"color": Color(0.95, 0.85, 0.4),
		"icon": "📜",
		"max_stacks": 3
	},
	"impoluta": {
		"id": "impoluta",
		"name": "Explosiva",
		"desc": "Onda que daña, repele enemigos y proyectiles.",
		"rarity": "RARA",
		"color": Color(0.35, 0.95, 1.0),
		"icon": "💠",
		"max_stacks": 6 # Reduce cooldown de 10s hasta 5s (-1s por acumulación)
	},
	"asustadiza": {
		"id": "asustadiza",
		"name": "Etérea",
		"desc": "+1s invulnerabilidad tras golpe.",
		"rarity": "RARA",
		"color": Color(0.75, 0.55, 1.0),
		"icon": "👻",
		"max_stacks": 3
	},
	"radioactiva": {
		"id": "radioactiva",
		"name": "Radioactiva",
		"desc": "Aura tóxica daña enemigos.",
		"rarity": "RARA",
		"color": Color(0.45, 1.0, 0.25),
		"icon": "☢️",
		"max_stacks": 5
	},
	"defensiva": {
		"id": "defensiva",
		"name": "Defensiva",
		"desc": "+25% escudo inicial.",
		"rarity": "RARA",
		"color": Color(0.25, 0.72, 1.0),
		"icon": "🛡️",
		"max_stacks": 4
	},
	"magnetica": {
		"id": "magnetica",
		"name": "Magnética",
		"desc": "Atrae ítems del suelo al acercarte.",
		"rarity": "RARA",
		"color": Color(0.85, 0.35, 0.95),
		"icon": "🧲",
		"max_stacks": 5
	},

	# --- Bonos (Comunes) ---
	"bono_oro": {
		"id": "bono_oro",
		"name": "Bono Oro",
		"desc": "+1 de oro por cada 2 niveles avanzados según el nivel actual.",
		"rarity": "Bono",
		"color": Color(1.0, 0.88, 0.25),
		"icon": "res://sprites/ui/Coin.png",
		"is_coin": true,
		"max_stacks": -1
	},
	"bono_curacion": {
		"id": "bono_curacion",
		"name": "Bono Vida",
		"desc": "Restaura toda tu vida al máximo.",
		"rarity": "Bono",
		"color": Color(0.35, 1.0, 0.45),
		"icon": "💖",
		"max_stacks": -1
	},
	"bono_rerun": {
		"id": "bono_rerun",
		"name": "Rerun",
		"desc": "Cambia todas las opciones.",
		"rarity": "Bono",
		"color": Color(0.4, 0.8, 1.0),
		"icon": "🔄",
		"max_stacks": -1
	},
	"bono_escudo": {
		"id": "bono_escudo",
		"name": "Bono Escudo",
		"desc": "+2 escudos protectores (máx. 10).",
		"rarity": "Bono",
		"color": Color(0.5, 0.75, 1.0),
		"icon": "🛡️",
		"max_stacks": -1
	}
}

const NORMAL_MAP_PATH: String = "res://sprites/ui/cards/normal mapcarta.png"

const CARD_TEXTURES: Dictionary = {
	"valerosa": "res://sprites/ui/cards/valerosacarta.png",
	"codiciosa": "res://sprites/ui/cards/codiciosacarta.png",
	"vampiresa": "res://sprites/ui/cards/vampiresacarta.png",
	"precisa": "res://sprites/ui/cards/freneticacarta.png",
	"furiosa": "res://sprites/ui/cards/dañinacarta.png",
	"perforadora": "res://sprites/ui/cards/perforadoracarta.png",
	"rebote": "res://sprites/ui/cards/rebotecarta.png",
	"ligera": "res://sprites/ui/cards/rapidacarta.png",
	"entropica": "res://sprites/ui/cards/entropicacarta.png",
	"suertuda": "res://sprites/ui/cards/suertudacarta.png",
	"caotica": "res://sprites/ui/cards/caoticacarta.png",
	"sabia": "res://sprites/ui/cards/sabiacarta.png",
	"impoluta": "res://sprites/ui/cards/explosivacarta.png",
	"asustadiza": "res://sprites/ui/cards/etereacarta.png",
	"radioactiva": "res://sprites/ui/cards/radioactivacarta.png",
	"defensiva": "res://sprites/ui/cards/defensivacarta.png",
	"magnetica": "res://sprites/ui/cards/magneticacarta.png",
	"bono_oro": "res://sprites/ui/cards/bono orocarta.png",
	"bono_curacion": "res://sprites/ui/cards/bono curacioncarta.png",
	"bono_rerun": "res://sprites/ui/cards/reruncarta.png",
	"bono_escudo": "res://sprites/ui/cards/bono escudocarta.png"
}

func _init() -> void:
	for id in card_defs.keys():
		if CARD_TEXTURES.has(id):
			card_defs[id]["texture_path"] = CARD_TEXTURES[id]

func get_card_texture(card_id: String) -> Texture2D:
	if CARD_TEXTURES.has(card_id):
		var path = CARD_TEXTURES[card_id]
		if ResourceLoader.exists(path):
			return load(path)
	return null

func reset() -> void:
	card_stacks.clear()

func get_stack_count(card_id: String) -> int:
	return card_stacks.get(card_id, 0)

func get_total_run_cards() -> int:
	var total: int = 0
	for id in card_stacks.keys():
		if not card_defs.has(id):
			continue
		if card_defs[id].get("rarity", "") == "Bono":
			continue
		total += int(card_stacks[id])
	return total

var current_level: int = 1

func calculate_bono_oro_reward(level: int = -1) -> int:
	var lvl = level if level > 0 else current_level
	return maxi(1, int(floor(float(lvl) / 2.0)))

func get_random_draft(count: int, level: int = 1) -> Array[Dictionary]:
	current_level = level
	var available: Array[String] = []
	for id in card_defs.keys():
		var def = card_defs[id]
		var max_s: int = def["max_stacks"]
		var current_s: int = get_stack_count(id)
		if max_s == -1 or current_s < max_s:
			available.append(id)
			
	available.shuffle()
	
	# Separar por categoría para ponderar
	var rare_pool: Array[String] = []
	var common_pool: Array[String] = []
	var bonus_pool: Array[String] = []
	
	for id in available:
		var def = card_defs[id]
		if def["rarity"] == "RARA":
			rare_pool.append(id)
		elif def["rarity"] == "Bono":
			bonus_pool.append(id)
		else:
			common_pool.append(id)
			
	var result: Array[Dictionary] = []
	var picked_ids: Dictionary = {}
	
	while result.size() < count and picked_ids.size() < available.size():
		var roll = randf()
		var chosen_id = ""
		
		# Ponderación: 20% Raras, 30% Bonos, 50% Comunes
		if roll < 0.20 and not rare_pool.is_empty():
			chosen_id = rare_pool.pick_random()
		elif roll < 0.50 and not bonus_pool.is_empty():
			chosen_id = bonus_pool.pick_random()
		elif not common_pool.is_empty():
			chosen_id = common_pool.pick_random()
		else:
			chosen_id = available.pick_random()
			
		if not picked_ids.has(chosen_id):
			picked_ids[chosen_id] = true
			var item = card_defs[chosen_id].duplicate()
			item["current_stacks"] = get_stack_count(chosen_id)
			item["current_level"] = level
			result.append(item)
			
	return result

func get_random_rare_card() -> Dictionary:
	var rare_available: Array[String] = []
	for id in card_defs.keys():
		var def = card_defs[id]
		if def["rarity"] == "RARA":
			var max_s: int = def["max_stacks"]
			var current_s: int = get_stack_count(id)
			if max_s == -1 or current_s < max_s:
				rare_available.append(id)
				
	if rare_available.is_empty():
		return {}
		
	var chosen_id = rare_available.pick_random()
	var card = card_defs[chosen_id].duplicate()
	card["current_stacks"] = get_stack_count(chosen_id)
	return card

func get_card_price(card_id: String) -> int:
	if not card_defs.has(card_id):
		return 10
	var def = card_defs[card_id]
	if def.get("rarity") == "Bono":
		return 10
	var current_s = get_stack_count(card_id)
	
	# Valerosa y Defensiva: 50 oro base (0 acumulaciones), cada acumulación cuesta 100 oro más (50 / 150 / 250 / etc.)
	if card_id == "valerosa" or card_id == "defensiva":
		return 50 + (current_s * 100)
		
	var is_rare = (def["rarity"] == "RARA")
	var base_price: float = 20.0 if is_rare else 10.0
	# Resto de cartas: subida exponencial por acumulación (1.5x por acumulación)
	return int(round(base_price * pow(1.5, current_s)))

func get_min_shop_price() -> int:
	var min_p = 999
	for id in card_defs.keys():
		if id == "bono_rerun" or id == "bono_oro":
			continue
		var def = card_defs[id]
		var max_s: int = def["max_stacks"]
		var current_s: int = get_stack_count(id)
		if max_s != -1 and current_s >= max_s:
			continue
		var p = get_card_price(id)
		if p < min_p:
			min_p = p
	return min_p if min_p < 999 else 10

func get_shop_draft(count: int = 6) -> Array[Dictionary]:
	var available: Array[String] = []
	for id in card_defs.keys():
		if id == "bono_rerun" or id == "bono_oro":
			continue # El botón de rerun en la tienda es independiente y bono_oro no se vende en la tienda
		var def = card_defs[id]
		var max_s: int = def["max_stacks"]
		var current_s: int = get_stack_count(id)
		if max_s == -1 or current_s < max_s:
			available.append(id)
			
	available.shuffle()
	
	var rare_pool: Array[String] = []
	var common_pool: Array[String] = []
	var bonus_pool: Array[String] = []
	
	for id in available:
		var def = card_defs[id]
		if def["rarity"] == "RARA":
			rare_pool.append(id)
		elif def["rarity"] == "Bono":
			bonus_pool.append(id)
		else:
			common_pool.append(id)
			
	var result: Array[Dictionary] = []
	var picked_ids: Dictionary = {}
	var regular_slots = max(1, count - 1)
	
	while result.size() < regular_slots and picked_ids.size() < available.size():
		var roll = randf()
		var chosen_id = ""
		
		# Ponderación de tienda: 25% Raras, 25% Bonos, 50% Comunes
		if roll < 0.25 and not rare_pool.is_empty():
			chosen_id = rare_pool.pick_random()
		elif roll < 0.50 and not bonus_pool.is_empty():
			chosen_id = bonus_pool.pick_random()
		elif not common_pool.is_empty():
			chosen_id = common_pool.pick_random()
		else:
			chosen_id = available.pick_random()
			
		if not picked_ids.has(chosen_id):
			picked_ids[chosen_id] = true
			var item = card_defs[chosen_id].duplicate()
			item["current_stacks"] = get_stack_count(chosen_id)
			item["price"] = get_card_price(chosen_id)
			result.append(item)
			
	# Slot de Carta Gratis por Anuncio (Misteriosa)
	var mystery_ad_card = {
		"id": "ad_mystery_card",
		"name": "Carta Gratis",
		"desc": "+1 carta al azar.",
		"rarity": "Bono",
		"color": Color(1.0, 0.85, 0.2),
		"icon": "❓",
		"price": 0,
		"is_ad_card": true,
		"is_mystery": true,
		"current_stacks": 0,
		"max_stacks": 99
	}
	result.append(mystery_ad_card)
	
	return result

func get_random_shop_card() -> Dictionary:
	var available: Array[String] = []
	for id in card_defs.keys():
		if id == "bono_rerun" or id == "bono_oro":
			continue
		var def = card_defs[id]
		var max_s: int = def["max_stacks"]
		var current_s: int = get_stack_count(id)
		if max_s == -1 or current_s < max_s:
			available.append(id)
	if available.is_empty():
		return {}
	var chosen_id = available.pick_random()
	var item = card_defs[chosen_id].duplicate()
	item["current_stacks"] = get_stack_count(chosen_id)
	item["price"] = get_card_price(chosen_id)
	return item

func apply_card(card_id: String, player: Player, level: int = -1) -> void:
	if not card_defs.has(card_id):
		return
	var def = card_defs[card_id]
	var max_s: int = def.get("max_stacks", -1)
	if max_s != -1 and get_stack_count(card_id) >= max_s:
		return
		
	# Aumentar acumulación
	card_stacks[card_id] = get_stack_count(card_id) + 1
	var stacks = card_stacks[card_id]
	
	match card_id:
		"valerosa":
			player.increase_max_health(1)
		"codiciosa":
			player.codiciosa_stacks = min(5, player.codiciosa_stacks + 1)
		"vampiresa":
			player.vampiresa_chance += 0.02
		"precisa":
			player.increase_attack_speed(0.05)
		"furiosa":
			player.attack_damage += 1
		"perforadora":
			player.perforadora_stacks += 1
		"rebote":
			player.rebote_stacks += 1
		"ligera":
			player.ligera_stacks += 1
			player.increase_move_speed(0.08)
		"entropica":
			player.bonus_projectiles += 1
		"suertuda":
			player.suertuda_chance += 0.07
		"caotica":
			player.add_orbiting_orb()
		"sabia":
			player.sabia_stacks += 1
		"impoluta":
			player.add_impoluta_stack()
		"asustadiza":
			player.asustadiza_stacks += 1
		"radioactiva":
			player.add_radioactiva_stack()
		"defensiva":
			player.defensiva_stacks = min(4, player.defensiva_stacks + 1)
		"magnetica":
			player.magnetica_stacks = min(5, player.magnetica_stacks + 1)
		"bono_oro":
			var gold_val: int = calculate_bono_oro_reward(level)
			player.add_gold(gold_val)
		"bono_curacion":
			player.heal(player.max_health)
		"bono_escudo":
			player.add_shields(2)
		"bono_rerun":
			pass
	player.refresh_combos(card_stacks)

## Cartas raras para el premio del jefe; si no quedan suficientes completa con cartas normales
func get_rare_draft(count: int, level: int = 1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used: Dictionary = {}
	for attempt in range(60):
		if out.size() >= count:
			break
		var card: Dictionary = get_random_rare_card()
		if card.is_empty():
			break
		if not used.has(card["id"]):
			used[card["id"]] = true
			card["current_level"] = level
			out.append(card)
	for card in get_random_draft(count, level):
		if out.size() >= count:
			break
		if not used.has(card["id"]):
			out.append(card)
	return out

## Devuelve la lista de cartas activas en posesión del jugador con sus stacks
func get_active_cards() -> Array[Dictionary]:
	var active: Array[Dictionary] = []
	for id in card_defs:
		if id.begins_with("bono_"):
			continue
		var count: int = get_stack_count(id)
		if count > 0:
			var card_data: Dictionary = card_defs[id].duplicate()
			card_data["current_stacks"] = count
			active.append(card_data)
	return active
