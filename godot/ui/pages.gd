class_name Pages
extends RefCounted
## Die Seiten des Platinenmenüs: Lage der Teile, Leitungen und Tasten.
## Jede Seite liefert main (Taste, die der Lüfter auslöst), head (Name der Seite, sichtbar nur mit title), wires, low (unter dem Strom), high (darüber), items und texts.

const DR := 56.0
const ML := 7.0                ## Rand, an dem die Anschlüsse zu den Nachbarseiten laufen
const STAR := ["Ziel erreicht", "alle Zellen", "ohne Verlust"]
const WALLS := "#TtUV[]{}MWXFfRQ137982 "
const GAP := 4                 ## Felder zwischen zwei Bahnen des Levelbilds
const ZONES := [["Kartenrand", 1, 3], ["Signalwege", 4, 6], ["Speicher", 7, 8], ["Kühlung und Strom", 9, 12], ["Kern", 13, 15]]
const ZONE_TONE := [294, 330, 370, 440, 494]

var k: Kit
var vw := 375.0
var vh := 812.0
var top := 0.0                 ## sicherer Rand oben
var DY := 690.0                ## Mitte des Lüfters
var levels: Array              ## n, name, rows, cells, stars, open
var sel := 1
var level := 1
var was := 0                   ## Level, bei dem der Strom zuletzt lag, 0: Seite noch nicht gesehen
var seen := 0                  ## nächstes Level beim letzten Blick auf die Seite
var result := {}
var sound := true
var music := true
var tilt := false
var text := "godot"            ## offener Lizenztext: godot, sora oder die Nummer einer Komponente
var text_from := "info"
var ball := {}                 ## Libelle: Mitte und Größe, wenn die Nullpunktseite offen ist
var _halo := Kit.radial([[0.0, "ff961457"], [0.1, "ff961457"], [1.0, "ff8c0a00"]])
var _shade := Kit.radial([[0.0, "000000ff"], [0.72, "000000cc"], [1.0, "00000000"]])
var _steel := GradientTexture2D.new()
var _key := GradientTexture2D.new()
var _sweep := GradientTexture2D.new()
var _shine := Kit.radial([[0.0, "ffa01e80"], [0.13, "ffa01e80"], [1.0, "ff8c0a00"]])
var _warmth := Kit.radial([[0.0, "ffb02e66"], [1.0, "ffb02e00"]])
var _spark := Kit.radial([[0.0, "fff8e6ff"], [0.184, "ffcf6bff"], [0.354, "ffb02e55"], [0.5, "ffb02e00"], [1.0, "ffb02e00"]], 64)
var _air := {}


func _init() -> void:
	_steel.gradient = Kit._ramp([[0.0, "d9dddd"], [0.45, "7d8386"], [1.0, "34383a"]])
	_steel.fill_to = Vector2(1, 1)
	_key.gradient = Kit._ramp([[0.0, "fff3cf"], [0.45, "ffcf6b"], [1.0, "ff9f1a"]])
	_key.fill = GradientTexture2D.FILL_RADIAL
	_key.fill_from = Vector2(0.38, 0.34)
	_key.fill_to = Vector2(1.13, 0.34)
	_sweep.gradient = Kit._ramp([[0.0, "ffffff00"], [0.5, "fffbe6cc"], [1.0, "ffffff00"]])
	_sweep.width = 128
	_sweep.height = 1
	for n in ["gehaeuse", "rad", "nabe"]:
		_air[n] = load("res://art/extra/luft-%s.png" % n)


func small() -> bool:
	return vh < 700


func top0() -> float:
	return top + (18.0 if small() else 26.0)


func low() -> float:
	return DY - DR - 14


func build(m: String) -> Dictionary:
	match m:
		"info": return _info()
		"parts", "text": return _reader(m)
		"setup": return _setup(false)
		"none": return _setup(true)
		"zero": return _zero()
		"levels": return _levels()
		"settings": return _settings()
		"pause": return _halt()
	return _end()


func off() -> bool:
	return result.get("won", false) and level == levels.size()


static func V(x: float, y: float) -> Vector2:
	return Vector2(x, y)


# ---------------------------------------------------------------- Bausteine der Seiten
func btn(id: String, x: float, y: float, w: float, h: float, lots := [], texts := [], more := {}) -> Dictionary:
	var o := {"id": id, "r": Rect2(x, y, w, h), "lots": lots.map(func(q): return [q[0], x + q[1], y + q[2], q[3]]), "texts": texts}
	for t in texts:
		t.x += x
		t.y += y
	o.merge(more)
	return o


## Beschriftung einer Taste, al: 0 links, 0.5 Mitte, 1 rechts
func tx(t: String, sub: String, x: float, y: float, w: float, al := 0.0, lab := false) -> Dictionary:
	var size := (13.5 if small() else 14.0) if lab else (16.0 if small() else 18.0)
	return {"t": Words.t(t), "sub": Words.t(sub), "x": x + w * al, "y": y, "al": al, "size": size, "gap": -0.01 if lab else -0.02}


func pin(id: String, p: Vector2, size := 0.62) -> Dictionary:
	return btn(id, p.x - 24, p.y - 24, 48, 48, [["lot", 24, 24, size]], [], {"pin": true})


# Eine Platine: Jede Seite liegt rechts neben der, von der man kommt (Menu._place). Was rechts hinausläuft, kommt links
# auf gleicher Höhe an: das Sechserbündel aus corners() und eine Bahn auf Höhe der Überschrift.
func port() -> float:
	return top0() + 15


func seam(id: String, p: Array, r := 5.0) -> Dictionary:
	return {"id": id, "p": p, "r": r, "quiet": true}


func from_left(p: Array) -> Dictionary:
	return seam("in", [V(-8, port()), V(ML, port())] + p)


func to_right(id: String, p: Array) -> Dictionary:
	return seam("x-" + id, p + [V(vw + 8, port())])


func via_disc() -> Dictionary:
	return from_left([V(ML, DY), V(vw / 2 - DR + 4, DY)])


func from_disc(id: String) -> Dictionary:
	return to_right(id, [V(vw / 2 + DR - 4, DY), V(vw - ML, DY), V(vw - ML, port())])


func from_pad(id: String) -> Dictionary:
	return to_right(id, [V(vw - 44, port())])


func corners() -> void:
	for q in [-1, 1]:
		k.bundle([V(vw / 2 + q * (vw / 2 + 8), DY + 62), V(vw / 2 + q * (vw / 2 - 50), DY + 62), V(vw / 2 + q * (vw / 2 - 50), vh + 8)], 6)


## Schiene: dünne Bahn auf Höhe der Anschlüsse, darin ein paar Bauteile. a, b: Durchkontaktierung am Anfang und Ende
func rail(x0: float, x1: float, a := false, b := true) -> void:
	var y := port()
	k.trace([V(x0, y), V(x1, y)], 1.6, 0.75)
	if a:
		k.put("via", x0, y, 0.9)
	if b:
		k.put("via", x1, y, 0.9)
	var l := x1 - x0
	for i in 3 if l > 150 else 2 if l > 90 else 0:
		k.put("c1" if i == 1 else "r1", x0 + l * 0.36 + i * 20, y, 0.85)


