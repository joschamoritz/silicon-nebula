class_name Latch
extends RefCounted
## Schieberätsel: Knopfzellen, Halter mit Leitung, Drehriegel und Rückholtaste.

## Ablauf nach dem Einrasten in Sekunden
const GRAB := [0.22, 0.42]
const POWER := [0.35, 0.70]
const TURN := [0.65, 0.95]
const OPEN := [0.95, 1.65]
const DROP := 0.45
const LIFT := 0.3
const LAY := 0.24
const REST := -0.42            ## lose liegt die Zelle schräg, im Halter steht das Plus gerade
const AMBER := Color("ffb02e")
const PRINT := Color("dfe1de")

var _v: LevelView
var _g: Rules
var _pen: Pen
var _art := {}
var _cells: Array[Dictionary] = []
var _keys: Array[Dictionary] = []
var _holders: Array[Dictionary] = []
var _gates: Array[Dictionary] = []
var _dt := 0.0


func _init(view: LevelView) -> void:
	_v = view
	_g = view.g
	for n in ["zelle", "sockel", "kralleL", "kralleR", "schiene", "fluegelL", "fluegelR", "dreh", "kontakt", "taster", "kappe"]:
		_art[n] = load("res://art/extra/riegel-%s.png" % n)
	_art.mark = load("res://art/extra/riegelpraegung.png")
	_pen = Pen.make(view, 26, _draw)
	for p in _g.parts:
		_cells.append({"p": p, "r": REST, "x": p.x, "y": p.y, "gone": "", "away": 0.0, "lay": -1.0, "from": INF, "sit": 0.0, "holder": {}})
	for y in _g.rows.size():
		for c in 11:
			if _g.rows[y][c] == "r":
				_keys.append({"x": c - 5.0, "y": float(y), "deep": 0.0})
	for l in _g.latches:
		_gates.append({"l": l, "t": -1.0})
	for i in _gates.size():
		var own := []
		for s in _g.sockets:
			if _g._latch_of(s.y) == i:
				own.append({"s": s, "gate": _gates[i], "t": -1.0})
		own.sort_custom(func(a, b): return a.s.x < b.s.x)
		for k in own.size():
			var h: Dictionary = own[k]
			h.port = 0.0 if own.size() == 1 else 0.72 if k else -0.72
			_wire(h)
			_holders.append(h)


## Weg der Leitung: aus dem Halter nach oben, unter 45 Grad auf die Reihe vor dem Riegel, dann in den Kontakt
func _wire(h: Dictionary) -> void:
	const F := 0.28
	var x: float = h.s.x
	var l: float = h.gate.l.y
	var port: float = h.port
	var y := l + 1.0
	var far := absf(port - x)
	var z := signf(port - x)
	var p := PackedVector2Array([Vector2(x, h.s.y - 0.44)])
	if far < 0.05:
		p.append(Vector2(x, l + 0.56))
	elif far < 2.0 * F:
		p.append_array([Vector2(x, y + far / 2.0), Vector2(port, y - far / 2.0), Vector2(port, l + 0.56)])
	else:
		p.append_array([Vector2(x, y + F), Vector2(x + z * F, y), Vector2(port - z * F, y), Vector2(port, y - F), Vector2(port, l + 0.56)])
	var n := 0.0
	for i in range(1, p.size()):
		n += p[i].distance_to(p[i - 1])
	h.way = p
	h.long = n


static func _upto(p: PackedVector2Array, long: float) -> PackedVector2Array:
	var o := PackedVector2Array([p[0]])
	for i in range(1, p.size()):
		var l := p[i].distance_to(p[i - 1])
		if l >= long:
			o.append(p[i - 1].lerp(p[i], long / l))
			break
		long -= l
		o.append(p[i])
	return o


static func _ramp(span: Array, t: float) -> float:
	return clampf((t - span[0]) / (span[1] - span[0]), 0, 1)


