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
## Kupplung zwischen Scheibe und Batterie: Ausfahren, Schließen, Einfahren in s, Spreizung in Feldern
const SHOE_OUT := 0.12
const SHOE_SHUT := 0.10
const SHOE_IN := 0.18
const SPREAD := 0.12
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
var _hook := {"p": {}, "t": 0.0, "pull": 0.0, "turn": 0.0, "step": 0.0, "off": -1.0, "torn": false, "loud": false}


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
	_couple(dt)
	for z in _cells:
		_move(z, dt)
	_pen.refresh()


## Stand der Kupplung aus dem Spielstand: tow haftet, tear steigt bis zum Abreißen
func _couple(dt: float) -> void:
	var p := _g.tow
	var k := _hook
	if p:
		var turn := atan2(p.y - _g.y, p.x - _g.x)
		if not is_same(k.p, p) or k.off >= 0.0:
			k.p = p
			k.t = 0.0
			k.pull = 0.0
			k.turn = turn
			k.off = -1.0
		k.t += dt
		k.step = wrapf(turn - k.turn, -PI, PI)
		k.turn = turn
	elif k.p:
		if k.off < 0.0:
			k.off = 0.0
			k.torn = k.p.state == "loose" and _g.h <= 0.0
		k.off += dt
		if k.off > SHOE_IN:
			k.p = {}
	var tear: float = p.tear if p else 0.0
	if tear > 0.1 and not k.loud:
		_v.cues.append({"type": "strain"})
	k.loud = tear > (0.0 if k.loud else 0.1)
	var pull := clampf((tear - 0.05) / (Rules.B_TEAR - 0.05), 0, 1)
	k.pull = lerpf(k.pull, pull, 1.0 - exp(-(30.0 if pull > k.pull else 14.0) * dt))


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
		if is_same(_g.tow, p):         # hängt starr an der Kupplung
			z.r += _hook.step
		elif n.length() < 1.1:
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
	if _hook.p:
		_draw_hook()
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
	var give := 0.1 * sin(_hook.off / SHOE_IN * PI) if _hook.torn and _hook.off >= 0.0 and is_same(_hook.p, p) and not Kit.calm else 0.0
	_pen.img(_art.mark, p.x, y, s, z.r + give, Color(1, 1, 1, a))
	if dark > 0.0:
		_pen.dot(p.x, y, 0.42 * s, Color(0, 0, 0, 0.75 * dark * a))
	if z.sit > 0.0:
		_pen.ring(p.x, p.y, 0.385, Color(0, 0, 0, 0.5 * z.sit), 0.05, PI, PI * 1.5 + 0.3)


## Zwei Polschuhe kommen unter dem Rand der Scheibe hervor, greifen über den Rand der Batterie und füllen die Zwickel neben der Berührstelle
func _draw_hook() -> void:
	const N := 10
	const APART := 0.9             # Mitte der Scheibe bis Mitte der Batterie
	var k := _hook
	var gone := _soft(clampf(k.off / SHOE_IN, 0, 1)) if k.off >= 0.0 else 0.0
	var out := _soft(clampf(k.t / SHOE_OUT, 0, 1)) * (1.0 - gone)
	var u := clampf((k.t - SHOE_OUT) / SHOE_SHUT, 0, 1)
	var shut := _soft(u) if Kit.calm else _snap(u)
	var side: float = 0.07 * (1.0 - shut) + SPREAD * maxf(k.pull, gone)
	var back := -0.26 * (1.0 - out)
	var on: float = clampf((k.t - SHOE_OUT - SHOE_SHUT) / 0.12, 0, 1) * (1.0 - 0.8 * k.pull) * (1.0 - clampf(gone * 3.0, 0, 1))
	var ball := Vector2(_g.x, _g.y)
	var cx := cos(k.turn)
	for s: float in [1.0, -1.0]:
		var to := func(x: float, y: float) -> Vector2: return ball + Vector2(back + x, s * (side + y)).rotated(k.turn)
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var tone_l := PackedColorArray()
		var tone_r := PackedColorArray()
		for i in N + 1:
			var y := 0.1 + 0.185 * i / N
			var xl := sqrt(0.48 * 0.48 - y * y) - 0.09
			var xr := minf(APART - sqrt(0.42 * 0.42 - y * y) + 0.085, 0.605) - 0.05 * pow(clampf((float(i) / N - 0.75) / 0.25, 0, 1), 2)
			left.append(to.call(xl, y))
			right.append(to.call(xr, y))
			tone_l.append(_steel(xl, cx))
			tone_r.append(_steel(xr, cx))
		var rim := left.duplicate()
		for i in N + 1:
			rim.append(right[N - i])
		var shade := PackedVector2Array()
		for q in rim:
			shade.append(q + Vector2(0.03, 0.04))
		_pen.area(shade, Color(0, 0, 0, 0.67))
		rim.append_array([rim[0], rim[1]])
		_pen.line(rim, Color("050607"), 0.05)
		for i in N:
			_pen.draw_polygon(PackedVector2Array([left[i] * _pen.m, right[i] * _pen.m, right[i + 1] * _pen.m, left[i + 1] * _pen.m]), PackedColorArray([tone_l[i], tone_r[i], tone_r[i + 1], tone_l[i + 1]]))
		_pen.line(rim, Color("9ba2a4"), 0.022)
		_pen.line(rim, Color("e9ecec") if s * -cx > 0.0 else Color("c3c8ca"), 0.013)
		_pen.line(PackedVector2Array([to.call(sqrt(0.48 * 0.48 - 0.225 * 0.225) - 0.02, 0.225), to.call(APART - sqrt(0.42 * 0.42 - 0.225 * 0.225) + 0.01, 0.225)]), Color("2a2e30"), 0.02)
		# Goldkontakt an der Berührstelle: hat er Verbindung, leuchtet er ruhig
		var pin := PackedVector2Array([to.call(0.475, 0.112), to.call(0.565, 0.112), to.call(0.565, 0.164), to.call(0.475, 0.164)])
		_pen.area(pin, Color("6a5222"))
		if on > 0.0:
			var mid: Vector2 = to.call(0.52, 0.138)
			_pen.glow(mid.x, mid.y, 0.14, Color(AMBER, 0.55 * on))
			_pen.area(pin, Color(Color("ffc353"), on))


## Stahl, das Licht kommt immer von oben links
static func _steel(x: float, cx: float) -> Color:
	var v := clampf((x - 0.49 + 0.16 * cx) / (0.32 * cx), 0, 1) if absf(cx) > 0.02 else 0.5
	return Color("7d8487").lerp(Color("aeb4b6"), v * 2.0) if v < 0.5 else Color("aeb4b6").lerp(Color("6b7174"), v * 2.0 - 1.0)