func settings_button() -> Dictionary:
	return btn("set", vw - 172, top0() - 9, 152, 48, [["lot", 128, 24, 0.56]], [tx("Einstellungen", "", 0, 14, 108, 1.0, true)])


## Goldene Linie des echten Levelplans, liegend: Start links oben. Lange Level laufen in mehreren Bahnen hin und zurück
func plan(n: int, x: float, y: float, w: float, h: float) -> void:
	var r: Array = levels[n - 1].rows
	var long := r.size()
	var lanes := 1
	var u := 0.0
	for i in range(1, 7):
		var v := minf(minf(w / ceilf(long / float(i)), h / (i * 11 + (i - 1) * GAP)), 4.6)
		if v > u * 1.12:
			u = v
			lanes = i
	var m := ceili(long / float(lanes))
	var o := V(x + (w - u * m) / 2, y + (h - u * (lanes * 11 + (lanes - 1) * GAP)) / 2)
	var thick := maxf(0.75, u * 0.26)
	var edges := []
	for s in lanes:
		# a: Spalte, t: Reihe ab dem Anfang der Bahn
		var f := func(a: int, t: int) -> bool:
			var b := long - 1 - s * m - t
			return a >= 0 and b >= 0 and b < long and a < r[b].length() and not WALLS.contains(r[b][a])
		var to := func(a: float, t: float) -> Vector2:
			return o + V(m - t if s % 2 else t, s * (11 + GAP) + (11 - a if s % 2 else a)) * u
		for a in 12:                                  # Flächen und Kanten, zu langen Stücken zusammengefasst
			var floor_ := -1
			var wall := -1
			for t in m + 1:
				var free: bool = a < 11 and t < m and f.call(a, t)
				if free and floor_ < 0:
					floor_ = t
				elif not free and floor_ >= 0:
					k.area([to.call(a, floor_), to.call(a + 1, floor_), to.call(a + 1, t), to.call(a, t)], Color(Kit.GOLD, 0.13), false)
					floor_ = -1
				var edge: bool = t < m and f.call(a, t) != f.call(a - 1, t)
				if edge and wall < 0:
					wall = t
				elif not edge and wall >= 0:
					edges.append([to.call(a, wall), to.call(a, t)])
					wall = -1
		for t in m + 1:
			var wall := -1
			for a in 12:
				var edge: bool = a < 11 and f.call(a, t) != f.call(a, t - 1) and not (t == 0 and not f.call(a, 0)) and not (t == m and f.call(a, m))
				if edge and wall < 0:
					wall = a
				elif not edge and wall >= 0:
					edges.append([to.call(wall, t), to.call(a, t)])
					wall = -1
	for e in edges:
		var d: Vector2 = (e[1] - e[0]).normalized() * thick / 2
		k.line([e[0] - d + V(0.6, 0.8), e[1] + d + V(0.6, 0.8)], Color(0, 0, 0, 0.7), 1.4)
	for e in edges:
		var d: Vector2 = (e[1] - e[0]).normalized() * thick / 2
		k.line([e[0] - d, e[1] + d], Kit.GOLD, thick)
	for s in lanes - 1:                               # Kehren: kurze Klammer von Bahn zu Bahn
		var d := -1 if s % 2 else 1
		var e := o.x + (0.0 if s % 2 else m * u)
		var y1 := o.y + (s * (11 + GAP) + 5.5) * u
		var y2 := y1 + (11 + GAP) * u
		k.line([V(e + d * 2, y1), V(e + d * 5, y1), V(e + d * 7, y1 + 2), V(e + d * 7, y2 - 2), V(e + d * 5, y2), V(e + d * 2, y2)], Kit.GOLD, 1.2)
	for b in long:
		for a in 11:
			if "cozZ".contains(r[b][a]):
				var t := long - 1 - b
				var s := t / m
				var q := V(m - t % m - 0.5 if s % 2 else t % m + 0.5, s * (11 + GAP) + (10.5 - a if s % 2 else a + 0.5))
				k.dot(o + q * u, maxf(0.95, u * 0.36), Color("ffcf6b"))


func goals(have: Array, y: float, size: float, x0: float, x1: float) -> Array:
	return range(3).map(func(i): return {"x": x0 + (x1 - x0) * (i + 0.5) / 3, "y": y, "k": size, "on": have[i], "t": STAR[i]})


func draw_goals(g: Array) -> void:
	for q in g:
		if q.on:
			k.glow(_halo, V(q.x, q.y), 44 * q.k)
		k.put("zelle" if q.on else "leer", q.x, q.y, q.k)


func goal_texts(g: Array) -> void:
	for q in g:
		k.row(Words.t(q.t), q.x, q.y + 24 * q.k + 3, 14.4, 12, 600 if q.on else 400, Kit.PRINT if q.on else Kit.MATT, 0.5)


## Der Prozessor zeigt Nummer, Name, Sterne und Plan eines Levels
func chip(n: int, x: float, y: float, w: float, h: float) -> Callable:
	var l: Dictionary = levels[n - 1]
	var tight := h < 236
	var size := 0.62 if tight else 0.9
	var ny := y + (24 if tight else 32)
	var ns := 34.0 if tight else minf(74, h * 0.3)
	var pl := h * (0.2 if tight else 0.23)
	var g := goals(l.stars, y + h * (0.5 if tight else 0.52), size, x + 16, x + w - 16)
	return func():
		draw_goals(g)
		plan(n, x + 26, y + h - pl - (20 if tight else 24), w - 52, pl)
		k.row(str(l.n), x + 26, ny, ns * 0.8, ns, 700, Kit.PRINT, 0, -0.06)
		var fs := 25.0 if not tight else 18.0 if small() else 21.0
		k.row(l.name, x + 26 + ns * (1.35 if l.n > 9 else 0.78), ny + ns * 0.78 - (20 if tight else 25), fs * 1.1, fs, 700, Kit.PRINT, 0, -0.035)
		goal_texts(g)


