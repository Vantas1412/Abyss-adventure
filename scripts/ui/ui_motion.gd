extends Node
class_name UIMotion

## Movimiento decorativo de la interfaz.
## Usa el "offset_transform" de Control: solo cambia cómo se ve el nodo, no su posición real,
## su área de clic ni el acomodo de los contenedores. No interviene en ninguna mecánica.
##
## - enter() / enter_all(): aparición con rebote, una sola vez.
## - Instancia (add_child): bucles suaves con loop(); los nodos ocultos no se procesan.
## - ambience(): destellos que flotan detrás de un menú.

enum Loop {
	BOB,      # sube y baja con un leve giro
	PULSE,    # late (botones importantes)
	BEAT,     # latido doble (corazones)
	FLIP,     # giro de moneda cada cierto tiempo
	GALLOP,   # trote (toros de la carrera)
	NUDGE     # empujoncito horizontal (flechas)
}

const GLITTER: Texture2D = preload("res://sprites/particles/glitter.png")

var _loops: Array[Dictionary] = []
var _time: float = 0.0

func _process(delta: float) -> void:
	_time += delta
	for i in range(_loops.size() - 1, -1, -1):
		var entry: Dictionary = _loops[i]
		if not is_instance_valid(entry["node"]):
			_loops.remove_at(i)
			continue
		var node: Control = entry["node"]
		if node.is_visible_in_tree():
			_apply(node, entry["kind"], entry["amount"], _time + float(entry["phase"]))

## Anima un nodo en bucle. Si ya tenía un bucle, lo reemplaza.
func loop(node: Control, kind: Loop, amount: float = 1.0, phase: float = 0.0) -> void:
	if not node:
		return
	stop(node)
	_prepare(node)
	_loops.append({"node": node, "kind": kind, "amount": amount, "phase": phase})

func stop(node: Control) -> void:
	for i in range(_loops.size() - 1, -1, -1):
		if not is_instance_valid(_loops[i]["node"]) or _loops[i]["node"] == node:
			_loops.remove_at(i)
	if is_instance_valid(node):
		node.offset_transform_position = Vector2.ZERO
		node.offset_transform_rotation = 0.0
		node.offset_transform_scale = Vector2.ONE

static func _apply(node: Control, kind: Loop, amount: float, t: float) -> void:
	match kind:
		Loop.BOB:
			node.offset_transform_position = Vector2(0.0, sin(t * 2.4) * 6.0 * amount)
			node.offset_transform_rotation = sin(t * 1.7) * 0.035 * amount
		Loop.PULSE:
			node.offset_transform_scale = Vector2.ONE * (1.0 + (0.5 + 0.5 * sin(t * 4.2)) * 0.045 * amount)
		Loop.BEAT:
			var b: float = fmod(t, 1.15)
			var beat: float = maxf(0.0, 1.0 - absf(b - 0.10) / 0.10) + 0.6 * maxf(0.0, 1.0 - absf(b - 0.34) / 0.10)
			node.offset_transform_scale = Vector2.ONE * (1.0 + 0.10 * beat * amount)
		Loop.FLIP:
			var f: float = fmod(t, 5.0)
			node.offset_transform_scale = Vector2(cos(f / 0.7 * TAU) if f < 0.7 else 1.0, 1.0)
		Loop.GALLOP:
			var g: float = sin(t * 7.0)
			node.offset_transform_position = Vector2(0.0, -absf(g) * 9.0 * amount)
			node.offset_transform_scale = Vector2(1.0 - g * 0.025 * amount, 1.0 + g * 0.025 * amount)
			node.offset_transform_rotation = sin(t * 3.5) * 0.03 * amount
		Loop.NUDGE:
			node.offset_transform_position = Vector2(sin(t * 3.4) * 5.0 * amount, 0.0)

static func _prepare(node: Control) -> void:
	node.offset_transform_enabled = true
	node.offset_transform_visual_only = true
	node.offset_transform_pivot_ratio = Vector2(0.5, 0.5)

## Aparición: entra desde `from` (px), creciendo con rebote.
static func enter(node: Control, delay: float = 0.0, from: Vector2 = Vector2(0, 36), from_scale: float = 0.9, duration: float = 0.34) -> void:
	if not node or not node.is_inside_tree():
		return
	_prepare(node)
	if node.has_meta("ui_enter"):
		var old: Tween = node.get_meta("ui_enter")
		if old and old.is_valid():
			old.kill()
	node.modulate.a = 0.0
	node.offset_transform_position = from
	node.offset_transform_scale = Vector2.ONE * from_scale
	var tw := node.create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "modulate:a", 1.0, duration * 0.6).set_delay(delay)
	tw.tween_property(node, "offset_transform_position", Vector2.ZERO, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
	tw.tween_property(node, "offset_transform_scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
	node.set_meta("ui_enter", tw)

## Aparición escalonada de varios nodos.
static func enter_all(nodes: Array, delay: float = 0.0, step: float = 0.05, from: Vector2 = Vector2(0, 36), from_scale: float = 0.9) -> void:
	var i: int = 0
	for n in nodes:
		if n is Control and n.visible:
			enter(n, delay + float(i) * step, from, from_scale)
			i += 1

## Golpe de escala para llamar la atención sobre un nodo que cambió.
static func punch(node: Control, strength: float = 1.25, duration: float = 0.28) -> void:
	if not node or not node.is_inside_tree():
		return
	_prepare(node)
	node.offset_transform_scale = Vector2.ONE * strength
	var tw := node.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(node, "offset_transform_scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Destellos flotando detrás del contenido de un panel a pantalla completa. En modo rendimiento hay menos.
static func ambience(panel: Control, color: Color, amount: int = 22, rise: float = 16.0) -> CPUParticles2D:
	if not panel or panel.has_node("Ambience"):
		return null
	var p := CPUParticles2D.new()
	p.name = "Ambience"
	p.texture = GLITTER
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(0, -2)
	p.initial_velocity_min = rise * 0.5
	p.initial_velocity_max = rise * 1.6
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.14
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, 0.6), Color(color, 0.5), Color(color, 0.0)])
	p.color_ramp = ramp
	panel.add_child(p)
	panel.move_child(p, 0)
	var fit := func():
		p.position = panel.size * 0.5
		p.emission_rect_extents = panel.size * 0.5
	fit.call()
	panel.resized.connect(fit)
	if GameSettings:
		var few: int = maxi(6, amount / 3)
		p.amount = few if GameSettings.is_performance_mode() else amount
		GameSettings.performance_mode_changed.connect(func(on: bool): if is_instance_valid(p): p.amount = few if on else amount)
	return p
