class_name Air
extends RefCounted
## Lüfterräder, Funkenlüfter, Stromschienen und die Sicherung, die einen Treffer abfängt.

const PALE := Color("eef1f0")
const GOLD := Color("ffb02e")
const ORANGE := Color("ff8a45")
const WHITE := Color("fffaf2")
## Zeichen der Sicherung: Kasten mit Draht
const SIGN := [[[-0.2, -0.13], [0.2, -0.13], [0.2, 0.13], [-0.2, 0.13], [-0.2, -0.13]], [[-0.36, 0.0], [-0.1, 0.0], [-0.04, -0.05], [0.04, 0.05], [0.1, 0.0], [0.36, 0.0]]]
const ART := ["gehaeuse", "rad", "nabe", "sicherung-feld", "sicherung-kappen", "zuender", "kreuz", "kreuzq", "kontakt", "platte-mitte", "platte-oben", "platte-unten", "platte-einzel", "platteq-mitte", "platteq-links", "platteq-rechts"]

var _v: LevelView
var _g: Rules
var _low: Pen                  ## unter der Luft: Schienen und Sicherungsfelder
var _pen: Pen
var _cap: Pen                 ## die Sicherung um die Scheibe, eigene Fläche, damit sie mitkippt
var _art := {}
var _rails: Array[Dictionary] = []
var _runs: Array[Dictionary] = []
var _fuses: Array[Dictionary] = []
var _fans: Array[Dictionary] = []
var _rotors: Array[Dictionary] = []
var _time := 0.0
var _had := false
const RING := 0.80             ## Halbmesser des äußeren Kontaktrings am Ziel
var _on := -1.0                ## s, seit die Scheibe eine Sicherung trägt
var _off := -1.0               ## s, seit die Sicherung einen Treffer abgefangen hat
var _dead := false


static func needed(rows: Array) -> bool:
	var all := "".join(rows)
	return ["F", "f", "R", "Q", "X", "H"].any(func(ch): return all.contains(ch))


func _init(view: LevelView) -> void:
	_v = view
	_g = view.g
	for n in ART:
		_art[n] = load("res://art/extra/luft-%s.png" % n)
	_art.wisch = load("res://art/extra/luftwisch.png")
	_low = Pen.make(view, 26, _draw_low)
	_pen = Pen.make(view, 27, _draw)
	_cap = Pen.make(view, 27, _draw_shield)
	_find_rails()
	for y in _g.rows.size():
		for c in 11:
			if _g.rows[y][c] == "H":
				_fuses.append({"x": c - 5.0, "y": float(y), "on": 0.0 if _g.shield else 1.0})
	for i in _g.fans.size():
		_add_fan(_g.fans[i], i)
	for r in _g.rotors:
		_rotors.append({"r": r, "turn": r.x, "shot": _g.volley(r)[0], "load": 0.0, "throw": 0.0})
	_had = _g.shield
	_on = 9.0 if _had else -1.0


func _is(x: float, y: float, kinds: String) -> bool:
	var r := int(Rules._round(y))
	var c := int(Rules._round(x)) + 5
	return kinds.contains(_g.rows[r][c] if r >= 0 and r < _g.rows.size() and c >= 0 and c < 11 else "#")


## Ein Stück mit n Feldern hat n + 1 Kontakte, ein einzelnes steht schräg
func _find_rails() -> void:
	for r in _g.rows.size():
		for c in 11:
			if _g.rows[r][c] != "X":
				continue
			var x := c - 5.0
			var y := float(r)
			var flat := _is(x + 1, y, "X") or _is(x - 1, y, "X")
			var step := Vector2(1, 0) if flat else Vector2(0, 1)
			var before := _is(x - step.x, y - step.y, "X")
			var after := _is(x + step.x, y + step.y, "X")
			var kind := "platteq-" if flat else "platte-"
			kind += "mitte" if before and after else "einzel" if not before and not after else ("rechts" if flat else "unten") if before else "links" if flat else "oben"
			var move := 0.0 if before == after else 0.08 if before else -0.08
			_rails.append({"x": x + step.x * move, "y": y + step.y * move, "art": kind})
			if before:
				continue
			var n := 1
			while _is(x + step.x * n, y + step.y * n, "X"):
				n += 1
			var pins := PackedVector2Array()
			for i in n + 1:
				if n == 1:
					pins.append(Vector2(x, y) + (Vector2(0.25, -0.25) if i else Vector2(-0.25, 0.25)))
				else:
					pins.append(Vector2(x, y) + step * (-0.24 + (n - 0.52) * i / n))
			var long := 1 if flat else n
			_runs.append({"y": y + (long - 1) / 2.0, "h": long, "pins": pins})