# ---------------------------------------------------------------- Steuerung: Sensor und Tastfläche
func _setup(none: bool) -> Dictionary:
	var ct := top0() + (42 if small() else 54)
	var cb := low()
	var av := cb - ct
	var q := minf(1, minf((vw / 2 - 20) / 152, (av - 54) / 150))
	var cw := 152 * q
	var stag := clampf(av - cw - 70, 0, 120)
	var xl := 22 + cw / 2
	var xr := vw - 22 - cw / 2
	var yl := ct + cw / 2 + 4 + stag * 0.12
	var yr := yl + stag * 0.88
	var pl := V(34, DY)
	var pr := V(vw - 34, DY)
	var kt := yr + cw / 2 + 64
	var kh := cb - 4 - kt
	return {
		"main": "finger" if none else "tilt",
		"head": ["Hier kommt keine Neigung an", "Dieses Gerät meldet keine Lage."] if none else ["Womit steuerst du?", ""],
		"wires": [
			{"id": "tilt", "p": [V(vw / 2 - DR + 4, DY), V(14, DY), V(14, yl), V(xl - 60 * q, yl)]},
			{"id": "finger", "p": [V(vw / 2 + DR - 4, DY), V(vw - 14, DY), V(vw - 14, yr), V(xr + 58 * q, yr)]},
			seam("x-finger", [V(vw - 14, yr + 13), V(vw - 14, port()), V(vw + 8, port())], 10),
			seam("in", [V(-8, port()), V(14, port()), V(14, yl + 13)], 10) if none
				else seam("x-tilt", [V(xl, yl - 58 * q), V(xl, ct - 12), V(vw - 14, ct - 12), V(vw - 14, port()), V(vw + 8, port())], 10)],
		"sensor": Vector3(xl, yl, 0 if none else q), "touch": V(xr, yr),
		"low": func():
			if none:
				rail(2, vw / 2 - 34)
				rail(vw / 2 + 34, vw - 9, true, false)
			k.pour(-20, yl + cw / 2 + 58, vw * 0.46, maxf(0, cb - yl - cw / 2 - 66))
			if stag > 50:
				k.bundle([V(xr - 10, yr - 78 * q), V(xr - 10, yl - 38), V(vw - 26, yl - 38)], 6, {"ve": 1})
				if kh > 96:
					var my := kt + kh / 2
					k.bundle([V(xl + 2, yl + cw / 2 + 60), V(xl + 2, my), V(vw / 2 + 20, my)], 7, {"vs": 1})
				if stag > 85:
					k.vias(vw - 70, yl - 10, 5, 3)
				k.grid("c1", xl + cw / 2 + 16, yl + 44, 1, 3, 0, 24)
				k.grid("r1", 40, cb - 44, 1, 4, 0, 13)
				k.grid("r1", 62, cb - 44, 1, 4, 0, 13)
				k.ink("R7", 33, cb - 54, 8, 600, Color(Kit.PRINT, 0.5))
			corners(),
		"high": func():
			if none:
				k.put("fehlt", xl, yl, q)
			k.put("fingerrand", xr, yr, q)
			k.put("finger", xr, yr, q)
			k.put("loch", pl.x, pl.y, 0.62)
			k.put("loch", pr.x, pr.y, 0.62)
			if kh > 96:
				k.nine("kuehler", vw / 2 + 8, kt, vw / 2 - 40, Kit.rib(kh - 8, 0.8), 0.8)
			var y0 := yl + cw / 2 + 72
			if cb - 62 - y0 > 50:
				k.fill(30, y0, 46, cb - 62 - y0 - 14, 2)
			if kh > 96:
				k.fill(116, y0 + 4, 64, (kt + cb - 4) / 2 - y0 - 40, 5)
			else:
				k.fill(88, y0 - 4, 58, cb - y0 - 8, 5)
			if cb - 26 > yr + cw / 2 + 80:
				k.put("so8", vw / 2 - 30, cb - 26, 0.8),
		"items": [
			btn("tilt", xl - cw / 2 - 6, yl - cw / 2 - 4, cw + 12, cw + 56, [], [tx("Keine Neigung" if none else "Neigen", "Noch einmal prüfen" if none else "Du kippst das Gerät", 0, cw + 8, cw + 12, 0.5)]),
			btn("finger", xr - cw / 2 - 6, yr - cw / 2 - 4, cw + 12, cw + 56, [], [tx("Finger", "Geht genauso" if none else "Du ziehst auf dem Bild", 0, cw + 8, cw + 12, 0.5)]),
			pin("tilt", pl), pin("finger", pr)]}


# ---------------------------------------------------------------- Nullpunkt: gefräste Libelle mit Stahlkugel
func _zero() -> Dictionary:
	var ct := top0() + (34 if small() else 46)
	var cb := low()
	var g := minf(vw - 96, minf(cb - ct - 78, 290))
	var x := vw / 2
	var y := ct + g / 2 + maxf(0, (cb - ct - 78 - g) * 0.42)
	var py := minf(cb - 34, y + g / 2 + 58 + maxf(0, (cb - ct - 78 - g) * 0.2))
	var free := py - y - g / 2
	ball = {"p": V(x, y), "g": g}
	return {
		"main": "zero", "head": ["Halte das Gerät bequem", "So liegt die Scheibe später still."],
		"wires": [{"id": "zero", "p": [V(x, DY - DR + 4), V(x, y + g / 2 - 6)]}, via_disc(), from_disc("zero")],
		"low": func():
			rail(2, x - 34)
			rail(x + 34, vw - 9, true, false)
			for q in [-1, 1]:
				k.bundle([V(x + q * (g / 2 - 4), y - g * 0.18), V(x + q * (g / 2 + 22), y - g * 0.18), V(x + q * (g / 2 + 22), y - g * 0.44)], 5, {"r": 12.0, "ve": 1})
				k.bundle([V(x + q * (g / 2 - 4), y + g * 0.2), V(x + q * (g / 2 + 26), y + g * 0.2), V(x + q * (g / 2 + 26), cb - 10)], 6, {"r": 16.0, "ve": 1})
			if free > 70:
				k.vias(x - 96, py - 14, 4, 4)
			corners(),
		"high": func():
			k.nine("fraese", x - g / 2, y - g / 2, g, g, g / 230)
			for q in [[0.74, 1.4, 0.6], [0.5, 1.4, 0.75], [0.24, 3.0, 1.0]]:
				k.trace(Kit.shut(Kit.oct(V(x, y), g / 2 * q[0])), q[1], q[2])
			for q in [V(1, 0), V(-1, 0), V(0, 1), V(0, -1)]:
				k.trace([V(x, y) + q * g * 0.15, V(x, y) + q * g * 0.43], 1.5)
			for i in 4:
				var a := i * PI / 2 + PI / 4
				k.put("punkt", x + cos(a) * g * 0.31, y + sin(a) * g * 0.31, 1.2)
			k.put("loch", x, py, 0.95)
			if free > 70:
				k.fill(x - 128, y + g / 2 + 22, 96, free - 44, 1)
				k.fill(x + 34, y + g / 2 + 22, 96, free - 56, 4)
				k.fill(x - 128, py + 22, 100, cb - py - 26, 6)
				k.fill(x + 34, py + 30, 96, cb - py - 34, 3)
			if y - g / 2 - ct > 16:
				k.fill(x - 90, y - g / 2 - 34, 180, 27, 0)
			k.put("lot", x, py, 0.95),
		"items": [btn("zero", x - 32, py - 28, minf(vw / 2 + 20, 214), 56, [], [tx("Wie du es", "", 66, 11, 130, 0, true), tx("jetzt hältst", "", 66, 11 + (16.2 if small() else 16.8), 130, 0, true)])]}


