extends RefCounted
class_name KillStreak

## Racha de bajas: enemigos eliminados seguidos sin recibir daño. Cada nivel da oro al alcanzarlo.

const TIERS: Array[Dictionary] = [
	{"kills": 5, "gold": 3, "name": "¡EN RACHA!", "color": Color(1.0, 0.85, 0.25)},
	{"kills": 10, "gold": 5, "name": "¡IMPARABLE!", "color": Color(1.0, 0.55, 0.12)},
	{"kills": 20, "gold": 8, "name": "¡BRUTAL!", "color": Color(1.0, 0.25, 0.2)},
	{"kills": 35, "gold": 12, "name": "¡LEYENDA!", "color": Color(0.85, 0.3, 1.0)},
	{"kills": 50, "gold": 20, "name": "¡DIOS DEL ABISMO!", "color": Color(0.3, 0.9, 1.0)}
]
const LATE_STEP: int = 25 # pasado el último nivel, premio cada 25 bajas

## Nivel alcanzado con esas bajas (0 = ninguno, 1 = primero...)
static func get_tier(kills: int) -> int:
	var t: int = 0
	for i in range(TIERS.size()):
		if kills >= int(TIERS[i]["kills"]):
			t = i + 1
	return t

static func get_color(kills: int) -> Color:
	var t: int = get_tier(kills)
	return TIERS[t - 1]["color"] if t > 0 else Color(0.9, 0.95, 1.0)

static func get_next_goal(kills: int) -> int:
	for t in TIERS:
		if kills < int(t["kills"]):
			return int(t["kills"])
	return kills + LATE_STEP - (kills - 50) % LATE_STEP

static func get_previous_goal(kills: int) -> int:
	var prev: int = 0
	for t in TIERS:
		if kills >= int(t["kills"]):
			prev = int(t["kills"])
	return kills - (kills - 50) % LATE_STEP if kills >= 50 else prev

## Oro que se gana justo al llegar a esa cantidad de bajas
static func get_reward(kills: int) -> int:
	for t in TIERS:
		if kills == int(t["kills"]):
			return int(t["gold"])
	return 20 if kills > 50 and (kills - 50) % LATE_STEP == 0 else 0