## Der Umriss der Luft endet an Wänden
func _add_fan(f: Dictionary, i: int) -> void:
	var free := PackedFloat32Array()
	for k in 96:
		var d := Vector2.from_angle((k + 0.5) / 96.0 * TAU)
		var l := 0.5
		while l < Rules.F_REACH:
			var p := d * l
			if maxf(absf(p.x), absf(p.y)) > 0.5 and _is(f.x + p.x, f.y + p.y, "#FfXRQD"):
				break
			l += 0.05
		free.append(minf(l, Rules.F_REACH))
	var edge := Image.create(96, 1, false, Image.FORMAT_RF)
	for k in 96:
		edge.set_pixel(k, 0, Color(free[k] / Rules.F_REACH, 0, 0))
	var wide := Rules.F_REACH * 2.2
	var air := Fields.make(_v, "swirl", 26)
	air.position = Vector2(f.x, f.y)
	air.add(Rect2(-wide / 2.0, -wide / 2.0, wide, wide))
	for n in 3:
		air.shader.set_shader_parameter("abc"[n], load("res://art/extra/luftdunst%d.png" % n))
	air.shader.set_shader_parameter("edge", ImageTexture.create_from_image(edge))
	air.shader.set_shader_parameter("reach", Rules.F_REACH)
	air.hide()
	_fans.append({"f": f, "turn": float(i), "speed": 0.0, "was": 0.0, "free": free, "air": air})


## Reduzierte Bewegung, auch wenn sie erst in der Pause eingeschaltet wurde
func calm() -> void:
	for r in _fans:
		r.air.shader.set_shader_parameter("still", 1.0 if Kit.calm else 0.0)


static func _noise(i: float) -> float:
	var v := sin(i * 127.1 + 11.7) * 43758.5453
	return (v - floorf(v)) * 2.0 - 1.0


## greift leicht über
static func _snap(k: float) -> float:
	k = clampf(k, 0, 1)
	return 1.0 + 2.2 * pow(k - 1.0, 3) + 1.2 * pow(k - 1.0, 2)


func _seen(y: float, more := 1.5) -> bool:
	return absf(y - _v.cam.y) < _v.tall + more


func draw_frame(dt: float) -> void:
	if not Kit.calm:
		_time += dt * (0.4 + 0.6 * _v.strom)       # am Ziel geht der Strom aus: Lüfter laufen aus, Funken hören auf
	for s in _fuses:
		var free := not _g.shield and _g.safe <= 0.0
		s.on = lerpf(s.on, 1.0 if free else 0.0, 1.0 - exp(-(30.0 if _g.shield else 5.0) * dt))
	var ball := Vector2(_g.x, _g.y)
	for r in _fans:
		var f: Dictionary = r.f
		var all := _cycle()
		var s := fmod(_g.clock + f.shift * all, all)
		var drive: float = f.power * _v.strom
		r.speed = lerpf(r.speed, drive, 1.0 - exp(-(9.0 if drive > r.speed else 6.0 if _v.strom < 1.0 else 4.0) * dt))
		r.turn += dt * (0.7 * _v.strom + 17.0 * r.speed) * (0.15 if Kit.calm else 1.0)
		var far := ball.distance_to(Vector2(f.x, f.y)) / 9.0
		if s < Rules.F_ON and r.was >= Rules.F_ON and far < 1.0:
			_v.cues.append({"type": "luft", "far": far})
		r.was = s
		r.air.visible = r.speed > 0.02 and _seen(f.y, 5.0)
		if r.air.visible:
			r.air.shader.set_shader_parameter("run", _time)
			r.air.shader.set_shader_parameter("power", r.speed)
	for q in _rotors:
		var r: Dictionary = q.r
		var now := _g.volley(r)
		q.load = clampf((now[1] - Rules.R_EVERY * _g.pause + 0.6) / 0.6, 0, 1)
		q.throw = clampf(1.0 - now[1] / 0.3, 0, 1)
		q.turn += dt * _v.strom * r.dir * (2.2 + 13.0 * maxf(q.load * q.load, q.throw)) * (0.15 if Kit.calm else 1.0)
		if q.shot != now[0]:
			q.shot = now[0]
			var far := ball.distance_to(Vector2(r.x, r.y))
			if far < Rules.R_REACH + 2.5:
				_v.cues.append({"type": "funken", "far": clampf((far - 1.5) / (Rules.R_REACH + 1.0), 0, 1)})
	if _g.shield and not _had:
		_on = 0.0
		_off = -1.0
		_v.cues.append({"type": "schild"})
	elif not _g.shield and _had:
		_on = -1.0
		_off = 0.0 if _g.safe > 0.0 else -1.0
		if _off == 0.0:
			_v.cues.append({"type": "schildweg"})
	_had = _g.shield
	var dead: bool = _g._zap and _g.state == "broken"
	if dead and not _dead:
		_v.cues.append({"type": "strom"})
	_dead = dead
	if _on >= 0.0:
		_on += dt
	if _off >= 0.0:
		_off += dt
	_low.refresh()
	_pen.refresh()
	_cap.transform = Transform2D.IDENTITY
	_cap.refresh()
	var at := _v.disc_at
	_cap.transform = Transform2D(_v.lean.x, _v.lean.y, at - _v.lean * at) * _cap.transform