# ---------------------------------------------------------------- Level: fünf Kapitel an einer Hauptleitung vom Lüfter zum Prozessor
func chapter(n: int) -> int:
	return ZONES.find_custom(func(z): return n >= z[1] and n <= z[2])


## Das erste offene, noch nicht geschaffte Level, sonst 0
func up_next() -> int:
	for l in levels:
		if l.open and not l.stars[0]:
			return l.n
	return 0


## Das Level, das seit dem letzten Blick auf diese Seite neu offen ist, sonst 0
func fresh() -> int:
	var n := up_next()
	return n if seen > 0 and n > seen else 0


## Schriftgröße, bei der t in die Breite passt
func fit(t: String, room: float, most: float, least: float) -> float:
	return clampf(most * room / (k.wide(t, most, 700) * 0.97), least, most)


## Levelschild: Name und Sterne in einer Zeile, darunter das Levelbild, wenn es lesbar bleibt
func _shield(cy: float, cw: float, ch: float) -> Callable:
	var l: Dictionary = levels[sel - 1]
	var pic := ch >= 92
	var ns := minf(46, ch * 0.36) if pic else minf(34, ch * 0.42)
	var x := 38.0
	var nw := ns * (1.32 if l.n > 9 else 0.72) + 10
	var fs := fit(l.name, cw - 44 - nw - 92, 22, 14)
	var ty := cy + (15 if ch < 110 else 20) if pic else cy + ch / 2 - ns * 0.4
	var py := ty + ns * 0.78 + 12
	return func():
		draw_goals(range(3).map(func(i): return {"x": 16 + cw - 35 - (2 - i) * 28, "y": ty + ns * 0.4, "k": 0.52, "on": l.stars[i]}))
		if pic:
			plan(sel, x, py, cw - 44, cy + ch - 16 - py)
		k.row(str(l.n), x, ty, ns * 0.8, ns, 700, Kit.PRINT, 0, -0.06)
		k.row(l.name, x + nw, ty + ns * 0.74 - fs * 0.98, fs * 1.1, fs, 700, Kit.PRINT, 0, -0.035)


## Das Bauteil einer Zone in Ruhe. x, w: Fläche links der Leitung, y0, h: Höhe über dem Namen
func _part_of(i: int, x: float, w: float, y0: float, h: float) -> void:
	var my := y0 + h / 2
	match i:
		0:
			for j in floori(w / 11):
				if j != 4:
					k.put_cut("kontakt", x + 5 + j * 11, my + 4, maxf(0.9, h / 27), Rect2(x - 2, y0 - 2, w + 4, h + 3))
		1:
			var c := x + w * 0.62
			var n := 3 if h < 30 else 4
			k.bundle(_feed(x, w, my, h), n, {"pitch": 4.6, "r": 7.0, "vs": 1, "stag": 5.0})
			k.bundle([V(c + 12, my + h * 0.1), V(x + w, my + h * 0.1)], n, {"pitch": 4.6, "ve": 1, "stag": 5.0})
			k.put("so8", c, my, h / 46)
		2:
			var c := (w - 12) / 3
			for j in 3:
				var x3 := x + j * (c + 6)
				k.nine("chip", x3, y0, c, h, 0.36)
				for q in 5:
					var a := V(x3 + c / 2 - 14 + q * 6, y0 + h)
					k.area([a, a + V(2.4, 0), a + V(2.4, 2.5), a + V(0, 2.5)], Color("8e9396"), false)
		3:
			var s := h + 6
			k.nine("kuehler", x + s + 4, y0, maxf(20, w - s - 4), h, 0.36)
			k.glow(_air.gehaeuse, V(x + s / 2, my), s * 0.66)
		4:
			var c := h + 4
			k.nine("kern", x, y0 - 1, c * 1.5, h + 2, 0.34)
			k.grid("c1", x + c * 1.5 + 14, my - h * 0.22, maxi(1, floori((w - c * 1.5 - 14) / 16)), 2, 16, h * 0.46, 0.72)


func _feed(x: float, w: float, my: float, h: float) -> Array:
	var c := x + w * 0.62
	return [V(x, my - h * 0.24), V(c - 34, my - h * 0.24), V(c - 34, my + h * 0.1), V(c - 12, my + h * 0.1)]


## Mit der Wahl wacht das Bauteil der Zone auf. t: Sekunden seit Beginn, bei einer schon wachen Zone groß
func _wake(i: int, x: float, w: float, y0: float, h: float, t: float, spin: float) -> void:
	var my := y0 + h / 2
	var led := func(px: float, py: float, late: float) -> void:
		var a := clampf((t - late) / 0.12, 0, 1)
		if a > 0:
			k.glow(_halo, V(px + 2, py + 2), 9, Color(1, 1, 1, a))
			k.dot(V(px + 2, py + 2), 2, Color("ffe2a0", a))
	var warm := func(gx: float, gy: float, gw: float, gh: float) -> void:
		var e := Kit.ease_css(clampf(t / 0.5, 0, 1), 0.2, 0.7, 0.3, 1)
		var z := lerpf(0.45, 1, e) / 2
		k.glow(_warmth, V(gx + gw / 2, gy + gh / 2), gw * z, Color(1, 1, 1, e), gh * z)
	match i:
		0:
			warm.call(x - 6, y0, w + 12, h + 6)
			if t > 0 and t < 0.55:                    # eine Lichtkante streicht einmal darüber
				var at := x - 1 + lerpf(-34, 130, Kit.ease_css(t / 0.55, 0.4, 0, 0.4, 1))
				var cut := Rect2(at, y0 - 1, 34, h + 3).intersection(Rect2(x - 1, y0 - 1, w - 2, h + 3))
				if cut.size.x > 0:
					k.c.draw_texture_rect_region(_sweep, Rect2(k.px(cut.position), cut.size * k.s), Rect2((cut.position.x - at) / 34 * 128, 0, cut.size.x / 34 * 128, 1))
		1:
			var c := x + w * 0.62
			if t > 0 and t < 0.42:
				var q := _feed(x, w, my, h)
				var u := Kit.ease_css(t / 0.42, 0.4, 0, 0.6, 1)
				k.glow(_spark, Kit.span(q, 0, maxf(0.5, Kit.length(q) * u))[-1], 8.5, Color(1, 1, 1, minf(1, (1 - t / 0.42) / 0.05)))
			led.call(c - 2, my - 2, 0.42)
		2:
			var c := (w - 12) / 3
			for j in 3:
				led.call(x + j * (c + 6) + c - 9, y0 + 5, j * 0.09)
		3:
			var s := (h + 6) * 0.66
			k.turn(_air.rad, V(x + (h + 6) / 2, my), s * 84 / 132, spin)
			k.glow(_air.nabe, V(x + (h + 6) / 2, my), s * 40 / 132)
		4:
			warm.call(x - 10, y0 - 10, (h + 4) * 1.5 + 20, h + 20)


