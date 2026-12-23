class_name PokerRules
extends RefCounted

## PokerRules
## Maneja la baraja arcana de 40 cartas y las reglas de evaluación de Poker Arcano.

enum Suit {
	ARCANE = 0,   # 🔮 Púrpura
	FIRE = 1,     # 🔥 Rubí / Rojo
	WATER = 2,    # 💧 Zafiro / Celeste
	WIND = 3      # 🍃 Esmeralda / Verde
}

enum HandRank {
	HIGH_CARD = 1,  # Carta Más Alta
	PAIR = 2,       # Pareja (2 del mismo valor)
	STRAIGHT = 3,   # Escalera (3 consecutivas)
	THREE_OF_A_KIND = 4 # Trío (3 del mismo valor)
}

const SUIT_DATA = {
	Suit.ARCANE: { "name": "Arcano", "symbol": "🔮", "color": Color(0.72, 0.45, 1.0) },
	Suit.FIRE:   { "name": "Fuego",  "symbol": "🔥", "color": Color(1.0, 0.35, 0.3) },
	Suit.WATER:  { "name": "Agua",   "symbol": "💧", "color": Color(0.25, 0.75, 1.0) },
	Suit.WIND:   { "name": "Viento", "symbol": "🍃", "color": Color(0.3, 0.95, 0.5) }
}

## Crea una baraja completa de 40 cartas (números del 1 al 10 en 4 palos)
static func create_deck() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	for suit_idx in [Suit.ARCANE, Suit.FIRE, Suit.WATER, Suit.WIND]:
		var s_data = SUIT_DATA[suit_idx]
		for val in range(1, 11):
			deck.append({
				"value": val,
				"suit": suit_idx,
				"suit_name": s_data["name"],
				"suit_symbol": s_data["symbol"],
				"color": s_data["color"],
				"id": "%s_%d" % [s_data["name"], val]
			})
	return deck

## Baraja la baraja aleatoriamente
static func shuffle_deck(deck: Array[Dictionary]) -> void:
	deck.shuffle()

## Evalúa una mano de 3 cartas según el ranking estricto de Poker Arcano:
## 1. Trío (3 cartas con el mismo valor)
## 2. Escalera (3 cartas con valores consecutivos)
## 3. Pareja (2 cartas con el mismo valor)
## 4. Carta Más Alta (desempate por la carta más grande)
static func evaluate_hand(cards: Array) -> Dictionary:
	if cards.size() != 3:
		return {
			"rank": HandRank.HIGH_CARD,
			"score_tiebreaker": [0, 0, 0],
			"rank_name": "Mano Incompleta"
		}
	
	# Extraer valores y ordenarlos de menor a mayor
	var vals: Array[int] = [int(cards[0]["value"]), int(cards[1]["value"]), int(cards[2]["value"])]
	vals.sort()
	var v1: int = vals[0]
	var v2: int = vals[1]
	var v3: int = vals[2]
	
	# 1. Trío: 3 cartas del mismo valor
	if v1 == v2 and v2 == v3:
		return {
			"rank": HandRank.THREE_OF_A_KIND,
			"score_tiebreaker": [v1, v1, v1],
			"rank_name": "Trío de %d" % v1
		}
		
	# 2. Escalera: 3 cartas consecutivas (p. ej. 4, 5, 6)
	if (v1 + 1 == v2) and (v2 + 1 == v3):
		return {
			"rank": HandRank.STRAIGHT,
			"score_tiebreaker": [v3, v2, v1],
			"rank_name": "Escalera (%d-%d-%d)" % [v1, v2, v3]
		}
		
	# 3. Pareja: 2 cartas del mismo valor
	if v1 == v2:
		return {
			"rank": HandRank.PAIR,
			"score_tiebreaker": [v1, v3],
			"rank_name": "Pareja de %d" % v1
		}
	elif v2 == v3:
		return {
			"rank": HandRank.PAIR,
			"score_tiebreaker": [v2, v1],
			"rank_name": "Pareja de %d" % v2
		}
	elif v1 == v3:
		return {
			"rank": HandRank.PAIR,
			"score_tiebreaker": [v1, v2],
			"rank_name": "Pareja de %d" % v1
		}
		
	# 4. Carta Más Alta
	return {
		"rank": HandRank.HIGH_CARD,
		"score_tiebreaker": [v3, v2, v1], # De mayor a menor
		"rank_name": "Carta Alta (%d)" % v3
	}

