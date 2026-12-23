extends Node2D
class_name EliteTrait

## Convierte a un enemigo normal en ÉLITE con un rasgo. Es un nodo que se le añade antes de
## entrar en la sala, así funciona igual con cualquier enemigo sin tocar su código.

enum Trait { VELOZ, BLINDADO, VAMPIRO, VOLATIL }

const NAMES: Dictionary = {
	Trait.VELOZ: "VELOZ", Trait.BLINDADO: "BLINDADO", Trait.VAMPIRO: "VAMPIRO", Trait.VOLATIL: "VOLÁTIL"
}
const COLORS: Dictionary = {
	Trait.VELOZ: Color(0.25, 0.9, 1.0), Trait.BLINDADO: Color(0.72, 0.8, 1.0),
	Trait.VAMPIRO: Color(1.0, 0.2, 0.35), Trait.VOLATIL: Color(1.0, 0.6, 0.15)
}
const SPEED_PROPS: Array[String] = ["move_speed", "charge_speed", "burrow_speed", "bash_speed"]

var kind: Trait = Trait.VELOZ
var _enemy: CharacterBody2D = null
var _player: Player = null
var _last_hp: int = 0
var _last_shields: int = 0
var _time: float = 0.0
var _tag: Label = null

## Elige un rasgo que tenga sentido para ese enemigo y se lo aplica
static func apply_random(enemy: CharacterBody2D) -> EliteTrait:
	var options: Array = [Trait.BLINDADO, Trait.VAMPIRO]
	if SPEED_PROPS.any(func(p): return p in enemy):
		options.append(Trait.VELOZ)
	if not enemy is ExplosiveEnemy:
		options.append(Trait.VOLATIL)
	return apply(enemy, options.pick_random())

static func apply(enemy: CharacterBody2D, p_kind: Trait) -> EliteTrait:
	var t := EliteTrait.new()
	t.name = "EliteTrait"
	t.kind = p_kind
	t._enemy = enemy
	enemy.set_meta("elite", true)
	var hp_mult: float = 1.3
	if p_kind == Trait.BLINDADO:
		hp_mult = 2.0
	elif p_kind == Trait.VELOZ:
		hp_mult = 1.1
		for p in SPEED_PROPS:
			if p in enemy:
				enemy.set(p, float(enemy.get(p)) * 1.45)
	enemy.max_health = int(ceil(float(enemy.max_health) * hp_mult))
	enemy.current_health = enemy.max_health
	enemy.died.connect(t._on_enemy_died)
	enemy.add_child(t)
	return t

func _ready() -> void:
	var color: Color = COLORS[kind]
	var aura := MinibossAura.new()
	add_child(aura)
	aura.setup(Color(color, 0.9), 62.0, 12.0)
	aura.modulate.a = 0.75
	_tag = Label.new()
	_tag.text = tr(NAMES[kind])
	_tag.add_theme_font_size_override("font_size", 15)
	_tag.add_theme_color_override("font_color", color.lightened(0.35))
	_tag.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.08, 0.95))
	_tag.add_theme_constant_override("outline_size", 6)
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.custom_minimum_size = Vector2(120, 0)
	_tag.position = Vector2(-60, -76)
	add_child(_tag)
	if kind == Trait.VAMPIRO:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player:
			_last_hp = _player.current_health
			_last_shields = _player.shields
			_player.health_changed.connect(_on_player_changed.unbind(2))
			_player.shields_changed.connect(_on_player_changed.unbind(1))

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	# Dos rombos que orbitan: se distingue a un élite aunque haya mucho en pantalla
	for i in range(2):
		var a: float = _time * 2.6 + float(i) * PI
		var p := Vector2(cos(a) * 42.0, sin(a) * 13.0 + 6.0)
		var s: float = 6.0 + sin(a) * 1.5
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 1.3), p + Vector2(s, 0), p + Vector2(0, s * 1.3), p + Vector2(-s, 0)]), COLORS[kind].lightened(0.4))
	if kind == Trait.BLINDADO:
		draw_arc(Vector2(0, 2), 38.0, 0.0, TAU, 6, Color(COLORS[kind], 0.75), 3.5)

## VAMPIRO: se cura cuando es él quien golpea al jugador
func _on_player_changed() -> void:
	var hurt: bool = _player.current_health < _last_hp or _player.shields < _last_shields
	_last_hp = _player.current_health
	_last_shields = _player.shields
	if not hurt or _player.last_damage_source != _enemy or int(_enemy.current_health) <= 0:
		return
	_enemy.current_health = mini(_enemy.max_health, _enemy.current_health + int(ceil(float(_enemy.max_health) * 0.4)))
	var bar: ProgressBar = _enemy.get_node_or_null("HPBar")
	if bar:
		bar.value = _enemy.current_health
	HealEffect.create(_enemy, 40.0, COLORS[kind])

func _on_enemy_died(_e: Node2D) -> void:
	if kind == Trait.VOLATIL and _enemy.is_inside_tree():
		var room := get_tree().get_first_node_in_group("combat_room")
		if room:
			DangerZone.create(room, _enemy.global_position, 92.0, 0.85, COLORS[kind])
	visible = false
