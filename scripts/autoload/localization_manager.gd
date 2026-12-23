extends Node

## LocalizationManager
## Gestor global de traducción y cambio de idioma en tiempo real (Español / Inglés).
## Admite auto-detección regional (PC/Navegador/YouTube Playables) y atajo Alt + T.

signal language_changed(new_language: String)

var current_language: String = "es"

const CARD_LOCALIZATIONS: Dictionary = {
	"valerosa": {
		"es": {"name": "Valerosa", "desc": "+1 vida máxima (máx. 3).", "rarity": "Común"},
		"en": {"name": "Valiant", "desc": "+1 max health (max 3).", "rarity": "Common"}
	},
	"codiciosa": {
		"es": {"name": "Codiciosa", "desc": "+1 oro cada 6 bajas (-1 baja por nivel, mín. 2).", "rarity": "Común"},
		"en": {"name": "Greedy", "desc": "+1 gold every 6 kills (-1 kill per stack, min 2).", "rarity": "Common"}
	},
	"vampiresa": {
		"es": {"name": "Vampiresa", "desc": "+2% soltar corazón por baja.", "rarity": "Común"},
		"en": {"name": "Vampiric", "desc": "+2% heart drop on kill.", "rarity": "Common"}
	},
	"precisa": {
		"es": {"name": "Frenética", "desc": "+5% velocidad de ataque.", "rarity": "Común"},
		"en": {"name": "Frenzied", "desc": "+5% attack speed.", "rarity": "Common"}
	},
	"furiosa": {
		"es": {"name": "Dañina", "desc": "+1 daño de ataque.", "rarity": "Común"},
		"en": {"name": "Mighty", "desc": "+1 attack damage.", "rarity": "Common"}
	},
	"perforadora": {
		"es": {"name": "Perforadora", "desc": "Proyectiles atraviesan +1 enemigo.", "rarity": "Común"},
		"en": {"name": "Piercing", "desc": "Projectiles pierce +1 enemy.", "rarity": "Common"}
	},
	"rebote": {
		"es": {"name": "Rebote", "desc": "Proyectiles rebotan +1 vez en muros.", "rarity": "Común"},
		"en": {"name": "Ricochet", "desc": "Projectiles bounce off walls +1 time.", "rarity": "Common"}
	},
	"ligera": {
		"es": {"name": "Rápida", "desc": "+8% velocidad de movimiento.", "rarity": "Común"},
		"en": {"name": "Swift", "desc": "+8% move speed.", "rarity": "Common"}
	},
	"entropica": {
		"es": {"name": "Entrópica", "desc": "+1 proyectil en arco.", "rarity": "RARA"},
		"en": {"name": "Entropic", "desc": "+1 arc projectile.", "rarity": "RARE"}
	},
	"suertuda": {
		"es": {"name": "Suertuda", "desc": "+7% doble ruleta.", "rarity": "RARA"},
		"en": {"name": "Lucky", "desc": "+7% double roulette.", "rarity": "RARE"}
	},
	"caotica": {
		"es": {"name": "Caótica", "desc": "+1 orbe arcano protector.", "rarity": "RARA"},
		"en": {"name": "Chaotic", "desc": "+1 protective arcane orb.", "rarity": "RARE"}
	},
	"sabia": {
		"es": {"name": "Sabia", "desc": "+1 carta a elegir.", "rarity": "RARA"},
		"en": {"name": "Wise", "desc": "+1 card choice.", "rarity": "RARE"}
	},
	"impoluta": {
		"es": {"name": "Explosiva", "desc": "Onda que daña, repele enemigos y proyectiles.", "rarity": "RARA"},
		"en": {"name": "Explosive", "desc": "Shockwave that damages and repels enemies and projectiles.", "rarity": "RARE"}
	},
	"asustadiza": {
		"es": {"name": "Etérea", "desc": "+1s invulnerabilidad tras golpe.", "rarity": "RARA"},
		"en": {"name": "Ethereal", "desc": "+1s invulnerability after hit.", "rarity": "RARE"}
	},
	"radioactiva": {
		"es": {"name": "Radioactiva", "desc": "Aura tóxica daña enemigos.", "rarity": "RARA"},
		"en": {"name": "Radioactive", "desc": "Toxic aura damages enemies.", "rarity": "RARE"}
	},
	"defensiva": {
		"es": {"name": "Defensiva", "desc": "+25% escudo inicial.", "rarity": "RARA"},
		"en": {"name": "Defensive", "desc": "+25% starting shield.", "rarity": "RARE"}
	},
	"magnetica": {
		"es": {"name": "Magnética", "desc": "Atrae ítems del suelo al acercarte.", "rarity": "RARA"},
		"en": {"name": "Magnetic", "desc": "Pulls ground items when nearby.", "rarity": "RARE"}
	},
	"bono_oro": {
		"es": {"name": "Bono Oro", "desc": "+1 de oro por cada 2 niveles avanzados según el nivel actual.", "rarity": "Bono"},
		"en": {"name": "Gold Bonus", "desc": "+1 gold per 2 levels cleared based on current level.", "rarity": "Bonus"}
	},
	"bono_curacion": {
		"es": {"name": "Bono Vida", "desc": "Restaura toda tu vida al máximo.", "rarity": "Bono"},
		"en": {"name": "Life Bonus", "desc": "Fully restores your health.", "rarity": "Bonus"}
	},
	"bono_rerun": {
		"es": {"name": "Rerun", "desc": "Cambia todas las opciones.", "rarity": "Bono"},
		"en": {"name": "Reroll", "desc": "Rerolls all choices.", "rarity": "Bonus"}
	},
	"bono_escudo": {
		"es": {"name": "Bono Escudo", "desc": "+2 escudos protectores (máx. 10).", "rarity": "Bono"},
		"en": {"name": "Shield Bonus", "desc": "+2 shield charges (max 10).", "rarity": "Bonus"}
	}
}