## Compara dos manos evaluadas.
## Retorna: 1 si gana hand_a, -1 si gana hand_b, 0 si hay empate absoluto.
static func compare_evaluated_hands(eval_a: Dictionary, eval_b: Dictionary) -> int:
	var rank_a: int = eval_a["rank"]
	var rank_b: int = eval_b["rank"]
	
	if rank_a > rank_b:
		return 1
	elif rank_a < rank_b:
		return -1
		
	# Desempate por tiebreakers (orden lexicográfico)
	var tb_a: Array = eval_a["score_tiebreaker"]
	var tb_b: Array = eval_b["score_tiebreaker"]
	var count = min(tb_a.size(), tb_b.size())
	
	for i in range(count):
		if tb_a[i] > tb_b[i]:
			return 1
		elif tb_a[i] < tb_b[i]:
			return -1
			
	return 0 # Empate absoluto

## Lógica de descarte inteligente del Bot:
## - Si tiene Pareja o 2 cartas consecutivas: se queda con ellas y cambia la tercera.
## - Si ya tiene Trío o Escalera completa: se queda con todas (0 descartes).
## - Si no tiene nada: cambia sus 2 cartas más bajas.
## Retorna una lista con los índices (0, 1 o 2) de las cartas a descartar.
static func get_bot_discard_indices(bot_hand: Array) -> Array[int]:
	if bot_hand.size() != 3:
		return []
		
	var eval = evaluate_hand(bot_hand)
	# Si ya tiene Trío o Escalera, mano perfecta -> no descartar nada
	if eval["rank"] == HandRank.THREE_OF_A_KIND or eval["rank"] == HandRank.STRAIGHT:
		return []
		
	# 1. Comprobar si tiene Pareja: quedarse con la pareja y descartar la tercera
	if bot_hand[0]["value"] == bot_hand[1]["value"]:
		return [2] # Descarta la tercera
	elif bot_hand[1]["value"] == bot_hand[2]["value"]:
		return [0] # Descarta la primera
	elif bot_hand[0]["value"] == bot_hand[2]["value"]:
		return [1] # Descarta la del medio
		
	# 2. Comprobar si tiene 2 cartas consecutivas: quedarse con ellas y descartar la restante
	# Comprobar pareja (0, 1)
	if abs(bot_hand[0]["value"] - bot_hand[1]["value"]) == 1:
		return [2]
	# Comprobar pareja (1, 2)
	if abs(bot_hand[1]["value"] - bot_hand[2]["value"]) == 1:
		return [0]
	# Comprobar pareja (0, 2)
	if abs(bot_hand[0]["value"] - bot_hand[2]["value"]) == 1:
		return [1]
		
	# 3. Si no tiene nada: cambiar las 2 cartas más bajas
	var indexed_cards = [
		{ "idx": 0, "val": bot_hand[0]["value"] },
		{ "idx": 1, "val": bot_hand[1]["value"] },
		{ "idx": 2, "val": bot_hand[2]["value"] }
	]
	# Ordenar de menor a mayor
	indexed_cards.sort_custom(func(a, b): return a["val"] < b["val"])
	
	# Retornar los índices de las dos menores
	var to_discard: Array[int] = [indexed_cards[0]["idx"], indexed_cards[1]["idx"]]
	return to_discard

## Lógica de apuesta del Bot:
## - Si tiene Pareja, Trío o Escalera: siempre continúa (apuesta 1 ficha adicional).
## - Si solo tiene Carta Alta: continúa si su carta más alta es >= 8, o 50% de retirarse.
## Retorna true para "Continuar", false para "Retirarse".
static func bot_decide_bet(bot_hand: Array) -> bool:
	var eval = evaluate_hand(bot_hand)
	if eval["rank"] >= HandRank.PAIR:
		return true # Continuar siempre con Pareja, Escalera o Trío
		
	# Carta Alta
	var high_val: int = eval["score_tiebreaker"][0]
	if high_val >= 8:
		return true # Continuar con carta alta sólida (8, 9 o 10)
		
	# 50% de probabilidad de retirarse
	return randf() >= 0.50