## Der Lüfter der vierten Zone läuft in 1,15 s an, danach eine Umdrehung in 4,5 s
static func air_turn(t: float) -> float:
	if t <= 0:
		return 0.0
	return deg_to_rad(46 * Kit.ease_css(t / 1.15, 0.33, 0, 0.67, 0.33) if t < 1.15 else 46 + (t - 1.15) * 80)


func _levels() -> Dictionary:
	var sm := small()
	var cb := low() - 4
	var ct := top0() + (42 if sm else 52)
	var av := cb - ct
	var bh := maxf(46, minf(88 if vh > 1000 else 72, (av - maxf(88, minf(190, av * 0.34)) - 12) / 5))
	var ch := minf(300 if vh > 1000 else 210, av - 5 * bh - 12)
	var cw := vw - 32
	var cy := ct + maxf(0, (av - 5 * bh - 12 - ch) / 2)
	var cell := minf(66, (vw - (138 if vw < 350 else 148)) / 4)
	var pk := minf(0.96, minf(cell / 60, bh / 58))
	var x0 := vw - 12 - 4 * cell
	var bx := x0 - 3                                # Hauptleitung
	var kx := 16.0 if vw < 350 else 20.0
	var kw := bx - kx - 9                           # Fläche links für das Bauteil der Zone
	var lh := 14 if bh < 54 else 17
	var by := func(i: int) -> float: return cb - bh * (i + 0.5)
	var y0 := func(i: int) -> float: return by.call(i) - bh / 2 + 5
	var h := bh - lh - 13
	var pos := levels.map(func(l): return V(x0 + cell * (l.n - ZONES[chapter(l.n)][1] + 0.5), by.call(chapter(l.n))))
	# Start am Rand des Lüfters, unter 45 Grad zur Hauptleitung, dann gerade nach oben
	var u := vw / 2 - DR * 0.72
	var root := [V(u, DY - DR * 0.7), V(bx, DY - DR * 0.7 - (u - bx))] if bx < u else [V(bx, DY - sqrt(maxf(0, DR * DR - pow(vw / 2 - bx, 2))) + 3)]
	var way := func(n: int) -> Array: return Kit.bend(root + [V(bx, by.call(chapter(n))), pos[n - 1]], 7)
	var face := _shield(cy, cw, ch)
	var mine := chapter(sel)
	var had := was if was > 0 else sel
	var other := chapter(had) != mine
	var neu := fresh()
	var nx := up_next()
	# Der Strom fließt ab dem Stück, das alter und neuer Weg gemeinsam haben, in derselben Zone zieht er sich auch zurück
	var path: Array = way.call(sel)
	var long := Kit.length(path)
	var flow := {"q": path, "path": path, "from": long, "to": long, "wait": 0.56 if neu and had != sel else 0.0}
	if other:
		flow.from = Kit.length(root + [V(bx, by.call(mini(chapter(had), mine)))]) - 7
	elif had != sel:
		flow.from = Kit.length(way.call(had))
		if had > sel:
			flow.path = way.call(had)
		else:
			flow.from = minf(long, flow.from)
	var late: float = flow.wait + 0.25
	var items := [settings_button(), btn("start", 16, cy, cw, ch)]
	for l in levels:
		var p: Vector2 = pos[l.n - 1]
		items.append(btn("L%d" % l.n, p.x - cell / 2, p.y - bh / 2, cell, bh, [["padring", cell / 2, bh / 2, pk]] if l.open else [], [],
			{"num": l.n, "lock": not l.open, "on": l.n == sel, "k": pk, "next": l.n == nx, "fresh": l.n == neu}))
	return {
		"main": "start", "head": ["Level|viele", ""], "wires": [via_disc(), from_pad("set")], "items": items, "flow": flow,
		"tone": [587, 0.24, 0.92] if neu else [ZONE_TONE[mine], 0.12, 0.25] if other else [],
		"low": func():
			rail(2, vw - 172)
			for i in ZONES.size():
				k.pour(12, by.call(i) - bh / 2 + 1.5, vw - 24, bh - 3, 10)
			var o := nx if nx else levels.size()
			var top_: float = by.call(chapter(o))
			k.trace([V(bx, top_), V(bx, cy + ch - 6)], 3.2, 1.0 if levels[-1].stars[0] else 0.42)
			k.trace(root + [V(bx, top_)], 3.2)
			for i in ZONES.size():
				k.trace([V(bx, by.call(i)), pos[ZONES[i][2] - 1]], 2.4, 0.42)
				if levels[ZONES[i][1] - 1].open:
					k.trace([V(bx, by.call(i)), pos[clampi(o, ZONES[i][1], ZONES[i][2]) - 1]], 2.6)
			corners(),
		"high": func():
			k.nine("kern", 16, cy, cw, ch, minf(0.8, ch / 200))
			face.call()
			for i in ZONES.size():
				_part_of(i, kx, kw, y0.call(i), h)
				k.put("via", bx, by.call(i), 1.05, Color(1, 1, 1, 1.0 if levels[ZONES[i][1] - 1].open else 0.5))
				var t := Words.t(ZONES[i][0])
				var fs := fit(t, kw - 1, 12.0 if bh < 54 else 13.5, 10)
				k.row(t, kx, by.call(i) + bh / 2 - (17 if bh < 54 else 20), fs * 1.2, fs, 600, Kit.PRINT if i == mine else Kit.MATT, 0, -0.01)
			for l in levels:
				var p: Vector2 = pos[l.n - 1]
				if l.n == nx and l.n != neu:
					k.glow(_shine, p, 46 * pk)
				k.put("pad" if l.open and l.n != neu else "padzu", p.x, p.y, pk)
			k.put("loch", vw - 44, top0() + 15, 0.56),
		"alive": func(age: float):
			var t := 99.0 if Kit.calm or not other else age - late
			if mine != 3:
				_wake(3, kx, kw, y0.call(3), h, 0, 0)
			_wake(mine, kx, kw, y0.call(mine), h, t, 0.0 if Kit.calm else air_turn(age - late if other else age + 1.15)),
		"key": func(p: Vector2, q: float, a: float, halo: bool):    # leuchtende Taste
			if halo:
				k.glow(_shine, p, 46 * q, Color(1, 1, 1, a))
			var o := Kit.oct(p, 19.5 * q)
			var r := 19.5 * q
			k.c.draw_colored_polygon(k.pxs(o), Color(1, 1, 1, a), PackedVector2Array(o.map(func(v): return (v - p) / (2 * r) + V(0.5, 0.5))), _key)
			k.line(Kit.shut(o), Color(Color("fff6dc"), a), 1.1)}