func _cycle() -> float:
	return Rules.F_ON + Rules.F_OFF * _g.pause


func _draw_low() -> void:
	for s in _rails:
		if _seen(s.y):
			_low.img(_art[s.art], s.x, s.y, 1.012)
	for s in _runs:
		if _seen(s.y, s.h):
			_draw_run(s)
	for s in _fuses:
		if not _seen(s.y):
			continue
		var at := Vector2(s.x, s.y)
		_low.img(_art["sicherung-feld"], s.x, s.y)
		for p in SIGN:
			var way := PackedVector2Array()
			for q in p:
				way.append(at + Vector2(q[0], q[1]) * 0.86)
			_low.line(way, Color(PALE, 0.4 + 0.55 * s.on), 0.045, true)
		if s.on > 0.01:
			_glass(_low, at, 1.0, s.on, 1.0, 0.7)
			_low.img(_art["sicherung-kappen"], s.x, s.y, 1.0, 0.0, Color(1, 1, 1, s.on))


## Zwischen den Kontaktköpfen schlägt der Strom über
func _draw_run(s: Dictionary) -> void:
	var tall: bool = s.h > 1
	var pins: PackedVector2Array = s.pins
	for p in pins:
		_low.img(_art.kontakt, p.x, p.y, 0.92)
	for i in range(1, pins.size()):
		var mid := (pins[i - 1] + pins[i]) / 2.0
		_low.glow(mid.x, mid.y, 1.0, Color(Color("ff6a35"), 0.2))
		_bolt(pins[i - 1], pins[i], 0.2 if tall else 0.17, s.y * 13.0 + pins[0].x * 7.0 + i * 29.0, 12 if tall else 9)
	for p in pins:
		_low.glow(p.x, p.y, 0.13, Color("ffe6c4"))


## Gezackte Linie von p nach q
static func _jag(p: Vector2, q: Vector2, wide: float, chance: float, n: int) -> PackedVector2Array:
	var side := (q - p).orthogonal().normalized() * -1.0
	var o := PackedVector2Array([p])
	for k in range(1, n):
		var u := float(k) / n
		var s := wide * sqrt(sin(PI * u)) * (0.62 * _noise(chance + floorf(k / 3.0) * 5.3) + 0.55 * _noise(chance + k * 2.9 + 50.0))
		o.append(p.lerp(q, u) + side * s)
	o.append(q)
	return o


## Entladung, die sich ständig einen neuen Weg sucht. Drei Fäden lösen sich ab, so bleibt es gleich hell
func _bolt(p: Vector2, q: Vector2, wide: float, chance: float, n: int) -> void:
	for f in 3:
		var u := _time * 9.0 + f / 3.0
		var e := floorf(u)
		var a := pow(1.0 - (u - e), 0.7) * _v.strom
		var w := chance + e * 17.3 + f * 71.0
		var way := _jag(p, q, wide, w, n)
		_low.line(way, Color(Color("ff6a2a"), a * 0.12), 0.2)
		_low.line(way, Color(ORANGE, a * 0.5), 0.055)
		_low.line(way, Color(WHITE, a), 0.02 + 0.012 * a)
		# ein Seitenast, der ins Leere greift
		var z := way[1 + int((_noise(w + 3.0) * 0.5 + 0.5) * (n - 2))]
		var turn := (q - p).angle() + 0.9 * signf(_noise(w + 9.0))
		_low.line(_jag(z, z + Vector2.from_angle(turn) * wide * 1.5, wide * 0.4, w + 31.0, 5), Color(WHITE, a * 0.7), 0.014)