const UI_TRANSLATIONS: Dictionary = {
	# Pedestales / Mundo
	"Tienda": {"es": "Tienda", "en": "Shop"},
	"Escudo": {"es": "Escudo", "en": "Shield"},
	"Activo": {"es": "Activo", "en": "Active"},
	"Carta Gratis": {"es": "Carta Gratis", "en": "Free Card"},
	"Reclamado": {"es": "Reclamado", "en": "Claimed"},
	"Créditos": {"es": "Créditos", "en": "Credits"},
	"Bazar": {"es": "Bazar", "en": "Bazaar"},
	"BAZAR": {"es": "BAZAR", "en": "BAZAAR"},
	"Diario": {"es": "Diario", "en": "Daily"},
	"Básico": {"es": "Básico", "en": "Basic"},
	"Grande": {"es": "Grande", "en": "Large"},
	"Fortuna": {"es": "Fortuna", "en": "Fortune"},
	"3 premios": {"es": "3 premios", "en": "3 prizes"},
	"5 premios": {"es": "5 premios", "en": "5 prizes"},
	"6 premios": {"es": "6 premios", "en": "6 prizes"},
	"8 premios": {"es": "8 premios", "en": "8 prizes"},
	"GRATIS": {"es": "GRATIS", "en": "FREE"},
	"Vestuario": {"es": "Vestuario", "en": "Wardrobe"},
	"Baúl": {"es": "Baúl", "en": "Vault"},
	"BAÚL": {"es": "BAÚL", "en": "VAULT"},
	"Carrera": {"es": "Carrera", "en": "Race"},

	# Baúl de Seguridad (Modal)
	"📦 BAÚL": {"es": "📦 BAÚL", "en": "📦 VAULT"},
	"📦 BAÚL DE SEGURIDAD": {"es": "📦 BAÚL DE SEGURIDAD", "en": "📦 SAFETY VAULT"},
	"En Bolsillo": {"es": "En Bolsillo", "en": "In Pocket"},
	"Ahorrado en Baúl": {"es": "Ahorrado en Baúl", "en": "Saved in Vault"},
	"Guardar": {"es": "Guardar", "en": "Deposit"},
	"Retirar": {"es": "Retirar", "en": "Withdraw"},
	"¡Guardaste todo tu oro (%d) en el baúl!": {
		"es": "¡Guardaste todo tu oro (%d) en el baúl!",
		"en": "Deposited all your gold (%d) into the vault!"
	},
	"¡Retiraste todo el oro (%d) del baúl!": {
		"es": "¡Retiraste todo el oro (%d) del baúl!",
		"en": "Withdrew all gold (%d) from the vault!"
	},

	# Carrera de Toros
	"CARRERA": {"es": "CARRERA", "en": "RACE"},
	"PREMIO": {"es": "PREMIO", "en": "PRIZE"},
	"Carmesí": {"es": "Carmesí", "en": "Crimson"},
	"Zafiro": {"es": "Zafiro", "en": "Sapphire"},
	"Esmeralda": {"es": "Esmeralda", "en": "Emerald"},
	"Sombrío": {"es": "Sombrío", "en": "Shadow"},
	"Sin tickets": {"es": "Sin tickets", "en": "No tickets"},
	"Elige un toro": {"es": "Elige un toro", "en": "Pick a bull"},
	"Apostar 1": {"es": "Apostar 1", "en": "Bet 1"},
	"Tu toro: %s": {"es": "Tu toro: %s", "en": "Your bull: %s"},
	"TU TORO": {"es": "TU TORO", "en": "YOUR BULL"},
	"META": {"es": "META", "en": "FINISH"},
	"¡Gana %s!": {"es": "¡Gana %s!", "en": "%s wins!"},
	"¡GANASTE!": {"es": "¡GANASTE!", "en": "YOU WON!"},
	"PERDISTE": {"es": "PERDISTE", "en": "YOU LOST"},
	"Ganó %s": {"es": "Ganó %s", "en": "%s won"},
	"Sin Estela": {"es": "Sin Estela", "en": "No Trail"},
	"Estela Estelar": {"es": "Estela Estelar", "en": "Star Trail"},
	"Estela Glacial": {"es": "Estela Glacial", "en": "Frost Trail"},
	"Estela de Fuego": {"es": "Estela de Fuego", "en": "Fire Trail"},
	"Estela Radioactiva": {"es": "Estela Radioactiva", "en": "Radioactive Trail"},
	"Estela Sombría": {"es": "Estela Sombría", "en": "Shadow Trail"},
	"Estela Sagrada": {"es": "Estela Sagrada", "en": "Holy Trail"},
	"Estela Eléctrica": {"es": "Estela Eléctrica", "en": "Electric Trail"},
	"Estela Cósmica": {"es": "Estela Cósmica", "en": "Cosmic Trail"},
	"Estela Vampírica": {"es": "Estela Vampírica", "en": "Vampiric Trail"},
	"Estela de Fortuna": {"es": "Estela de Fortuna", "en": "Fortune Trail"},
	"Estela de Aurora": {"es": "Estela de Aurora", "en": "Aurora Trail"},
	"Estela Celestial": {"es": "Estela Celestial", "en": "Celestial Trail"},
	"Estela de Amatista": {"es": "Estela de Amatista", "en": "Amethyst Trail"},
	"Estela al Azar": {"es": "Estela al Azar", "en": "Random Trail"},
	"Reclamar": {"es": "Reclamar", "en": "Claim"},
	"Recompensas obtenidas:": {"es": "Recompensas obtenidas:", "en": "Rewards obtained:"},
	"Pacto (%d/%d)": {"es": "Pacto (%d/%d)", "en": "Pact (%d/%d)"},
	"Pacto de Oro": {"es": "Pacto de Oro", "en": "Gold Pact"},
	"Pacto (Activo)": {"es": "Pacto (Activo)", "en": "Pact (Active)"},
	"¡Pacto Activado! (1 HP)": {"es": "¡Pacto Activado! (1 HP)", "en": "Pact Activated! (1 HP)"},
	"Pacto Desactivado": {"es": "Pacto Desactivado", "en": "Pact Deactivated"},
	"Vagabundo": {"es": "Vagabundo", "en": "Beggar"},
	"¡Gracias!": {"es": "¡Gracias!", "en": "Thank you!"},
	"SALIDA": {"es": "SALIDA", "en": "EXIT"},
	"CERRADO": {"es": "CERRADO", "en": "CLOSED"},
	"SALIR A LA MAZMORRA": {"es": "SALIR A LA MAZMORRA", "en": "ENTER THE DUNGEON"},
	"SALIR A LA MAZMORRA (HAB. %d)": {"es": "SALIR A LA MAZMORRA (HAB. %d)", "en": "ENTER DUNGEON (ROOM %d)"},
	"Lobby Inicial": {"es": "Lobby Inicial", "en": "Starting Lobby"},
	"Lobby Inicial | Inicio: Habitación %d": {"es": "Lobby Inicial | Inicio: Habitación %d", "en": "Starting Lobby | Start: Room %d"},
	"Habitación %d": {"es": "Habitación %d", "en": "Room %d"},
	"MODO NORMAL": {"es": "MODO NORMAL", "en": "NORMAL MODE"},
	"MODO DIFÍCIL": {"es": "MODO DIFÍCIL", "en": "HARD MODE"},
	"MODO NORMAL (HAB. %d)": {"es": "MODO NORMAL (HAB. %d)", "en": "NORMAL MODE (ROOM %d)"},
	"MODO DIFÍCIL (HAB. %d)": {"es": "MODO DIFÍCIL (HAB. %d)", "en": "HARD MODE (ROOM %d)"},
	"Modo Normal": {"es": "Modo Normal", "en": "Normal Mode"},
	"Modo Difícil": {"es": "Modo Difícil", "en": "Hard Mode"},
	"Normal": {"es": "Normal", "en": "Normal"},
	"Difícil": {"es": "Difícil", "en": "Hard"},
	"Nivel %d (%s)": {"es": "Nivel %d (%s)", "en": "Level %d (%s)"},
	"Cofre": {"es": "Cofre", "en": "Chest"},
	"[ Cofre de la Suerte ]": {"es": "[ Cofre de la Suerte ]", "en": "[ Lucky Chest ]"},
	"¡Jackpot!": {"es": "¡Jackpot!", "en": "Jackpot!"},

	# HUD
	"Pulsa para empezar": {"es": "Pulsa para empezar", "en": "Tap to start"},
	"pulsa para empezar": {"es": "pulsa para empezar", "en": "tap to start"},
	"Toca para empezar": {"es": "Toca para empezar", "en": "Tap to start"},
	"Nivel %s": {"es": "Nivel %s", "en": "Level %s"},
	"Nivel %d": {"es": "Nivel %d", "en": "Level %d"},
	"Oro: %d": {"es": "Oro: %d", "en": "Gold: %d"},
	"Tus Monedas: %d": {"es": "Tus Monedas: %d", "en": "Your Coins: %d"},

	# Avisos ambientales
	"peligro ambiental: %s": {"es": "peligro ambiental: %s", "en": "environmental hazard: %s"},
	"alerta de volcán": {"es": "alerta de volcán", "en": "volcano alert"},
	"niebla espesa": {"es": "niebla espesa", "en": "thick fog"},
	"cripta maldita": {"es": "cripta maldita", "en": "cursed crypt"},
	"tormenta eléctrica": {"es": "tormenta eléctrica", "en": "lightning storm"},
	"piso resbaloso": {"es": "piso resbaloso", "en": "slippery floor"},
	"enjambre de espinas": {"es": "enjambre de espinas", "en": "thorn swarm"},
	"⚠️ ¡NIVEL PELIGROSO! %d": {"es": "⚠️ ¡NIVEL PELIGROSO! %d", "en": "⚠️ DANGEROUS LEVEL! %d"},
	"⚠️ ¡NIVEL PELIGROSO!": {"es": "⚠️ ¡NIVEL PELIGROSO!", "en": "⚠️ DANGEROUS LEVEL!"},
	"⚠️ PELIGRO": {"es": "⚠️ PELIGRO", "en": "⚠️ DANGER"},

	# Ruleta
	"¡HABITACIÓN DESPEJADA!": {"es": "¡HABITACIÓN DESPEJADA!", "en": "ROOM CLEARED!"},
	"¡SALA DESPEJADA!": {"es": "¡SALA DESPEJADA!", "en": "ROOM CLEARED!"},
	"🎰 ¡RULETA MULTIPLICADORA! 🎰": {"es": "🎰 ¡RULETA MULTIPLICADORA! 🎰", "en": "🎰 MULTIPLIER ROULETTE! 🎰"},
	"¡PREMIO MULTIPLICADO!": {"es": "¡PREMIO MULTIPLICADO!", "en": "PRIZE MULTIPLIED!"},
	"Sorteando recompensa...": {"es": "Sorteando recompensa...", "en": "Picking reward..."},
	"Girando ruleta multiplicadora...": {"es": "Girando ruleta multiplicadora...", "en": "Spinning multiplier..."},
	"Continuar ➡️": {"es": "Continuar ➡️", "en": "Continue ➡️"},
	"Continuar": {"es": "Continuar", "en": "Continue"},
	"📺 2x ver anuncio": {"es": "📺 2x ver anuncio", "en": "📺 2x Watch Ad"},
	"🛒 Tienda": {"es": "🛒 Tienda", "en": "🛒 Shop"},
	"1 Moneda de Oro": {"es": "1 Moneda de Oro", "en": "1 Gold Coin"},
	"2 Monedas de Oro": {"es": "2 Monedas de Oro", "en": "2 Gold Coins"},
	"5 Monedas de Oro": {"es": "5 Monedas de Oro", "en": "5 Gold Coins"},
	"10 Monedas de Oro": {"es": "10 Monedas de Oro", "en": "10 Gold Coins"},
	"1 Corazón": {"es": "1 Corazón", "en": "1 Heart"},
	"2 Corazones": {"es": "2 Corazones", "en": "2 Hearts"},
	"3 Corazones": {"es": "3 Corazones", "en": "3 Hearts"},
	"4 Corazones": {"es": "4 Corazones", "en": "4 Hearts"},
	"5 Corazones": {"es": "5 Corazones", "en": "5 Hearts"},
	"+1 Oro": {"es": "+1 Oro", "en": "+1 Gold"},
	"+2 Oro": {"es": "+2 Oro", "en": "+2 Gold"},
	"+5 Oro": {"es": "+5 Oro", "en": "+5 Gold"},
	"+10 Oro": {"es": "+10 Oro", "en": "+10 Gold"},
	"+1 Vida": {"es": "+1 Vida", "en": "+1 HP"},
	"+2 Vida": {"es": "+2 Vida", "en": "+2 HP"},
	"+3 Vida": {"es": "+3 Vida", "en": "+3 HP"},
	"+4 Vida": {"es": "+4 Vida", "en": "+4 HP"},
	"+5 Vida": {"es": "+5 Vida", "en": "+5 HP"},
	"+%d Vida": {"es": "+%d Vida", "en": "+%d HP"},
	"+%d Oro": {"es": "+%d Oro", "en": "+%d Gold"},
	"Sorteando...": {"es": "Sorteando...", "en": "Rolling..."},
	"+1 Corazón": {"es": "+1 Corazón", "en": "+1 Heart"},
	"+2 Corazones": {"es": "+2 Corazones", "en": "+2 Hearts"},
	"+3 Corazones": {"es": "+3 Corazones", "en": "+3 Hearts"},
	"+4 Corazones": {"es": "+4 Corazones", "en": "+4 Hearts"},
	"+5 Corazones": {"es": "+5 Corazones", "en": "+5 Hearts"},
	"+1 Moneda de Oro": {"es": "+1 Moneda de Oro", "en": "+1 Gold Coin"},
	"+2 Monedas de Oro": {"es": "+2 Monedas de Oro", "en": "+2 Gold Coins"},
	"+5 Monedas de Oro": {"es": "+5 Monedas de Oro", "en": "+5 Gold Coins"},
	"+10 Monedas de Oro": {"es": "+10 Monedas de Oro", "en": "+10 Gold Coins"},
	"+1 Moneda": {"es": "+1 Moneda", "en": "+1 Coin"},
	"+2 Monedas": {"es": "+2 Monedas", "en": "+2 Coins"},
	"+5 Monedas": {"es": "+5 Monedas", "en": "+5 Coins"},
	"+10 Monedas": {"es": "+10 Monedas", "en": "+10 Coins"},
	"Carta Gratis - Anuncio": {"es": "Carta Gratis - Anuncio", "en": "Free Card - Ad"},
	"+1 carta al azar.": {"es": "+1 carta al azar.", "en": "+1 random card."},
	"Misteriosa": {"es": "Misteriosa", "en": "Mystery"},
	"Mira un anuncio para recibir 1 carta al azar.": {
		"es": "Mira un anuncio para recibir 1 carta al azar.",
		"en": "Watch an ad to receive 1 random card."
	},
	"Mira un breve anuncio para recibir una carta al azar.": {
		"es": "Mira un breve anuncio para recibir una carta al azar.",
		"en": "Watch a short ad to receive a random card."
	},
	"📺 Gratis": {"es": "📺 Gratis", "en": "📺 Free"},
	"Recompensa Misteriosa": {"es": "Recompensa Misteriosa", "en": "Mystery Reward"},
	"ANUNCIO": {"es": "ANUNCIO", "en": "AD"},
	"Bolsa de Oro (+5)": {"es": "Bolsa de Oro (+5)", "en": "Gold Pouch (+5)"},
	"Cofre de Oro (+10)": {"es": "Cofre de Oro (+10)", "en": "Gold Chest (+10)"},
	"Corazón (+1 Vida)": {"es": "Corazón (+1 Vida)", "en": "Heart (+1 HP)"},
	"Poción de Vida (+2)": {"es": "Poción de Vida (+2)", "en": "Health Potion (+2)"},
	"Escudo (+1 Carga)": {"es": "Escudo (+1 Carga)", "en": "Shield (+1 Charge)"},
	"Escudo Doble (+2)": {"es": "Escudo Doble (+2)", "en": "Double Shield (+2)"},
	"Nada (Vacío)": {"es": "Nada (Vacío)", "en": "Nothing (Empty)"},

	# Selección de Cartas (Draft)
	"¡%d NIVELES COMPLETADOS!": {"es": "¡%d NIVELES COMPLETADOS!", "en": "%d LEVELS COMPLETED!"},
	"¡3 NIVELES COMPLETADOS!": {"es": "¡3 NIVELES COMPLETADOS!", "en": "3 LEVELS COMPLETED!"},
	"Elige una carta comodín para continuar": {"es": "Elige una carta comodín para continuar", "en": "Choose a card to continue"},
	"Elige una carta para continuar": {"es": "Elige una carta para continuar", "en": "Choose a card to continue"},

	# Tienda
	"🏪 TIENDA": {"es": "🏪 TIENDA", "en": "🏪 SHOP"},
	"🎲 Rerun (GRATIS)": {"es": "🎲 Rerun (GRATIS)", "en": "🎲 Reroll (FREE)"},
	"🎲 Rerun (5)": {"es": "🎲 Rerun (5)", "en": "🎲 Reroll (5)"},
	"❌ Cerrar": {"es": "❌ Cerrar", "en": "❌ Close"},
	"Comprar %d": {"es": "Comprar %d", "en": "Buy %d"},
	"Comprar 0": {"es": "Comprar 0", "en": "Buy 0"},

	# Cartas UI
	"Acumulación: %d / %d": {"es": "Acumulación: %d / %d", "en": "Stacks: %d / %d"},
	"Acumulaciones: %d": {"es": "Acumulaciones: %d", "en": "Stacks: %d"},
	"Efecto Inmediato": {"es": "Efecto Inmediato", "en": "Instant Effect"},
	"Común": {"es": "Común", "en": "Common"},
	"COMÚN": {"es": "COMÚN", "en": "COMMON"},
	"RARA": {"es": "RARA", "en": "RARE"},
	"Rara": {"es": "Rara", "en": "Rare"},
	"Bono": {"es": "Bono", "en": "Bonus"},
	"BONO": {"es": "BONO", "en": "BONUS"},

	# GameOver
	"HAS CAÍDO": {"es": "HAS CAÍDO", "en": "YOU FELL"},
	"Enemigos": {"es": "Enemigos", "en": "Enemies"},
	"Minijefes": {"es": "Minijefes", "en": "Minibosses"},
	"Revivir (anuncio)": {"es": "Revivir (anuncio)", "en": "Revive (ad)"},
	"Oro": {"es": "Oro", "en": "Gold"},
	"Fichas": {"es": "Fichas", "en": "Chips"},
	"Tickets": {"es": "Tickets", "en": "Tickets"},
	"Volver al lobby": {"es": "Volver al lobby", "en": "Back to lobby"},
	"Llegaste a la Habitación %d": {"es": "Llegaste a la Habitación %d", "en": "Reached Level %d"},
	"[center]💀 Oro de expedición perdido\n⚔️ Enemigos eliminados: %d\n[img=22x22]res://sprites/ui/Coin.png[/img] Oro para siguiente inicio: +%d[/center]": {
		"es": "[center]💀 Oro de expedición perdido\n⚔️ Enemigos eliminados: %d\n[img=22x22]res://sprites/ui/Coin.png[/img] Oro para siguiente inicio: +%d[/center]",
		"en": "[center]💀 Expedition gold lost\n⚔️ Enemies defeated: %d\n[img=22x22]res://sprites/ui/Coin.png[/img] Gold for next run: +%d[/center]"
	},
	"[center]💀 Oro perdido (80%): -%d\n⚔️ Enemigos eliminados (%d): +%d\n[img=22x22]res://sprites/ui/Coin.png[/img] Oro total para siguiente inicio: %d[/center]": {
		"es": "[center]💀 Oro perdido (80%): -%d\n⚔️ Enemigos eliminados (%d): +%d\n[img=22x22]res://sprites/ui/Coin.png[/img] Oro total para siguiente inicio: %d[/center]",
		"en": "[center]💀 Gold lost (80%): -%d\n⚔️ Enemies defeated (%d): +%d\n[img=22x22]res://sprites/ui/Coin.png[/img] Total gold for next run: %d[/center]"
	},
	"[center]💀 -%d Oro (80%%)  •  ⚔️ +%d (%d bajas)\n[img=22x22]res://sprites/ui/Coin.png[/img] Total: %d Oro[/center]": {
		"es": "[center]💀 -%d Oro (80%%)  •  ⚔️ +%d (%d bajas)\n[img=22x22]res://sprites/ui/Coin.png[/img] Total: %d Oro[/center]",
		"en": "[center]💀 -%d Gold (80%%)  •  ⚔️ +%d (%d kills)\n[img=22x22]res://sprites/ui/Coin.png[/img] Total: %d Gold[/center]"
	},
	"💀 Oro de expedición perdido\n⚔️ Enemigos eliminados: %d\n[img=22x22]res://sprites/ui/Coin.png[/img] Oro para siguiente inicio: +%d": {
		"es": "💀 Oro de expedición perdido\n⚔️ Enemigos eliminados: %d\n[img=22x22]res://sprites/ui/Coin.png[/img] Oro para siguiente inicio: +%d",
		"en": "💀 Expedition gold lost\n⚔️ Enemies defeated: %d\n[img=22x22]res://sprites/ui/Coin.png[/img] Gold for next run: +%d"
	},
	"📺 Revivir (Ver Anuncio)": {"es": "📺 Revivir (Ver Anuncio)", "en": "📺 Revive (Watch Ad)"},
	"Revivir (Ver Anuncio)": {"es": "📺 Revivir (Ver Anuncio)", "en": "📺 Revive (Watch Ad)"},
	"\"¿Aún no te rindes, viajero? Déjame darte una segunda oportunidad...\"": {
		"es": "\"¿Aún no te rindes, viajero? Déjame darte una segunda oportunidad...\"",
		"en": "\"Still not giving up, traveler? Let me give you a second chance...\""
	},
	"🔄 Reiniciar Partida": {"es": "🔄 Reiniciar Partida", "en": "🔄 Restart Run"},

	# Modal Anuncio Lobby / Prompts
	"✨ BENDICIÓN RARA GRATIS": {"es": "✨ BENDICIÓN RARA GRATIS", "en": "✨ FREE RARE BLESSING"},
	"Disfruta de un breve anuncio patrocinado para obtener una carta rara aleatoria antes de entrar a la mazmorra.": {
		"es": "Disfruta de un breve anuncio patrocinado para obtener una carta rara aleatoria antes de entrar a la mazmorra.",
		"en": "Watch a quick sponsored ad to get a free rare card before entering the dungeon."
	},
	"[ CARTA RARA GARANTIZADA ]": {"es": "[ CARTA RARA GARANTIZADA ]", "en": "[ GUARANTEED RARE CARD ]"},
	"[ CARTA MISTERIOSA ]": {"es": "[ CARTA MISTERIOSA ]", "en": "[ MYSTERY CARD ]"},
	"Poder arcano para iniciar tu viaje": {"es": "Poder arcano para iniciar tu viaje", "en": "Arcane power to start your journey"},
	"Poder arcano para continuar tu aventura": {"es": "Poder arcano para continuar tu aventura", "en": "Arcane power to continue your journey"},
	"📺 Ver Anuncio (3s)": {"es": "📺 Ver Anuncio (3s)", "en": "📺 Watch Ad (3s)"},
	"❌ Ahora no": {"es": "❌ Ahora no", "en": "❌ Not now"},
	"📺 TRANSMITIENDO ANUNCIO": {"es": "📺 TRANSMITIENDO ANUNCIO", "en": "📺 PLAYING AD"},
	"Recompensa disponible en: 3s": {"es": "Recompensa disponible en: 3s", "en": "Reward ready in: 3s"},
	"Recompensa disponible en: 2s": {"es": "Recompensa disponible en: 2s", "en": "Reward ready in: 2s"},
	"Recompensa disponible en: 1s": {"es": "Recompensa disponible en: 1s", "en": "Reward ready in: 1s"},
	"Recompensa en: 3s": {"es": "Recompensa en: 3s", "en": "Reward in: 3s"},
	"Recompensa en: 2s": {"es": "Recompensa en: 2s", "en": "Reward in: 2s"},
	"Recompensa en: 1s": {"es": "Recompensa en: 1s", "en": "Reward in: 1s"},
	"¡Reviviendo en: 3s!": {"es": "¡Reviviendo en: 3s!", "en": "Reviving in: 3s!"},
	"¡Reviviendo en: 2s!": {"es": "¡Reviviendo en: 2s!", "en": "Reviving in: 2s!"},
	"¡Reviviendo en: 1s!": {"es": "¡Reviviendo en: 1s!", "en": "Reviving in: 1s!"},
	"🎉 ¡RECOMPENSA OBTENIDA! 🎉": {"es": "🎉 ¡RECOMPENSA OBTENIDA! 🎉", "en": "🎉 REWARD CLAIMED! 🎉"},
	"✨ ¡EQUIPAR CARTA! ✨": {"es": "✨ ¡EQUIPAR CARTA! ✨", "en": "✨ EQUIP CARD! ✨"},

	# Prompt Vagabundo
	"🧙‍♂️ VAGABUNDO DE LA MAZMORRA": {"es": "🧙‍♂️ VAGABUNDO DE LA MAZMORRA", "en": "🧙‍♂️ DUNGEON BEGGAR"},
	"\"Viajero... si compartes un momento de tu tiempo, sanaré todas tus heridas y te daré mis tesoros.\"": {
		"es": "\"Viajero... si compartes un momento de tu tiempo, sanaré todas tus heridas y te daré mis tesoros.\"",
		"en": "\"Traveler... if you share a moment of your time, I will mend your wounds and give you my treasures.\""
	},
	"[ TRATO DEL MENDIGO ]": {"es": "[ TRATO DEL MENDIGO ]", "en": "[ BEGGAR'S DEAL ]"},
	"Rellena el 100% de tu Vida y obtén +10 Monedas": {
		"es": "Rellena el 100% de tu Vida y obtén +10 Monedas",
		"en": "Restore 100% Health and gain +10 Coins"
	},
	"🧙‍♂️ AYUDANDO AL VAGABUNDO": {"es": "🧙‍♂️ AYUDANDO AL VAGABUNDO", "en": "🧙‍♂️ HELPING THE BEGGAR"},
	"Recompensando al viajero caritativo...": {"es": "Recompensando al viajero caritativo...", "en": "Rewarding the charitable traveler..."},

	# Prompt Seguro
	"🛡️ SEGURO DE MAZMORRA": {"es": "🛡️ SEGURO DE MAZMORRA", "en": "🛡️ DUNGEON INSURANCE"},
	"Disfruta de un breve anuncio patrocinado para empezar tu expedición con un Escudo protector.": {
		"es": "Disfruta de un breve anuncio patrocinado para empezar tu expedición con un Escudo protector.",
		"en": "Watch a quick sponsored ad to start your run with a protective Shield."
	},
	"[ PROTECCIÓN DIVINA ]": {"es": "[ PROTECCIÓN DIVINA ]", "en": "[ DIVINE WARD ]"},
	"+1 Escudo adicional al iniciar partida": {"es": "+1 Escudo adicional al iniciar partida", "en": "+1 Shield at run start"},
	"🛡️ PREPARANDO ESCUDO": {"es": "🛡️ PREPARANDO ESCUDO", "en": "🛡️ PREPARING SHIELD"},
	"Activando seguro de mazmorra...": {"es": "Activando seguro de mazmorra...", "en": "Activating dungeon insurance..."},

	# Créditos
	"📜 CRÉDITOS Y ATRIBUCIONES": {"es": "📜 CRÉDITOS Y ATRIBUCIONES", "en": "📜 CREDITS & ATTRIBUTIONS"},
	"Cerrar": {"es": "Cerrar", "en": "Close"},

	# Audio
	"🔊 SFX": {"es": "🔊 SFX", "en": "🔊 SFX"},
	"🔇 SFX": {"es": "🔇 SFX", "en": "🔇 SFX"},
	"🎵 Música": {"es": "🎵 Música", "en": "🎵 Music"},
	"🔇 Música": {"es": "🔇 Música", "en": "🔇 Music"},
	"📳 Vibración": {"es": "📳 Vibración", "en": "📳 Vibration"},
	"📴 Vibración": {"es": "📴 Vibración", "en": "📴 Vibration"},
	"Vibración": {"es": "Vibración", "en": "Vibration"},
	"📳 Vibración: SÍ": {"es": "📳 Vibración: SÍ", "en": "📳 Vibration: ON"},
	"📴 Vibración: NO": {"es": "📴 Vibración: NO", "en": "📴 Vibration: OFF"},
	"Pantalla Completa: SÍ": {"es": "Pantalla Completa: SÍ", "en": "Fullscreen: YES"},
	"Pantalla Completa: NO": {"es": "Pantalla Completa: NO", "en": "Fullscreen: NO"},
	"Modo Rendimiento: SÍ": {"es": "Modo Rendimiento: SÍ", "en": "Performance Mode: ON"},
	"Modo Rendimiento: NO": {"es": "Modo Rendimiento: NO", "en": "Performance Mode: OFF"},
	"⚡ Modo Rendimiento: SÍ": {"es": "⚡ Modo Rendimiento: SÍ", "en": "⚡ Performance Mode: ON"},
	"⚡ Modo Rendimiento: NO": {"es": "⚡ Modo Rendimiento: NO", "en": "⚡ Performance Mode: OFF"},

	# Poker Arcano
	"🃏 POKER ARCANO": {"es": "🃏 POKER ARCANO", "en": "🃏 ARCANE POKER"},
	"MANO ÚNICA": {"es": "MANO ÚNICA", "en": "SINGLE HAND"},
	"📖 Reglas": {"es": "📖 Reglas", "en": "📖 Rules"},
	"🤖 Rival": {"es": "🤖 Rival", "en": "🤖 Opponent"},
	"POZO: %d": {"es": "POZO: %d", "en": "POT: %d"},
	"Elige hasta 2 cartas para cambiar, o Mantener.": {
		"es": "Elige hasta 2 cartas para cambiar, o Mantener.",
		"en": "Select up to 2 cards to swap, or Stand."
	},
	"👤 Tú": {"es": "👤 Tú", "en": "👤 You"},
	"Tu Mano: [b]%s[/b]": {"es": "Tu Mano: [b]%s[/b]", "en": "Your Hand: [b]%s[/b]"},
	"Mano: [b]%s[/b]": {"es": "Mano: [b]%s[/b]", "en": "Hand: [b]%s[/b]"},
	"Apuesta: %d": {"es": "Apuesta: %d", "en": "Bet: %d"},
	"🔺 Subir (+5)": {"es": "🔺 Subir (+5)", "en": "🔺 Raise (+5)"},
	"Cambiar (%d)": {"es": "Cambiar (%d)", "en": "Swap (%d)"},
	"Mantener": {"es": "Mantener", "en": "Stand"},
	"Continuar (+1)": {"es": "Continuar (+1)", "en": "Continue (+1)"},
	"Retirarse": {"es": "Retirarse", "en": "Fold"},
	"Continuar Aventura": {"es": "Continuar Aventura", "en": "Continue Adventure"},
	"CONTINUAR AVENTURA": {"es": "CONTINUAR AVENTURA", "en": "CONTINUE ADVENTURE"},
	"ZONA DE DESCANSO": {"es": "ZONA DE DESCANSO", "en": "REST AREA"},
	"Zona de Descanso": {"es": "Zona de Descanso", "en": "Rest Area"},
	"Poker Arcano": {"es": "Poker Arcano", "en": "Arcane Poker"},
	"📖 REGLAS DEL POKER ARCANO": {"es": "📖 REGLAS DEL POKER ARCANO", "en": "📖 ARCANE POKER RULES"},
	"📜 REGLAS DEL POKER ARCANO": {"es": "📜 REGLAS DEL POKER ARCANO", "en": "📜 ARCANE POKER RULES"},
	"¡Entendido, a Jugar!": {"es": "¡Entendido, a Jugar!", "en": "Understood, Let's Play!"},
	"Entendido, ¡Volver a Jugar!": {"es": "Entendido, ¡Volver a Jugar!", "en": "Understood, Let's Play!"},
	"CAMBIAR": {"es": "CAMBIAR", "en": "SWAP"},
	"Carta Alta": {"es": "Carta Alta", "en": "High Card"},
	"Pareja": {"es": "Pareja", "en": "Pair"},
	"Trío": {"es": "Trío", "en": "Three of a Kind"},
	"Escalera": {"es": "Escalera", "en": "Straight"},
	"Color": {"es": "Color", "en": "Flush"},
	"Full": {"es": "Full", "en": "Full House"},
	"Póker": {"es": "Póker", "en": "Four of a Kind"},
	"Arcano": {"es": "Arcano", "en": "Arcane"},
	"Fuego": {"es": "Fuego", "en": "Fire"},
	"Agua": {"es": "Agua", "en": "Water"},
	"Viento": {"es": "Viento", "en": "Wind"},

	# Pausa y Mazo
	"⏸️ PAUSA": {"es": "⏸️ PAUSA", "en": "⏸️ PAUSE"},
	"PAUSA": {"es": "PAUSA", "en": "PAUSE"},
	"▶️ Reanudar": {"es": "▶️ Reanudar", "en": "▶️ Resume"},
	"Reanudar": {"es": "Reanudar", "en": "Resume"},
	"Mazo": {"es": "Mazo", "en": "Deck"},
	"🃏 Mazo": {"es": "🃏 Mazo", "en": "🃏 Deck"},
	"Mazo de Cartas": {"es": "Mazo de Cartas", "en": "Card Deck"},
	"🃏 Mazo de Cartas": {"es": "🃏 Mazo de Cartas", "en": "🃏 Card Deck"},
	"Mazo Vacío": {"es": "Mazo Vacío", "en": "Empty Deck"},
	"Sin cartas aún": {"es": "Sin cartas aún", "en": "No cards yet"},
	"Desliza o usa flechas": {"es": "Desliza o usa flechas", "en": "Swipe or use arrows"},
	"Volumen SFX": {"es": "Volumen SFX", "en": "SFX Volume"},
	"Volumen Música": {"es": "Volumen Música", "en": "Music Volume"},
	"SFX": {"es": "SFX", "en": "SFX"},
	"Música": {"es": "Música", "en": "Music"},

	# Botón y Anuncios de Carta Rara / Beneficios en Lobby
	"📺 Carta Rara Gratis": {"es": "📺 Carta Rara Gratis", "en": "📺 Free Rare Card"},
	"Carta Rara Gratis": {"es": "Carta Rara Gratis", "en": "Free Rare Card"},
	"🎁 BENDICIÓN RARA GRATIS": {"es": "🎁 BENDICIÓN RARA GRATIS", "en": "🎁 FREE RARE BLESSING"},
	"▶️ Ver Anuncio (3s)": {"es": "▶️ Ver Anuncio (3s)", "en": "▶️ Watch Ad (3s)"},
	"✖️ Ahora no": {"es": "✖️ Ahora no", "en": "✖️ Not now"},
	"¡Patrocinador Oficial del Calabozo!\nDomina las cartas arcanas.": {
		"es": "¡Patrocinador Oficial del Calabozo!\nDomina las cartas arcanas.",
		"en": "Official Dungeon Sponsor!\nMaster the arcane cards."
	},
	"⚔️ Abyss Adventure 🎮": {"es": "⚔️ Abyss Adventure 🎮", "en": "⚔️ Abyss Adventure 🎮"},
	"Nombre Carta": {"es": "Nombre Carta", "en": "Card Name"},
	"Descripción de la carta": {"es": "Descripción de la carta", "en": "Card Description"},
	"[ RARA ]": {"es": "[ RARA ]", "en": "[ RARE ]"},
	"[ COMÚN ]": {"es": "[ COMÚN ]", "en": "[ COMMON ]"},
	"[ BONO ]": {"es": "[ BONO ]", "en": "[ BONUS ]"},

	# Tienda extra
	"🛒 TIENDA": {"es": "🛒 TIENDA", "en": "🛒 SHOP"},
	"🎲 Rerun (Gratis)": {"es": "🎲 Rerun (Gratis)", "en": "🎲 Reroll (Free)"},
	"✖️ Cerrar": {"es": "✖️ Cerrar", "en": "✖️ Close"},

	# Poker Arcano extra
	"SIN ORO": {"es": "SIN ORO", "en": "NO GOLD"},
	"Oro Insuficiente": {"es": "Oro Insuficiente", "en": "Insufficient Gold"},
	"Se requieren al menos 10 de oro para apostar.": {
		"es": "Se requieren al menos 10 de oro para apostar.",
		"en": "At least 10 gold is required to bet."
	},
	"Oro insuficiente (Tienes %d / Mínimo 10)": {
		"es": "Oro insuficiente (Tienes %d / Mínimo 10)",
		"en": "Insufficient gold (%d / 10 required)"
	},
	"Tu oro: %d (Mínimo: 10)": {
		"es": "Tu oro: %d (Mínimo: 10)",
		"en": "Your gold: %d (Min: 10)"
	},
	"Se requieren al menos 5 de oro para apostar.": {
		"es": "Se requieren al menos 5 de oro para apostar.",
		"en": "At least 5 gold is required to bet."
	},
	"Tu oro: %d": {"es": "Tu oro: %d", "en": "Your gold: %d"},
	"Mano: ???": {"es": "Mano: ???", "en": "Hand: ???"},
	"⚠️ Se requiere al menos 10 de oro para apostar en el Poker Arcano.\n(Oro actual: %d)": {
		"es": "⚠️ Se requiere al menos 10 de oro para apostar en el Poker Arcano.\n(Oro actual: %d)",
		"en": "⚠️ At least 10 gold is required to bet in Arcane Poker.\n(Current gold: %d)"
	},
	"⚠️ Se requiere al menos 5 de oro para apostar en el Poker Arcano.\n(Oro actual: %d)": {
		"es": "⚠️ Se requiere al menos 5 de oro para apostar en el Poker Arcano.\n(Oro actual: %d)",
		"en": "⚠️ At least 5 gold is required to bet in Arcane Poker.\n(Current gold: %d)"
	},
	"💡 Pista: ¡Trío invencible! Te recomendamos Mantener.": {
		"es": "💡 Pista: ¡Trío invencible! Te recomendamos Mantener.",
		"en": "💡 Hint: Invincible Three of a Kind! We suggest Standing."
	},
	"💡 Pista: ¡Escalera completa! Te recomendamos Mantener.": {
		"es": "💡 Pista: ¡Escalera completa! Te recomendamos Mantener.",
		"en": "💡 Hint: Full Straight! We suggest Standing."
	},
	"💡 Pista: %s. Cambia la 3ª carta para buscar Trío.": {
		"es": "💡 Pista: %s. Cambia la 3ª carta para buscar Trío.",
		"en": "💡 Hint: %s. Swap the 3rd card to aim for Three of a Kind."
	},
	"💡 Pista: Posible escalera. Cambia la carta restante.": {
		"es": "💡 Pista: Posible escalera. Cambia la carta restante.",
		"en": "💡 Hint: Potential Straight. Swap the remaining card."
	},
	"💡 Pista: Mano débil. Cambia tus cartas bajas para buscar Pareja.": {
		"es": "💡 Pista: Mano débil. Cambia tus cartas bajas para buscar Pareja.",
		"en": "💡 Hint: Weak hand. Swap low cards to aim for a Pair."
	},
	"Máximo 2 cartas a cambiar.": {"es": "Máximo 2 cartas a cambiar.", "en": "Maximum 2 cards to swap."},
	"Cambiar (0)": {"es": "Cambiar (0)", "en": "Swap (0)"},
	"Cambiaste %d carta(s). Turno del rival...": {
		"es": "Cambiaste %d carta(s). Turno del rival...",
		"en": "You swapped %d card(s). Opponent's turn..."
	},
	"Mantienes tus cartas. Turno del rival...": {
		"es": "Mantienes tus cartas. Turno del rival...",
		"en": "You held your cards. Opponent's turn..."
	},
	"El rival cambió %d carta(s).": {
		"es": "El rival cambió %d carta(s).",
		"en": "The opponent swapped %d card(s)."
	},
	"El rival mantuvo sus cartas.": {
		"es": "El rival mantuvo sus cartas.",
		"en": "The opponent stood."
	},
	"¿Continuar o Retirarse?": {"es": "¿Continuar o Retirarse?", "en": "Continue or Fold?"},
	"Apuesta: %d (Tienes %d)": {
		"es": "Apuesta: %d (Tienes %d)",
		"en": "Bet: %d (You have %d)"
	},
	"¡Alcanzaste la apuesta máxima de %d!": {
		"es": "¡Alcanzaste la apuesta máxima de %d!",
		"en": "Reached max bet of %d!"
	},
	"¡Apuesta máxima alcanzada: %d! Pozo: %d.": {
		"es": "¡Apuesta máxima alcanzada: %d! Pozo: %d.",
		"en": "Max bet reached: %d! Pot: %d."
	},
	"¡Subiste la apuesta a %d! Pozo: %d.": {
		"es": "¡Subiste la apuesta a %d! Pozo: %d.",
		"en": "Raised bet to %d! Pot: %d."
	},
	"No tienes suficiente oro para subir más la apuesta.": {
		"es": "No tienes suficiente oro para subir más la apuesta.",
		"en": "Not enough gold to raise further."
	},
	"Apostaste para continuar. Esperando al rival...": {
		"es": "Apostaste para continuar. Esperando al rival...",
		"en": "Bet to continue. Waiting for opponent..."
	},
	"¡El rival acepta el envite! Revelando cartas...": {
		"es": "¡El rival acepta el envite! Revelando cartas...",
		"en": "Opponent calls! Revealing cards..."
	},
	"¡El rival se retiró! Ganas la mano 🏆": {
		"es": "¡El rival se retiró! Ganas la mano 🏆",
		"en": "Opponent folded! You win the hand 🏆"
	},
	"Te retiraste de la mano.": {"es": "Te retiraste de la mano.", "en": "You folded the hand."},
	"🏳️ RETIRADA 🏳️\nPierdes la mitad de tu apuesta (-%d Oro)": {
		"es": "🏳️ RETIRADA 🏳️\nPierdes la mitad de tu apuesta (-%d Oro)",
		"en": "🏳️ FOLD 🏳️\nYou lose half your bet (-%d Gold)"
	},
	"🎉 ¡Ganaste! %s vence a %s": {
		"es": "🎉 ¡Ganaste! %s vence a %s",
		"en": "🎉 You Won! %s beats %s"
	},
	"💀 Perdiste: %s vence a %s": {
		"es": "💀 Perdiste: %s vence a %s",
		"en": "💀 You Lost: %s beats %s"
	},
	"⚖️ ¡Empate con %s!": {
		"es": "⚖️ ¡Empate con %s!",
		"en": "⚖️ Tie with %s!"
	},
	"🎉 ¡VICTORIA EN POKER ARCANO! 🎉\nGanancia de Oro: +%d": {
		"es": "🎉 ¡VICTORIA EN POKER ARCANO! 🎉\nGanancia de Oro: +%d",
		"en": "🎉 ARCANE POKER VICTORY! 🎉\nGold Gain: +%d"
	},
	"Reclamar +%d Oro y Continuar": {
		"es": "Reclamar +%d Oro y Continuar",
		"en": "Claim +%d Gold & Continue"
	},
	"⚖️ EMPATE ⚖️\nConservas tu oro intacto.": {
		"es": "⚖️ EMPATE ⚖️\nConservas tu oro intacto.",
		"en": "⚖️ TIE ⚖️\nYour gold remains intact."
	},
	"💀 DERROTA 💀\nEl rival se lleva tu apuesta (-%d Oro)": {
		"es": "💀 DERROTA 💀\nEl rival se lleva tu apuesta (-%d Oro)",
		"en": "💀 DEFEAT 💀\nOpponent takes your bet (-%d Gold)"
	},
	
	# Poker Arcano Simplificado (Badges y Microcopy)
	"🔮 POKER ARCANO": {"es": "🔮 POKER ARCANO", "en": "🔮 ARCANE POKER"},
	"❓ Reglas": {"es": "❓ Reglas", "en": "❓ Rules"},
	"Quedarse": {"es": "Quedarse", "en": "Stand"},
	"Igualar": {"es": "Igualar", "en": "Call"},
	"Cambiar": {"es": "Cambiar", "en": "Swap"},
	"POZO": {"es": "POZO", "en": "POT"},
	"Apuesta:": {"es": "Apuesta:", "en": "Bet:"},
	"OCULTA": {"es": "OCULTA", "en": "HIDDEN"},
	"SALDO INSUFICIENTE": {"es": "SALDO INSUFICIENTE", "en": "INSUFFICIENT FUNDS"},
	"Saldo insuficiente (mínimo 10)": {"es": "Saldo insuficiente (mínimo 10)", "en": "Insufficient funds (min 10)"},
	"Saldo insuficiente (mínimo 5)": {"es": "Saldo insuficiente (mínimo 5)", "en": "Insufficient funds (min 5)"},
	"Elige hasta 2 cartas para cambiar o quédate": {
		"es": "Elige hasta 2 cartas para cambiar o quédate",
		"en": "Choose up to 2 cards to swap or stand"
	},
	"¡Trío! Te recomendamos quedarte": {
		"es": "¡Trío! Te recomendamos quedarte",
		"en": "Three of a kind! We recommend standing"
	},
	"¡Escalera! Te recomendamos quedarte": {
		"es": "¡Escalera! Te recomendamos quedarte",
		"en": "Straight! We recommend standing"
	},
	"Pareja: cambia la 3ª carta para buscar Trío": {
		"es": "Pareja: cambia la 3ª carta para buscar Trío",
		"en": "Pair: swap the 3rd card for Three of a Kind"
	},
	"Posible escalera: cambia la carta restante": {
		"es": "Posible escalera: cambia la carta restante",
		"en": "Potential straight: swap the remaining card"
	},
	"Te quedas con tus cartas. Turno del rival...": {
		"es": "Te quedas con tus cartas. Turno del rival...",
		"en": "You hold your cards. Opponent's turn..."
	},
	"El rival se quedó con sus cartas.": {
		"es": "El rival se quedó con sus cartas.",
		"en": "The opponent stood."
	},
	"¿Igualar o Retirarse?": {"es": "¿Igualar o Retirarse?", "en": "Call or Fold?"},
	"Esperando al rival...": {"es": "Esperando al rival...", "en": "Waiting for opponent..."},
	"¡El rival iguala! Revelando cartas...": {
		"es": "¡El rival iguala! Revelando cartas...",
		"en": "Opponent calls! Revealing cards..."
	},
	"¡El rival se retiró! Ganas la mano": {
		"es": "¡El rival se retiró! Ganas la mano",
		"en": "Opponent folded! You win the hand"
	},
	"Retirada (-%d)": {"es": "Retirada (-%d)", "en": "Fold (-%d)"},
	"¡Ganaste! %s vence a %s": {
		"es": "¡Ganaste! %s vence a %s",
		"en": "You Won! %s beats %s"
	},
	"Perdiste: %s vence a %s": {
		"es": "Perdiste: %s vence a %s",
		"en": "You Lost: %s beats %s"
	},
	"Empate con %s": {"es": "Empate con %s", "en": "Tie with %s"},
	"¡Victoria! (+%d)": {"es": "¡Victoria! (+%d)", "en": "Victory! (+%d)"},
	"Cobrar +%d": {"es": "Cobrar +%d", "en": "Claim +%d"},
	"Empate (conservas tu apuesta)": {
		"es": "Empate (conservas tu apuesta)",
		"en": "Tie (you keep your bet)"
	},
	"Derrota (-%d)": {"es": "Derrota (-%d)", "en": "Defeat (-%d)"},
	"Apuesta máxima alcanzada (%d)": {
		"es": "Apuesta máxima alcanzada (%d)",
		"en": "Max bet reached (%d)"
	},
	"Apuesta máxima alcanzada (80% - %d oro)": {
		"es": "Apuesta máxima alcanzada (80% - %d oro)",
		"en": "Max bet reached (80% - %d gold)"
	},
	"Apuesta subida a %d": {"es": "Apuesta subida a %d", "en": "Bet raised to %d"},
	"Apuesta subida a %s (%d oro)": {
		"es": "Apuesta subida a %s (%d oro)",
		"en": "Bet raised to %s (%d gold)"
	},
	"Subir (%s)": {"es": "Subir (%s)", "en": "Raise (%s)"},
	"Máx (80%)": {"es": "Máx (80%)", "en": "Max (80%)"},
	"Saldo insuficiente para subir": {
		"es": "Saldo insuficiente para subir",
		"en": "Insufficient funds to raise"
	},

	# Jefe, élites, dash, racha y combos
	"VELOZ": {"es": "VELOZ", "en": "SWIFT"},
	"BLINDADO": {"es": "BLINDADO", "en": "ARMORED"},
	"VAMPIRO": {"es": "VAMPIRO", "en": "VAMPIRE"},
	"VOLÁTIL": {"es": "VOLÁTIL", "en": "VOLATILE"},
	"¡LADRÓN!": {"es": "¡LADRÓN!", "en": "THIEF!"},
	"¡Escapó!": {"es": "¡Escapó!", "en": "Got away!"},
	"ESPACIO": {"es": "ESPACIO", "en": "SPACE"},
	"REY DEL ABISMO": {"es": "REY DEL ABISMO", "en": "KING OF THE ABYSS"},
	"¡JEFE! NIVEL %d": {"es": "¡JEFE! NIVEL %d", "en": "BOSS! LEVEL %d"},
	"¡JEFE DERROTADO!": {"es": "¡JEFE DERROTADO!", "en": "BOSS DEFEATED!"},
	"Elige tu carta rara de premio": {"es": "Elige tu carta rara de premio", "en": "Choose your rare card reward"},
	"RACHA": {"es": "RACHA", "en": "STREAK"},
	"RACHA PERDIDA": {"es": "RACHA PERDIDA", "en": "STREAK LOST"},
	"¡EN RACHA!": {"es": "¡EN RACHA!", "en": "ON FIRE!"},
	"¡IMPARABLE!": {"es": "¡IMPARABLE!", "en": "UNSTOPPABLE!"},
	"¡BRUTAL!": {"es": "¡BRUTAL!", "en": "BRUTAL!"},
	"¡LEYENDA!": {"es": "¡LEYENDA!", "en": "LEGEND!"},
	"¡DIOS DEL ABISMO!": {"es": "¡DIOS DEL ABISMO!", "en": "GOD OF THE ABYSS!"},
	"¡COMBO! %s": {"es": "¡COMBO! %s", "en": "COMBO! %s"},
	"COMBO: %s": {"es": "COMBO: %s", "en": "COMBO: %s"},
	"Combos: %s": {"es": "Combos: %s", "en": "Combos: %s"},
	"Onda Tóxica": {"es": "Onda Tóxica", "en": "Toxic Wave"},
	"Tu onda explosiva envenena a los enemigos.": {"es": "Tu onda explosiva envenena a los enemigos.", "en": "Your explosive wave poisons enemies."},
	"Carambola": {"es": "Carambola", "en": "Trick Shot"},
	"Cada rebote o perforación suma +1 daño al proyectil.": {"es": "Cada rebote o perforación suma +1 daño al proyectil.", "en": "Each bounce or pierce adds +1 damage to the shot."},
	"Órbita Veloz": {"es": "Órbita Veloz", "en": "Fast Orbit"},
	"Tus orbes giran y reaparecen al doble de velocidad.": {"es": "Tus orbes giran y reaparecen al doble de velocidad.", "en": "Your orbs spin and respawn twice as fast."},
	"Ráfaga Estelar": {"es": "Ráfaga Estelar", "en": "Star Burst"},
	"Cada 6 disparos lanzas 8 proyectiles en círculo.": {"es": "Cada 6 disparos lanzas 8 proyectiles en círculo.", "en": "Every 6 shots you fire 8 projectiles in a circle."},
	"Paso Fantasma": {"es": "Paso Fantasma", "en": "Phantom Step"},
	"El dash recarga 40% antes y daña a quien atraviesas.": {"es": "El dash recarga 40% antes y daña a quien atraviesas.", "en": "Dash recharges 40% faster and hurts those you cross."},
	"Sed de Sangre": {"es": "Sed de Sangre", "en": "Bloodthirst"},
	"Recuperas 1 de vida cada 15 bajas.": {"es": "Recuperas 1 de vida cada 15 bajas.", "en": "Recover 1 health every 15 kills."},
	"Imán de Oro": {"es": "Imán de Oro", "en": "Gold Magnet"},
	"Todo lo que cae al suelo vuela hacia ti.": {"es": "Todo lo que cae al suelo vuela hacia ti.", "en": "Every drop flies towards you."},
	"Contragolpe": {"es": "Contragolpe", "en": "Counterblow"},
	"Al perder un escudo sueltas tu onda explosiva.": {"es": "Al perder un escudo sueltas tu onda explosiva.", "en": "Losing a shield unleashes your explosive wave."},

	# Póker: guía y tutorial
	"¿Cómo se juega?": {"es": "¿Cómo se juega?", "en": "How to play?"},
	"Quedarme así": {"es": "Quedarme así", "en": "Keep my hand"},
	"Jugar mi mano": {"es": "Jugar mi mano", "en": "Play my hand"},
	"Retirarme": {"es": "Retirarme", "en": "Fold"},
	"Rival:": {"es": "Rival:", "en": "Opponent:"},
	"Tu mano:": {"es": "Tu mano:", "en": "Your hand:"},
	"cartas ocultas": {"es": "cartas ocultas", "en": "hidden cards"},
	"Trío de %d": {"es": "Trío de %d", "en": "Three %ds"},
	"Escalera %d-%d-%d": {"es": "Escalera %d-%d-%d", "en": "Straight %d-%d-%d"},
	"Pareja de %d": {"es": "Pareja de %d", "en": "Pair of %ds"},
	"Carta alta %d": {"es": "Carta alta %d", "en": "High card %d"},
	"QUÉ GANA A QUÉ": {"es": "QUÉ GANA A QUÉ", "en": "WHAT BEATS WHAT"},
	"3 números iguales": {"es": "3 números iguales", "en": "3 equal numbers"},
	"3 números seguidos": {"es": "3 números seguidos", "en": "3 numbers in a row"},
	"2 números iguales": {"es": "2 números iguales", "en": "2 equal numbers"},
	"Nada: cuenta la mayor": {"es": "Nada: cuenta la mayor", "en": "Nothing: highest counts"},
	"Si tienen la misma jugada, gana el número más alto. Los colores no importan.": {"es": "Si tienen la misma jugada, gana el número más alto. Los colores no importan.", "en": "With the same hand, the highest number wins. Colors don't matter."},
	"PASOS": {"es": "PASOS", "en": "STEPS"},
	"Cambia hasta 2 cartas": {"es": "Cambia hasta 2 cartas", "en": "Swap up to 2 cards"},
	"Decide: jugar o retirarte": {"es": "Decide: jugar o retirarte", "en": "Decide: play or fold"},
	"Gana la mejor mano": {"es": "Gana la mejor mano", "en": "Best hand wins"},
	"TU APUESTA": {"es": "TU APUESTA", "en": "YOUR BET"},
	"%d de tus %d de oro": {"es": "%d de tus %d de oro", "en": "%d of your %d gold"},
	"Subir a %d": {"es": "Subir a %d", "en": "Raise to %d"},
	"Apuesta máxima": {"es": "Apuesta máxima", "en": "Maximum bet"},
	"Si ganas:": {"es": "Si ganas:", "en": "If you win:"},
	"Si pierdes: -%d de oro": {"es": "Si pierdes: -%d de oro", "en": "If you lose: -%d gold"},
	"Si te retiras: -%d de oro": {"es": "Si te retiras: -%d de oro", "en": "If you fold: -%d gold"},
	"Saltar": {"es": "Saltar", "en": "Skip"},
	"Atrás": {"es": "Atrás", "en": "Back"},
	"Siguiente": {"es": "Siguiente", "en": "Next"},
	"¡A jugar!": {"es": "¡A jugar!", "en": "Let's play!"},
	"La meta: tener mejor mano que el rival": {"es": "La meta: tener mejor mano que el rival", "en": "The goal: beat the opponent's hand"},
	"Los dos reciben 3 cartas con números del 1 al 10.": {"es": "Los dos reciben 3 cartas con números del 1 al 10.", "en": "You both get 3 cards numbered 1 to 10."},
	"Tú": {"es": "Tú", "en": "You"},
	"Rival": {"es": "Rival", "en": "Opponent"},
	"Ocultas": {"es": "Ocultas", "en": "Hidden"},
	"Las del rival están ocultas hasta el final. Se juega una sola ronda.": {"es": "Las del rival están ocultas hasta el final. Se juega una sola ronda.", "en": "The opponent's cards stay hidden until the end. It's a single round."},
	"Qué mano gana a cuál": {"es": "Qué mano gana a cuál", "en": "Which hand beats which"},
	"La 1 es la mejor y la 4 la peor. Tendrás esta lista a la vista mientras juegas.": {"es": "La 1 es la mejor y la 4 la peor. Tendrás esta lista a la vista mientras juegas.", "en": "1 is the best and 4 the worst. You'll see this list while you play."},
	"Tu turno, paso a paso": {"es": "Tu turno, paso a paso", "en": "Your turn, step by step"},
	"Toca las que no te sirvan y pulsa Cambiar. Te marcamos las que conviene cambiar.": {"es": "Toca las que no te sirvan y pulsa Cambiar. Te marcamos las que conviene cambiar.", "en": "Tap the ones you don't need and press Swap. We mark the ones worth swapping."},
	"Si crees que ganas, juega. Si no, retírate y pierdes solo la mitad de tu apuesta.": {"es": "Si crees que ganas, juega. Si no, retírate y pierdes solo la mitad de tu apuesta.", "en": "If you think you'll win, play. If not, fold and lose only half your bet."},
	"Se destapan las cartas. Si ganas te llevas oro, fichas y tickets.": {"es": "Se destapan las cartas. Si ganas te llevas oro, fichas y tickets.", "en": "Cards are revealed. If you win you get gold, chips and tickets."},
	"Antes de jugar puedes subir la apuesta: arriesgas más, pero el premio crece.": {"es": "Antes de jugar puedes subir la apuesta: arriesgas más, pero el premio crece.", "en": "Before playing you can raise the bet: more risk, bigger prize."},
	"Toca hasta 2 cartas para cambiarlas y buscar algo mejor.": {"es": "Toca hasta 2 cartas para cambiarlas y buscar algo mejor.", "en": "Tap up to 2 cards to swap them for something better."},
	"¡Tienes la mejor jugada! Pulsa Quedarme así.": {"es": "¡Tienes la mejor jugada! Pulsa Quedarme así.", "en": "You have the best hand! Press Keep my hand."},
	"¡Muy buena mano! Pulsa Quedarme así.": {"es": "¡Muy buena mano! Pulsa Quedarme así.", "en": "Great hand! Press Keep my hand."},
	"Ya tienes pareja. Toca la carta suelta y cámbiala para buscar un trío.": {"es": "Ya tienes pareja. Toca la carta suelta y cámbiala para buscar un trío.", "en": "You have a pair. Tap the loose card and swap it to seek three of a kind."},
	"Tienes 2 números seguidos. Cambia la otra carta para buscar escalera.": {"es": "Tienes 2 números seguidos. Cambia la otra carta para buscar escalera.", "en": "You have 2 numbers in a row. Swap the other card to seek a straight."},
	"Solo puedes cambiar 2 cartas.": {"es": "Solo puedes cambiar 2 cartas.", "en": "You can only swap 2 cards."},
	"Cambiar 1 carta": {"es": "Cambiar 1 carta", "en": "Swap 1 card"},
	"Cambiar %d cartas": {"es": "Cambiar %d cartas", "en": "Swap %d cards"},
	"Toca una carta": {"es": "Toca una carta", "en": "Tap a card"},
	"Ahora tienes: %s. Turno del rival...": {"es": "Ahora tienes: %s. Turno del rival...", "en": "You now have: %s. Opponent's turn..."},
	"¿Crees que tu mano gana?": {"es": "¿Crees que tu mano gana?", "en": "Do you think your hand wins?"},
	"El rival también juega. ¡Se destapan las cartas!": {"es": "El rival también juega. ¡Se destapan las cartas!", "en": "The opponent plays too. Cards are revealed!"},
	"El rival se retiró: ganas sin mostrar cartas": {"es": "El rival se retiró: ganas sin mostrar cartas", "en": "The opponent folded: you win without showing cards"},
	"TE RETIRASTE": {"es": "TE RETIRASTE", "en": "YOU FOLDED"},
	"Pierdes solo la mitad de tu apuesta": {"es": "Pierdes solo la mitad de tu apuesta", "en": "You lose only half your bet"},
	"Tú: %s   -   Rival: %s": {"es": "Tú: %s   -   Rival: %s", "en": "You: %s   -   Opponent: %s"},
	"EMPATE": {"es": "EMPATE", "en": "TIE"},
	"Conservas tu apuesta": {"es": "Conservas tu apuesta", "en": "You keep your bet"},
	"Toca para continuar": {"es": "Toca para continuar", "en": "Tap to continue"},
	"Cambia esta": {"es": "Cambia esta", "en": "Swap this"},
	"Sin Mascota": {"es": "Sin Mascota", "en": "No Pet"},
	"Mini Tirador": {"es": "Mini Tirador", "en": "Mini Shooter"},
	"Mini Toro": {"es": "Mini Toro", "en": "Mini Bull"},
	"Mini Mago": {"es": "Mini Mago", "en": "Mini Mage"},
	"Mini Artillero": {"es": "Mini Artillero", "en": "Mini Gunner"},
	"Mini Congelador": {"es": "Mini Congelador", "en": "Mini Freezer"},
	"Mini Explosivo": {"es": "Mini Explosivo", "en": "Mini Explosive"},
	"¡Bonk!": {"es": "¡Bonk!", "en": "Bonk!"}
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_godot_translations()
	_detect_initial_locale()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.alt_pressed and event.keycode == KEY_T:
			toggle_language()
			get_viewport().set_input_as_handled()

func _setup_godot_translations() -> void:
	var tr_es = Translation.new()
	tr_es.locale = "es"
	var tr_en = Translation.new()
	tr_en.locale = "en"
	
	for key in UI_TRANSLATIONS.keys():
		var entry = UI_TRANSLATIONS[key]
		tr_es.add_message(key, entry.get("es", key))
		tr_en.add_message(key, entry.get("en", key))
		
	for card_id in CARD_LOCALIZATIONS.keys():
		var card_entry = CARD_LOCALIZATIONS[card_id]
		if card_entry.has("es"):
			tr_es.add_message(card_entry["es"]["name"], card_entry["es"]["name"])
			tr_es.add_message(card_entry["es"]["desc"], card_entry["es"]["desc"])
		if card_entry.has("en"):
			tr_en.add_message(card_entry["es"]["name"], card_entry["en"]["name"])
			tr_en.add_message(card_entry["es"]["desc"], card_entry["en"]["desc"])
			
	TranslationServer.add_translation(tr_es)
	TranslationServer.add_translation(tr_en)

func _detect_initial_locale() -> void:
	var detected_lang = "es"
	
	if OS.has_feature("web"):
		# Entorno Web / YouTube Playables: detectar navegador
		var js_code = "(navigator.language || navigator.userLanguage || 'es').substring(0, 2).toLowerCase()"
		var web_lang = JavaScriptBridge.eval(js_code)
		if web_lang != null and str(web_lang).length() >= 2:
			detected_lang = str(web_lang).to_lower()
	else:
		var sys_locale = OS.get_locale_language().to_lower()
		if not sys_locale.is_empty():
			detected_lang = sys_locale
			
	if detected_lang.begins_with("es"):
		set_language("es", false)
	else:
		set_language("en", false)

func set_language(lang: String, show_feedback: bool = true) -> void:
	current_language = "en" if lang.to_lower().begins_with("en") else "es"
	TranslationServer.set_locale(current_language)
	language_changed.emit(current_language)
	
	if show_feedback:
		var feedback_text = "🌐 Idioma: Español (Alt+T)" if current_language == "es" else "🌐 Language: English (Alt+T)"
		var tree = get_tree()
		if tree and tree.root:
			var hud = tree.root.find_child("HUD", true, false)
			if hud and hud.has_method("_show_room_banner"):
				hud._show_room_banner(feedback_text)
			else:
				print("[LocalizationManager] ", feedback_text)

func get_current_locale() -> String:
	return current_language

func is_english() -> bool:
	return current_language == "en"

func is_spanish() -> bool:
	return current_language == "es"

func toggle_language() -> void:
	if current_language == "es":
		set_language("en", true)
	else:
		set_language("es", true)

func get_card_name(card_id: String, fallback: String = "") -> String:
	if CARD_LOCALIZATIONS.has(card_id):
		return CARD_LOCALIZATIONS[card_id][current_language]["name"]
	return fallback

func get_card_desc(card_id: String, fallback: String = "", level: int = 0) -> String:
	if CARD_LOCALIZATIONS.has(card_id):
		var desc: String = CARD_LOCALIZATIONS[card_id][current_language]["desc"]
		if card_id == "bono_oro" and level > 0:
			var gold_val: int = maxi(1, int(floor(float(level) / 2.0)))
			if current_language == "en":
				return desc + " (+%d Gold now)." % gold_val
			else:
				return desc + " (+%d de oro ahora)." % gold_val
		return desc
	return fallback

func get_card_rarity(rarity: String) -> String:
	var upper_r = rarity.to_upper()
	if current_language == "en":
		match upper_r:
			"RARA": return "RARE"
			"COMÚN", "COMUN": return "COMMON"
			"BONO": return "BONUS"
			_: return rarity
	else:
		match upper_r:
			"RARE": return "RARA"
			"COMMON": return "COMÚN"
			"BONUS": return "BONO"
			_: return rarity