# ---------------------------------------------------------------- Einstellungen: Lötbrücken schalten Piezo, Flachspule und Sensor zu
func _settings() -> Dictionary:
	var ct := top0() + (34 if small() else 46)
	var cb := low() - 4
	var rh := (cb - ct) / 3
	var q := minf(1.12, minf((rh - 10) / 100, vw / 375))
	var dy := 15 * minf(1, q + 0.1)
	var rows := []
	var wires := []
	var items := []
	for i in 3:
		var o: Array = [["sound", "Ton", "", sound, "piezo", 0.94], ["music", "Musik", "", music, "wendel", 0.94], ["control", "Neigen", "Das Gerät steuert" if tilt else "Der Finger steuert", tilt, "sensor", 0.66]][i]
		var l := i == 1
		var y := ct + rh * (i + 0.5)
		var cx := vw - 28 - 52 * q if l else 28 + 52 * q
		var jx := 76.0 if l else vw - 76
		var d := 1 if l else -1
		var jy := y + dy
		rows.append({"l": l, "y": y, "cx": cx, "jx": jx, "s": d, "n": o[4], "k": q * o[5]})
		var e := 12.0 if l else vw - (19 if i == 2 else 10)
		var dx := vw / 2 - d * (DR - 6)
		var ly: float = DY + [6, 0, -14][i]
		wires.append({"id": o[0], "p": [V(dx, ly), V(e, ly), V(e, jy), V(jx - d * 36, jy)]})
		wires.append({"id": o[0], "quiet": true, "p": [V(jx + d * 36, jy), V(cx - d * 40 * q, jy)]})
		var y0 := y - rh / 2 + 2
		var label := tx(o[1], o[2], jx - 46 if l else vw - 192, jy - 26 - (41 if o[2] else 25) - y0, 150, 0.0 if l else 1.0)
		items.append(btn(o[0], 6, y0, vw - 12, rh - 4, [["zu", jx - 6, jy - y0, 0.92]], [label], {"on": o[3]}))
	wires.append(from_left([V(ML, rows[0].y), V(rows[0].cx - 44 * q, rows[0].y)]))
	wires.append(from_pad("info"))
	items.append(btn("info", vw - 132, top0() - 9, 112, 48, [["lot", 88, 24, 0.56]], [tx("Info", "", 0, 14, 68, 1.0, true)]))
	if tilt:
		items.append(btn("rezero", 8, DY - 26, 84, 74, [["lot", 36, 26, 0.7]], [tx("Nullpunkt", "", 0, 52, 84, 0, true)]))
	return {
		"main": "back", "head": ["Einstellungen", ""], "wires": wires, "items": items,
		"low": func():
			rail(2, vw - 112)
			for r in rows:
				var left: float = -20.0 if r.l else r.cx - 54 * q
				k.pour(left, r.y - rh / 2 + 3, r.cx + 54 * q + 60 if r.l else vw - left + 20, rh - 6, 16)
				if rh > 120:
					k.bundle([V(r.jx + r.s * 30, r.y + dy + 30), V(r.cx - r.s * 30 * q, r.y + dy + 30)], 3, {"vs": 1, "ve": 1, "stag": 9.0})
			corners(),
		"high": func():
			for i in 3:
				var r: Dictionary = rows[i]
				k.put(r.n, r.cx, r.y, r.k)
				if i == 2:
					k.put("masse", r.cx, r.y, r.k)
				k.put("offen", r.jx, r.y + dy, 0.92)
				if rh > 112:
					k.fill(118.0 if r.l else 102 * q + 22, r.y - rh / 2 + 12, vw - 228 if r.l else 82.0, 52 if rh > 150 else 27, i * 4 + 1)
			k.put("loch", vw - 44, port(), 0.56)
			if tilt:
				k.put("loch", 44, DY, 0.7)}


# ---------------------------------------------------------------- Unterteil von Pause und Levelende
func _trio(next: String) -> Dictionary:
	var cb := low()
	var h := 100.0 if small() else 118.0
	var mw := minf(112, (vw - 118) / 2 - 10)
	var y := cb - h / 2 - 2
	var xl := 18 + mw / 2
	var xr := vw - 18 - mw / 2
	var wires := []
	if next:
		wires.append({"id": next, "p": [V(vw / 2, DY - DR + 4), V(vw / 2, y + 36)]})
		wires.append({"id": next, "quiet": true, "p": [V(vw / 2, y - 36), V(vw / 2, cb - h - 22)]})
	wires.append({"id": "again", "p": [V(vw / 2 - DR + 4, DY), V(xl, DY), V(xl, y + h / 2 - 4)]})
	wires.append({"id": "levels", "p": [V(vw / 2 + DR - 4, DY), V(xr, DY), V(xr, y + h / 2 - 4)]})
	var ty := h - (31 if small() else 36)
	var items := [
		btn("again", xl - mw / 2, y - h / 2, mw, h, [], [tx("Nochmal", "", 0, ty, mw, 0.5, true)]),
		btn("levels", xr - mw / 2, y - h / 2, mw, h, [], [tx("Level|viele", "", 0, ty, mw, 0.5, true)])]
	if next:
		items.append(btn(next, vw / 2 - 40, y - h / 2, 80, h, [["zuh", 40, h / 2, 0.92]]))
	items.append(pin("again", V(xl, DY)))
	items.append(pin("levels", V(xr, DY)))
	return {"h": h, "y": y, "top": cb - h - 4, "wires": wires, "items": items, "high": func():
		for x in [xl, xr]:
			k.nine("modul", x - mw / 2, y - h / 2, mw, h, 0.8)
		k.put("zNochmal", xl, y - 12, 1.05)
		k.put("zLevel", xr, y - 12, 1.05)
		if next:
			k.put("offenh", vw / 2, y, 0.92)
		k.put("loch", xl, DY, 0.62)
		k.put("loch", xr, DY, 0.62)}


func _halt() -> Dictionary:
	var t := _trio("play")
	var ct := top0() + (34 if small() else 46)
	var room: float = t.top - ct
	var ch := minf(room - (76 if room > 300 else 22), 290)
	var b := ct + ch
	var gap: float = t.top - b
	var m: float = (b + t.top) / 2
	var face := chip(level, 16, ct, vw - 32, ch)
	for w in t.wires:
		if w.get("quiet"):
			w.p[1] = V(vw / 2, b - 6)
	return {
		"main": "play", "head": ["Pause", ""], "wires": t.wires + [from_pad("set")], "items": t.items + [settings_button()],
		"low": func():
			rail(22, vw - 172, true)
			if gap > 60:
				for q in [-1, 1]:
					k.bundle([V(vw / 2 + q * 54, b - 8), V(vw / 2 + q * 54, m), V(vw / 2 + q * (vw / 2 - 22), m)], 6, {"ve": 1})
					k.bundle([V(vw / 2 + q * 120, b - 8), V(vw / 2 + q * 120, b + 16), V(vw / 2 + q * (vw / 2 - 22), b + 16)], 3, {"r": 8.0, "ve": 1})
			corners(),
		"high": func():
			k.nine("kern", 16, ct, vw - 32, ch, 0.8 if small() else 0.95)
			face.call()
			t.high.call()
			k.put("loch", vw - 44, top0() + 15, 0.56)
			if gap > 60:
				k.grid("c1", vw / 2 - 96, m + 22, 3, 1, 17, 0, 0.8)
				k.grid("c1", vw / 2 + 62, m + 22, 3, 1, 17, 0, 0.8)}