## Glasring mit Draht. whole = Anteil des Drahts, der noch da ist: Er brennt oben und unten zugleich weg
func _glass(pen: Pen, at: Vector2, k: float, a: float, whole: float, heat: float) -> void:
	for r in [[0.605, 0.17, "0b0d10", 0.4], [0.605, 0.17, "dfe8ea", 0.11], [0.683, 0.014, "eef4f4", 0.69], [0.527, 0.012, "eef4f4", 0.44]]:
		pen.ring(at.x, at.y, r[0] * k, Color(Color(r[2]), r[3] * a), r[1] * k)
	if whole < 1.0:
		var w := PI / 2.0 * 0.9 * (1.0 - whole)
		for s: float in [-1.0, 1.0]:
			pen.ring(at.x, at.y, 0.605 * k, Color(Color("060607"), 0.6 * a), 0.13 * k, s * PI / 2.0 - w, s * PI / 2.0 + w)
	if whole > 0.02:
		for s: float in [0.0, PI]:
			for z: float in [-1.0, 1.0]:
				var way := PackedVector2Array()
				for i in 25:
					var q := s + z * PI / 2.0 * whole * i / 24.0
					way.append(at + Vector2.from_angle(q) * (0.605 + 0.022 * sin(q * 30.0)) * k)
				pen.line(way, Color(GOLD, 0.22 * heat * a), 0.13 * k)
				pen.line(way, Color(Color("e79a2c"), a), 0.045 * k, true)
				pen.line(way, Color(Color("fff0c4"), a), 0.02 * k)
				if whole < 1.0:
					pen.glow(way[-1].x, way[-1].y, 0.17 * k, Color(Color("ffd9a0"), a))
					pen.glow(way[-1].x, way[-1].y, 0.07 * k, Color(1, 1, 1, a))
	pen.ring(at.x, at.y, 0.655 * k, Color(1, 1, 1, 0.75 * a), 0.022 * k, -2.7, -1.95, true)
	pen.ring(at.x, at.y, 0.655 * k, Color(1, 1, 1, 0.37 * a), 0.022 * k, 0.45, 0.95, true)


func _draw() -> void:
	for r in _fans:
		if _seen(r.f.y, 5.0):
			_draw_fan(r)
	for q in _rotors:
		if _seen(q.r.y, 4.5):
			_draw_rotor(q)


func _draw_fan(r: Dictionary) -> void:
	var f: Dictionary = r.f
	var at := Vector2(f.x, f.y)
	if r.speed > 0.02 and not Kit.calm:       # Staub, den der Wind mitnimmt
		for k in 16:
			var v := _time * (0.8 + 0.25 * (k % 3)) + k * 0.37
			var e := floorf(v)
			var u := v - e
			var a := _noise(k * 7.0 + e * 3.1) * PI + 0.5 * u
			var d := 0.5 + (Rules.F_REACH - 0.6) * (1.0 - pow(1.0 - u, 1.6))
			if d <= r.free[posmod(floori(a / TAU * 96.0), 96)] - 0.1:
				var p := at + Vector2.from_angle(a) * d
				_pen.dot(p.x, p.y, 0.018 + 0.007 * (_noise(k) + 1.0), Color(Color("dfe4e6"), r.speed * 0.7 * sin(PI * minf(1.0, u * 1.05))))
	_pen.img(_art.gehaeuse, f.x, f.y)
	var blur := clampf((r.speed - 0.3) / 0.4, 0, 1)
	_pen.img(_art.rad, f.x, f.y, 1.0, r.turn, Color(1, 1, 1, 1.0 - blur))
	_pen.img(_art.wisch, f.x, f.y, 1.0, r.turn, Color(1, 1, 1, blur))
	_pen.img(_art.nabe, f.x, f.y)
	# Lichtring: füllt sich in der Pause, voll heißt es bläst, dann läuft er wieder leer
	var s: float = r.was
	var on := s < Rules.F_ON
	var full := clampf(1.0 - s / Rules.F_ON if on else (s - Rules.F_ON) / (_cycle() - Rules.F_ON), 0, 1)
	if full > 0.005:
		if on:
			_pen.ring(f.x, f.y, 0.431, Color(PALE, 0.2), 0.09, -PI / 2.0, -PI / 2.0 + TAU * full)
		_pen.ring(f.x, f.y, 0.431, Color(PALE, 1.0 if on else 0.55), 0.032, -PI / 2.0, -PI / 2.0 + TAU * full)


