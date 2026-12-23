extends RefCounted
class_name CardCombos

## Combos: tener las dos cartas indicadas activa un efecto extra durante toda la partida.
## Los efectos se aplican donde ocurre cada cosa (player.gd, player_projectile.gd, pickup_item.gd)
## consultando player.has_combo(id).

const COMBOS: Dictionary = {
	"onda_toxica": {
		"cards": ["radioactiva", "impoluta"], "color": Color(0.5, 1.0, 0.3),
		"name": "Onda Tóxica", "desc": "Tu onda explosiva envenena a los enemigos."
	},
	"carambola": {
		"cards": ["perforadora", "rebote"], "color": Color(0.4, 0.85, 1.0),
		"name": "Carambola", "desc": "Cada rebote o perforación suma +1 daño al proyectil."
	},
	"orbita_veloz": {
		"cards": ["caotica", "precisa"], "color": Color(0.8, 0.5, 1.0),
		"name": "Órbita Veloz", "desc": "Tus orbes giran y reaparecen al doble de velocidad."
	},
	"rafaga_estelar": {
		"cards": ["furiosa", "entropica"], "color": Color(1.0, 0.75, 0.25),
		"name": "Ráfaga Estelar", "desc": "Cada 6 disparos lanzas 8 proyectiles en círculo."
	},
	"paso_fantasma": {
		"cards": ["ligera", "asustadiza"], "color": Color(0.6, 0.95, 1.0),
		"name": "Paso Fantasma", "desc": "El dash recarga 40% antes y daña a quien atraviesas."
	},
	"sed_de_sangre": {
		"cards": ["vampiresa", "valerosa"], "color": Color(1.0, 0.3, 0.4),
		"name": "Sed de Sangre", "desc": "Recuperas 1 de vida cada 15 bajas."
	},
	"iman_de_oro": {
		"cards": ["codiciosa", "magnetica"], "color": Color(1.0, 0.85, 0.3),
		"name": "Imán de Oro", "desc": "Todo lo que cae al suelo vuela hacia ti."
	},
	"contragolpe": {
		"cards": ["defensiva", "impoluta"], "color": Color(0.35, 0.65, 1.0),
		"name": "Contragolpe", "desc": "Al perder un escudo sueltas tu onda explosiva."
	}
}

static func get_active(stacks: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id in COMBOS:
		if COMBOS[id]["cards"].all(func(c): return int(stacks.get(c, 0)) > 0):
			out.append(id)
	return out

## Combos que se completarían al elegir esa carta (para avisar en la selección y en la tienda)
static func get_completed_by(card_id: String, stacks: Dictionary) -> Array[String]:
	if int(stacks.get(card_id, 0)) > 0:
		return []
	var with_card: Dictionary = stacks.duplicate()
	with_card[card_id] = 1
	var before: Array[String] = get_active(stacks)
	var out: Array[String] = []
	for id in get_active(with_card):
		if not before.has(id):
			out.append(id)
	return out