## Hauptschalter, gedreht auf O
func _knob(x: float, y: float, r: float) -> void:
	var p := V(x, y)
	var steel := func(a: float) -> void:
		var pts := []
		var uv := PackedVector2Array()
		for i in 48:
			var v := Vector2.from_angle(i * TAU / 48)
			pts.append(p + v * a)
			uv.append(Vector2(0.5, 0.5) + v * a / r * 0.5)
		k.c.draw_colored_polygon(k.pxs(pts), Color.WHITE, uv, _steel)
	k.glow(_shade, p + V(2, 5), r + 13)
	k.dot(p, r + 4, Color("050607"))
	k.dot(p, r + 2.5, Color("4d5356"))
	k.dot(p, r + 1.2, Color("08090a"))
	steel.call(r)
	k.dot(p, r - 1.6, Color("2b2e30"))
	for i in 32:
		var d := Vector2.from_angle(i * PI / 16)
		var n := d.orthogonal()
		k.line([p + d * (r - 6), p + d * (r - 1.4)], Color("0b0c0d"), 1.6)
		k.line([p + d * (r - 6) - n * 1.05, p + d * (r - 1.4) - n * 1.05], Color(1, 1, 1, 0.19), 0.5)
	steel.call(r - 7.5)
	k.dot(p, r - 9, Color("0a0b0c"))
	k.dot(p, r - 10.5, Color("15181a"))
	var box := func(a: float, b: float, w: float, h: float, color: String) -> void:
		k.area([V(a, b), V(a + w, b), V(a + w, b + h), V(a, b + h)].map(func(q): return p + q.rotated(-PI / 4)), Color(color))
	box.call(r - 9.5, -4.6, 11, 9.2, "060708")
	box.call(r - 9, -3.8, 10, 7.6, "d3d7d8")
	box.call(r - 9, 2.2, 10, 1.6, "7d8386")
	k.line([p + V(-r - 8, -r - 9), p + V(-r - 8, -r + 1)], Color(Kit.PRINT, 0.45), 2.6)
	k.ring(p + V(r + 8, -r - 4), 5, Kit.PRINT, 2.6)


func _end() -> Dictionary:
	var r := result
	var gone := off()
	var on: bool = r.won and level < levels.size() and levels[level].open
	var t := _trio("next" if on else "")
	var ct := top0() + ((60 if small() else 56) if gone else (28 if small() else 38))
	var room: float = t.top - ct
	var q := clampf(room / 330, 0.95, 1.35)
	var gy := ct + 30 * q + maxf(0, room - 300) * 0.16
	var ch := clampf(room * 0.36, 88, 132) if gone else clampf(room * 0.38, 108, 150)
	var cy: float = t.top - ch - clampf((room - 200) * 0.24, 12, 74)
	var g := goals(r.now, gy, q, 10, vw - 10)
	var my := cy + ch / 2 + (0 if gone else 13)
	for w in t.wires:
		if w.get("quiet"):
			w.p[1] = V(vw / 2, cy + ch - 6)
	var l: Dictionary = levels[level - 1]
	return {
		"main": "next" if on else "levels" if gone else "again",
		"title": gone, "head": ["Der Computer ist aus", "Alle 15 Level geschafft"] if gone else ["", ""],
		"wires": t.wires + [from_disc("levels")], "items": t.items,
		"low": func():
			if room > 290:
				for a in g:
					k.bundle([V(a.x, a.y + 24 * q + 24), V(a.x, cy + 8)], 3, {"vs": 1})
			if gone:
				k.trace([V(vw / 2, cy + ch - 6), V(vw / 2, DY - DR + 4)], 2.8, 0.5)
			if not gone:
				rail(22, vw - 9, true, false)
			if r.won:
				k.trace([V(22, gy), V(vw - 22, gy)], 1.6)
			else:                                    # Verbindung getrennt: Lücke zwischen den ersten beiden Leuchten
				var cut: float = (g[0].x + g[1].x) / 2
				k.trace([V(22, gy), V(cut - 13, gy)], 1.6)
				k.trace([V(cut + 13, gy), V(vw - 22, gy)], 1.6)
				k.put("via", cut - 13, gy, 1)
				k.put("via", cut + 13, gy, 1)
			k.put("via", 22, gy, 0.9)
			k.put("via", vw - 22, gy, 0.9)
			if gone:
				k.bundle([V(22, gy - 14), V(vw - 22, gy - 14)], 2, {"pitch": 28.0, "dim": 0.8, "vs": 1, "ve": 1})
			var m: float = (cy + ch + t.top) / 2
			if t.top - cy - ch > 40:
				for a in [-1, 1]:
					k.bundle([V(vw / 2 + a * 60, cy + ch - 8), V(vw / 2 + a * 60, m), V(vw / 2 + a * (vw / 2 - 22), m)], 5, {"ve": 1})
			corners(),
		"high": func():
			draw_goals(g)
			var y0 := gy + 24 * q + 30
			if cy - 14 - y0 > 50:
				for a in 2:
					k.fill((g[a].x + g[a + 1].x) / 2 - 28, y0, 56, cy - 14 - y0, a * 4 + 1)
			k.nine("kern", 16, cy, vw - 32, ch, 0.72 if small() else 0.85)
			for i in 3:
				var seat := V(vw - 54 - (2 - i) * 37, my - 8)
				if i < 3 - r.lost:
					k.fan("", seat, 15.2 * 74 / 54, i * 0.4)
				else:
					k.put("minileer", seat.x, seat.y, 0.95)
			t.high.call()
			if gone:
				_knob(vw / 2, t.y, 24 if small() else 27)
			goal_texts(g)
			if not gone:
				k.row(Words.t("%s geschafft", [l.name]) if r.won else Words.t("Verbindung getrennt"), 42, cy + 15, 19.2, 16, 600, Kit.PRINT, 0, -0.02)
			var fs := 31.0 if small() else 38.0
			var by := my - (24 if ch < 100 else 28)
			k.row(str(int(r.cells)), 42, by, fs, fs, 700, Kit.PRINT, 0, -0.05)
			k.ink(" / %d" % l.cells, 42 + k.wide(str(int(r.cells)), fs, 700, -0.05), by + fs * 0.84, 19, 600, Kit.MATT, 0, -0.02)
			k.row(Words.t("Zellen"), 43, my + 12, 17.5, 13, 400, Kit.MATT)
			k.row(Words.t("%s Scheiben verloren" if r.lost > 1 else "%s Scheibe verloren", [r.lost]) if r.lost else Words.t("keine Scheibe verloren"), vw - 36, my + 12, 17.5, 13, 400, Kit.MATT, 1.0)}