static func _soft(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## schießt leicht über das Ziel
static func _snap(k: float) -> float:
	return 1.0 + 2.2 * pow(k - 1.0, 3) + 1.2 * pow(k - 1.0, 2)


## zieht an, läuft an den Anschlag, setzt sich
static func _slide(k: float) -> float:
	return 1.03 * pow(_soft(k / 0.8), 1.25) if k < 0.8 else 1.0 + 0.03 * pow(cos((k - 0.8) / 0.2 * PI / 2.0), 2)


func _seen(y: float) -> bool:
	return absf(y - _v.cam.y) < _v.tall + 2.0


func draw_frame(dt: float) -> void:
	_dt = dt
	for h in _holders:
		if h.s.full:
			h.t = 0.0 if h.t < 0.0 else h.t + dt
	for k in _gates:
		if k.l.open or k.l.left > 0.0:
			k.t = 0.0 if k.t < 0.0 else k.t + dt
	for t in _keys:                 # gibt unter der Scheibe nach
		var on := Vector2(_g.x - t.x, _g.y - t.y).length() < 0.62 and _g.h < 0.3
		t.deep = lerpf(t.deep, 1.0 if on else 0.0, 1.0 - exp(-(30.0 if on else 12.0) * dt))
	for z in _cells:
		_move(z, dt)
	_pen.refresh()


## Drehung und Lage einer Zelle zwischen den Zuständen
func _move(z: Dictionary, dt: float) -> void:
	var p: Dictionary = z.p
	var step := Vector2(p.x - z.x, p.y - z.y)
	z.x = p.x
	z.y = p.y
	if p.state == "lost":
		if z.gone == "":
			z.gone = "lift" if p.t > 0.5 else "drop"
			z.away = 0.0
		z.away += dt
		if z.gone == "drop" and not Kit.calm:
			z.r += dt * 1.6
		return
	if z.gone != "":
		z.gone = ""
		z.lay = 0.0
		z.r = REST
	if z.lay >= 0.0:
		z.lay = z.lay + dt if z.lay + dt < LAY else -1.0
	if p.state == "set":
		if z.from == INF:
			z.from = wrapf(z.r, -PI, PI)
			for h in _holders:
				if h.s.x == p.to_x and h.s.y == p.to_y:
					z.holder = h
		var t: float = z.holder.t if z.holder else 1.0
		var u := clampf(t / 0.5, 0, 1)
		z.r = z.from * (1.0 - (_soft(u) if Kit.calm else _snap(u)))
		z.sit = _soft(clampf(t / 0.36, 0, 1))
		return
	z.from = INF
	z.sit = 0.0
	if step.length() <= 0.5 and dt > 0.0:
		var n := Vector2(p.x - _g.x, p.y - _g.y)
		if n.length() < 1.1:
			z.r += clampf(n.normalized().cross(step / dt) * -1.5, -2.5, 2.5) * dt


func _draw() -> void:
	for k in _gates:
		if _seen(k.l.y):
			_draw_gate(k)
	for h in _holders:
		if _seen(h.s.y) or _seen(h.gate.l.y):
			_draw_wire(h)
	for t in _keys:
		if _seen(t.y):
			_draw_key(t)
	for h in _holders:
		if _seen(h.s.y):
			_pen.img(_art.sockel, h.s.x, h.s.y)
	for i in _cells.size():
		var p: Dictionary = _cells[i].p
		if _seen(p.home_y):
			for k in 4:
				_pen.ring(p.home_x, p.home_y, 0.49, Color(PRINT, 0.42), 0.022, k * TAU / 4.0 + 0.3, (k + 1) * TAU / 4.0 - 0.3)
			var size := maxi(1, roundi(0.15 * _pen.m))
			_pen.draw_string(Kit.font(600, 0), Vector2(p.home_x + 0.27, p.home_y + 0.56) * _pen.m, "BT%d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 0.5 * _pen.m, size, Color(PRINT, 0.42))
	for z in _cells:
		if _seen(z.p.y):
			_draw_cell(z)
	for h in _holders:              # Krallen über dem Zellenrand
		if _seen(h.s.y):
			var k: float = 0.0 if h.t < 0.0 else _ramp(GRAB, h.t) if Kit.calm else _snap(_ramp(GRAB, h.t))
			var a := 0.5 - 0.085 * k
			_pen.img(_art.kralleL, h.s.x - a, h.s.y)
			_pen.img(_art.kralleR, h.s.x + a, h.s.y)


## Führung, die Flügel laufen in die Wand, der Drehriegel sitzt auf dem linken Flügel
func _draw_gate(k: Dictionary) -> void:
	var y: float = k.l.y
	_pen.cut(_art.schiene, 0, y, -1.6, 1.6)
	var t: float = k.t
	var turn := 0.0 if t < 0.0 else _soft(_ramp(TURN, t))
	var open := 0.0 if t < 0.0 else _ramp(OPEN, t) if Kit.calm else _slide(_ramp(OPEN, t))
	var s := open * 2.2
	if open < 1.0:
		_pen.cut(_art.fluegelR, 0.64 + s, y, -1.6, 1.6)
		_pen.cut(_art.fluegelL, -0.64 - s, y, -1.6, 1.6)
		if s < 1.2:
			_pen.img(_art.dreh, -s, y, 1.0, turn * PI / 2.0)
	for z: float in [-1.0, 1.0]:
		var a := Color(0, 0, 0, 0.8)
		var b := Color(0, 0, 0, 0)
		_pen.draw_polygon(PackedVector2Array([Vector2(z * 1.6, y - 0.42) * _pen.m, Vector2(z * 1.42, y - 0.42) * _pen.m, Vector2(z * 1.42, y + 0.42) * _pen.m, Vector2(z * 1.6, y + 0.42) * _pen.m]), [a, b, b, a])


## Leitungen und Kontakte: tot mattes Messing, mit Zelle ruhiges Bernstein
func _draw_wire(h: Dictionary) -> void:
	var k := 0.0 if h.t < 0.0 else _ramp(POWER, h.t)
	var y: float = h.gate.l.y + 0.62
	var way: PackedVector2Array = h.way
	for l in [["0a0b0d", 0.46], ["000000", 0.21], ["5f4a22", 0.14]]:
		_pen.line(way, Color(l[0]), l[1], true)
	var edge := PackedVector2Array()
	for p in way:
		edge.append(p - Vector2(0.045, 0.045))
	_pen.line(edge, Color("a08243"), 0.022)
	_pen.img(_art.kontakt, h.port, y)
	if k > 0.0:
		var lit := _upto(way, h.long * k)
		for l in [[Color(AMBER, 0.10), 0.34], [Color(AMBER, 0.2), 0.22], [AMBER, 0.13], [Color("ffe2a0"), 0.04]]:
			_pen.line(lit, l[0], l[1], l[1] < 0.2)
	if k >= 1.0:
		_pen.glow(h.port, y, 0.32, Color(AMBER, 0.5))
		_pen.area([Vector2(h.port - 0.14, y - 0.035), Vector2(h.port + 0.14, y - 0.035), Vector2(h.port + 0.14, y + 0.035), Vector2(h.port - 0.14, y + 0.035)], Color("ffc353"))


func _draw_key(t: Dictionary) -> void:
	_pen.img(_art.taster, t.x, t.y)
	var s: float = 1.0 - 0.07 * t.deep
	var ink := Color(Color("e4e6e3"), 0.9 - 0.25 * t.deep)
	_pen.img(_art.kappe, t.x, t.y, s)
	_pen.ring(t.x, t.y, 0.145 * s, ink, 0.05 * s, -0.5, PI * 1.42)
	var at := Vector2(t.x, t.y)
	_pen.area([at + Vector2(0.035, -0.255) * s, at + Vector2(0.035, -0.055) * s, at + Vector2(-0.115, -0.155) * s], ink)


func _draw_cell(z: Dictionary) -> void:
	var p: Dictionary = z.p
	var k := 1.0
	var a := 1.0
	var high := 0.0
	var dark := 0.0
	if z.gone == "drop":
		var u := clampf(z.away / DROP, 0, 1)
		k = 1.0 - 0.62 * u * u
		dark = u
		a = 1.0 if u < 0.75 else 1.0 - (u - 0.75) * 4.0
	elif z.gone == "lift":
		high = _soft(clampf(z.away / LIFT, 0, 1))
		a = 1.0 - high
	elif z.lay >= 0.0:
		var u: float = z.lay / LAY
		high = pow(1.0 - u, 2)
		a = clampf(u * 3.0, 0, 1)
	k *= 1.0 - 0.035 * z.sit
	if a <= 0.0:
		return
	var y: float = p.y - high * 0.25
	var s := k * (1.0 + high * 0.45)
	if z.gone != "drop":
		var d: float = 0.075 * (1.0 - z.sit) + high * 0.4
		_pen.fit(_v.layers.disc_shade.map, p.x + d * 0.75, p.y + d, 1.14, 1.14, 0.0, Color(1, 1, 1, (0.75 - 0.45 * high) * (1.0 - 0.9 * z.sit) * a))
	_pen.img(_art.zelle, p.x, y, s, 0.0, Color(1, 1, 1, a))
	_pen.img(_art.mark, p.x, y, s, z.r, Color(1, 1, 1, a))
	if dark > 0.0:
		_pen.dot(p.x, y, 0.42 * s, Color(0, 0, 0, 0.75 * dark * a))
	if z.sit > 0.0:
		_pen.ring(p.x, p.y, 0.385, Color(0, 0, 0, 0.5 * z.sit), 0.05, PI, PI * 1.5 + 0.3)