## gezackter Faden: schmaler oranger Rand, weißer Kern
func _thread(way: PackedVector2Array, a: float, w: float) -> void:
	_pen.line(way, Color(ORANGE, a * 0.55), w * 2.6)
	_pen.line(way, Color(WHITE, a), w)


## Zwei Lagen lösen sich ab: der Weg springt, die Helligkeit bleibt. [Zufall, Deckkraft]
func _pair(hz: float, w: float) -> Array:
	var o := []
	for k in 2:
		var u := _time * hz + k / 2.0
		var e := floorf(u)
		o.append([w + e * 17.3 + k * 71.0, 1.0 - 0.75 * absf(2.0 * (u - e) - 1.0)])
	return o


## dreht wie ein Lüfter, lädt sich auf und schleudert dann einzelne Funken heraus
func _draw_rotor(q: Dictionary) -> void:
	var r: Dictionary = q.r
	var at := Vector2(r.x, r.y)
	var sparks: Array[Dictionary] = []
	if _v.strom >= 0.5:
		sparks = _g.sparks(r)
	for f in sparks:
		_pen.glow(f.x, f.y, 0.5, Color(Color("ff7a3a"), 0.2 * (1.0 - pow(f.u, 3))))
	_pen.img(_art.zuender, r.x, r.y)
	_pen.img(_art.kreuz if r.dir > 0.0 else _art.kreuzq, r.x, r.y, 1.0, q.turn)
	# Aufladen: Entladungen kriechen zwischen Nabe und Rand, erst einzelne, dann ringsum
	var heat: float = maxf(q.load, q.throw) * _v.strom
	var k0: float = r.x * 5.0 + r.y * 3.0
	_pen.glow(r.x, r.y, 0.6, Color(Color("ff8a4a"), 0.3 * heat))
	_pen.glow(r.x, r.y, 0.16, Color(WHITE, 0.9 * heat))
	for k in 6:
		var on := clampf(heat * 6.0 - k, 0, 1)
		if on > 0.0:
			for l in _pair(9.0, k0 + k * 37.0):
				var a: float = q.turn + k * TAU / 6.0 * 5.0 + _noise(l[0]) * 0.4
				_thread(_jag(at + Vector2.from_angle(a) * 0.1, at + Vector2.from_angle(a + 0.35) * 0.46, 0.07, l[0], 6), l[1] * on, 0.018)
	for f in sparks:
		_draw_spark(at, f, k0 + q.shot * 11.0 + f.i * 23.0)