# ---------------------------------------------------------------- Info: Typenschild, drei Lizenzbausteine an einer Leitung, unten zwei Links nach draußen
## Maße der Bausteine, auch das Lesefeld nimmt die drei Bahnen auf diesen Höhen an
func _plates() -> Dictionary:
	var sm := small()
	var ct := top0() + (34 if sm else 46)
	var cb := low()
	var xs := cb - ct < 370
	var hc := 50.0 if xs else 84.0 if sm else 108.0
	var lh := 54.0 if xs else 66.0 if sm else 78.0
	var extra := maxf(0, cb - ct - hc - lh - (164 if xs else 204 if sm else 252))
	var g := minf(26, extra * 0.22)
	var rh := (45.0 if xs else 58.0 if sm else 70.0) + minf(8, extra * 0.05)
	var gap := 3.0 if xs else 6.0 if sm else 8.0
	var y0 := ct + hc + (6 if xs else 12 if sm else 16) + g
	return {"ct": ct, "cb": cb, "xs": xs, "hc": hc, "lh": lh, "g": g, "rh": rh, "gap": gap, "y0": y0, "ys": range(3).map(func(i): return y0 + i * (rh + gap) + rh / 2)}


## Pfeil nach draußen, gezeichnet wie eine Leiterbahn
func _arrow(x: float, y: float, q: float) -> void:
	k.trace([V(x - q, y + q), V(x + q, y - q)], 2)
	k.trace([V(x - q * 0.35, y - q), V(x + q, y - q), V(x + q, y + q * 0.35)], 2)


func _info() -> Dictionary:
	var m := _plates()
	var sm := small()
	var xs: bool = m.xs
	var ct: float = m.ct
	var hc: float = m.hc
	var lh: float = m.lh
	var rh: float = m.rh
	var ly: float = m.cb - lh / 2 - 2
	var lw := (vw - 66) / 2
	var px := vw - 44
	var bus := minf(ly - lh / 2 - 10, m.y0 + 3 * rh + 2 * m.gap + (10 if xs else 14 if sm else 22))
	var xl := 16 + lw / 2
	var xr := vw - xl
	var pad := 0.64 if xs else 0.8
	var wires := [from_left([V(ML, ct + hc / 2), V(20, ct + hc / 2)])]
	var items := []
	var rows := [["godot", "Godot Engine", "MIT-Lizenz"], ["parts", "Drittkomponenten", Words.t("%s Einträge", [Licenses.parts().size()])], ["sora", "Schrift Sora", "SIL Open Font License 1.1"]]
	for i in 3:
		var y: float = m.ys[i]
		wires.append(seam("x-" + rows[i][0], [V(px, y), V(vw + 8, y)]))
		wires.append({"id": rows[i][0], "p": [V(vw / 2, DY - DR + 4), V(vw / 2, bus), V(px, bus), V(px, y)]})
		items.append(btn(rows[i][0], 16, y - rh / 2, vw - 24, rh, [["lot", px - 16, rh / 2, pad]], [tx(rows[i][1], rows[i][2], 18, rh / 2 - (18 if sm else 21), vw - 130)]))
	wires.append({"id": "privacy", "p": [V(vw / 2 - DR + 4, DY), V(xl, DY), V(xl, ly + lh / 2 - 4)]})
	wires.append({"id": "support", "p": [V(vw / 2 + DR - 4, DY), V(xr, DY), V(xr, ly + lh / 2 - 4)]})
	for q in [["privacy", "Datenschutz", xl], ["support", "Support", xr]]:
		items.append(btn(q[0], q[2] - lw / 2, ly - lh / 2, lw, lh, [], [tx(q[1], Licenses.domain(q[0]), 14, lh / 2 - (18 if sm else 20), lw - 20, 0, true)]))
		items.append(pin(q[0], V(q[2], DY)))
	return {
		"main": "back", "head": ["Info & Lizenzen", ""], "wires": wires, "items": items,
		"low": func():
			rail(2, vw - 22)
			corners()
			var free := ly - lh / 2 - bus
			if free > 70:
				for q in [-1, 1]:
					k.bundle([V(vw / 2 + q * 40, bus + free / 2), V(vw / 2 + q * (vw / 2 - 22), bus + free / 2)], 5, {"vs": 1, "ve": 1})
			if m.g > 12:
				k.bundle([V(40, ct + hc - 8), V(40, m.y0 + 8)], 6, {"pitch": 7.0}),
		"high": func():
			k.nine("kern", 16, ct, vw - 32, hc, 0.62 if sm else 0.8)
			var mid := ct + hc / 2
			if not xs:
				k.fan("", V(vw - 58, mid), (0.62 if sm else 0.76) * 32 * 74 / 43.6, 0.0, Color.WHITE, false)
			for y in m.ys:
				k.nine("modul", 16, y - rh / 2, vw - 100, rh, 0.5)
				k.put("loch", px, y, pad)
			for x in [xl, xr]:
				k.nine("modul", x - lw / 2, ly - lh / 2, lw, lh, 0.5)
				_arrow(x + lw / 2 - (14 if xs else 24), ly - lh / 2 + (18 if xs else 24), 4.5 if xs else 5.5)
				k.put("loch", x, DY, 0.62)
			var fs := 18.0 if xs else 22.0 if sm else 26.0
			k.row("Silicon Nebula", 38, mid - (11 if xs else 25 if sm else 30), fs * 1.1, fs, 700, Kit.PRINT, 0, -0.035)
			var version := Words.t("Version %s (%s)", [ProjectSettings.get_setting("application/config/version"), ProjectSettings.get_setting("application/config/build")])
			if xs:
				k.row(version, vw - 36, mid - 9, 18, 13, 400, Kit.MATT, 1.0)
			else:
				k.row(version, 38, mid + (5 if sm else 7), 19, 14, 400, Kit.MATT)}


# ---------------------------------------------------------------- Lesefeld: gefräste Mulde mit Text, rechts eine Goldbahn mit Stahlkugel als Rollbalken
func _reader(m: String) -> Dictionary:
	var ct := top0() + (42 if small() else 54)
	var cb := low() - (0 if small() else 6)
	var wires := [{"id": "back", "p": [V(vw / 2, DY - DR + 4), V(vw / 2, cb - 4)]}]
	for y in [(ct + cb) / 2] if m == "text" and text_from == "parts" else _plates().ys:
		wires.append(seam("in", [V(-8, y), V(16, y)]))
	if m == "parts":
		wires.append(seam("x-c", [V(vw - 16, (ct + cb) / 2), V(vw + 8, (ct + cb) / 2)]))
	return {
		"main": "back", "title": true, "head": [{"godot": "Godot Engine", "sora": "Schrift Sora"}.get(text, "Drittkomponenten") if m == "text" else "Drittkomponenten", ""],
		"wires": wires, "items": [],
		"read": {"r": Rect2(15, ct + 3, vw - 30, cb - ct - 6), "rail": Vector3(vw - 28, ct + 26, cb - 26), "blocks": Licenses.text(text, small()) if m == "text" else Licenses.rows(small())},
		"low": corners,
		"high": func():
			k.nine("fraese", 12, ct, vw - 24, cb - ct, 0.5)
			k.trace([V(vw - 28, ct + 26), V(vw - 28, cb - 26)], 2)}