func _draw_spark(at: Vector2, f: Dictionary, w0: float) -> void:
	var p := Vector2(f.x, f.y)
	var way := Vector2(f.dx, f.dy)
	if f.wall:                     # schlägt an der Wand ein und verästelt sich kurz
		var u := clampf(f.u * 1.3, 0, 1)
		for l in _pair(9.0, w0):
			for k in 3:
				var a := (-way).angle() + (k - 1) * 1.1 + _noise(l[0] + k) * 0.4
				_thread(_jag(p, p + Vector2.from_angle(a) * 0.34 * (0.7 + 0.3 * _noise(l[0] + k + 9.0)), 0.08, l[0] + k * 5.0, 5), l[1] * (1.0 - u), 0.018)
		return
	# ein kurzer Blitz quer durch die Trefferstelle: in der Mitte dick und weiß, an beiden Enden spitz
	if not _seen(p.y, 0.8):
		return
	var m := _pen.m
	var out := clampf((1.0 - f.u) / 0.12, 0, 1)
	var fore := 0.2 * out
	var long := minf(f.d - 0.42, 0.24 + 0.42 * (1.0 - f.u)) * out
	_pen.glow(p.x, p.y, 0.22, Color(Color("ffb98a"), 0.6 * out))
	for l in _pair(12.0, w0):
		var w: float = l[0]
		var o := PackedVector2Array()
		for k in 7:
			var u := k / 6.0
			var s := pow(maxf(0.0, sin(PI * u)), 0.4) * 0.085 * ((1.0 if k % 2 else -1.0) * 0.55 + 0.75 * _noise(w + k * 3.7))
			o.append((at + way * (f.d + fore - (fore + long) * u) + Vector2(-way.y, way.x) * s) * m)
		for c in [[Color("ff7a35"), 0.05, 0.4], [Color("fffdf8"), 0.0, 1.0]]:
			for k in 6:
				var d := fore - (fore + long) * (k + 0.5) / 6.0
				_pen.draw_line(o[k], o[k + 1], Color(c[0], l[1] * out * c[2]), maxf(1.0, (0.014 + c[1] + 0.034 * maxf(0.0, 1.0 - absf(d) / 0.3)) * m), true)
		for k in 2:                # ein bis zwei Seitenäste, schräg nach vorn
			if k and _noise(w + 5.0) < 0.0:
				continue
			var from := o[2 + 2 * k] / m
			var a := way.angle() + (1.0 if (_noise(w + 1.0) > 0.0) == (k == 0) else -1.0) * (0.7 + 0.3 * _noise(w + k))
			_thread(_jag(from, from + Vector2.from_angle(a) * (0.2 + 0.06 * _noise(w + 8.0 + k)), 0.05, w + k * 13.0, 4), l[1] * out * 0.85, 0.013)


## Sicherung an der Scheibe. Ihr Draht brennt nach einem Treffer mit der Schutzzeit ab
func _draw_shield() -> void:
	if _g.state != "play" and _g.state != "won":
		return
	var at := Vector2(_g.x, _g.y)
	var k := (1.0 + maxf(0.0, _g.h) * 0.2) * (1.0 - _v.sit)
	if _on >= 0.0 and _g.state == "won":
		_hand_over()
	elif _on >= 0.0:
		k *= 1.0 if Kit.calm else 1.0 + 0.35 * (1.0 - _snap(_on / 0.26))
		var a := clampf(_on / 0.12, 0, 1)
		_glass(_cap, at, k, a, 1.0, clampf(_on * 3.0, 0, 1))
		_cap.img(_art["sicherung-kappen"], at.x, at.y, k, 0.0, Color(1, 1, 1, a))
	elif _off >= 0.0 and _g.safe > 0.0:
		var q := _g.safe / Rules.SHIELD
		var a := clampf(q * 6.0, 0, 1)
		_glass(_cap, at, k, a, maxf(0.02, q), 1.0)
		_cap.img(_art["sicherung-kappen"], at.x, at.y, k, 0.0, Color(1, 1, 1, a))
		var u := clampf(_off / 0.22, 0, 1)
		for s: float in [-1.0, 1.0]:      # Zündblitz, wo der Draht reißt
			_cap.glow(at.x, at.y + s * 0.605 * k, 0.45 * k, Color(Color("ffe0ae"), 1.0 - u))


## Am Ziel: Die Sicherung fährt mit in die Fassung. Dort löst sich das Glas, ihr Glühdraht weitet sich zum äußeren Kontaktring
## und zündet ihn. Fertig, bevor die drei Kontaktringe des Ziels angehen
func _hand_over() -> void:
	var done: float = _v.done_t
	var at := _v.disc_at
	var gone := LevelView._ramp(0.12, LevelView.GRIP[0] + 0.06, done)
	if gone < 1.0:
		_glass(_cap, at, 1.0 + 0.06 * gone, 1.0 - gone, 1.0, 1.0)
		_cap.img(_art["sicherung-kappen"], at.x, at.y, 1.0 + 0.12 * gone, 0.0, Color(1, 1, 1, 1.0 - gone))
	if Kit.calm:
		return
	var e := LevelView._ramp(LevelView.DOCK, LevelView.PINS[0] + 0.04, done)
	var a := LevelView._ramp(0.12, 0.24, done) * (1.0 - LevelView._ramp(LevelView.PINS[0], LevelView.PINS[0] + 0.14, done))
	var r := lerpf(0.605, RING, e)
	_cap.ring(at.x, at.y, r, Color(GOLD, 0.30 * a), 0.16)
	_cap.ring(at.x, at.y, r, Color(Color("ffc15a"), a), 0.045)
	_cap.ring(at.x, at.y, r, Color(Color("fff0c4"), a), 0.018)
