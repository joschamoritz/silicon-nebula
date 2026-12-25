class_name Pages
extends RefCounted
## Die Seiten des Platinenmenüs: Lage der Teile, Leitungen und Tasten.
## Jede Seite liefert main (Taste, die der Lüfter auslöst), head (Name der Seite, sichtbar nur mit title), wires, low (unter dem Strom), high (darüber), items und texts.
## said: gezeichnete Angaben als [Text, Lage] für Bildschirmleser, siehe Voice

const DR := 56.0
const ML := 7.0                ## Rand, an dem die Anschlüsse zu den Nachbarseiten laufen
const STAR := ["Ziel erreicht", "alle Zellen", "ohne Verlust"]
const WALLS := "#TtUV[]{}MWXFfRQ137982 "
const GAP := 4                 ## Felder zwischen zwei Bahnen des Levelbilds
const ZONES := [["Kartenrand", 1, 3], ["Signalwege", 4, 6], ["Speicher", 7, 9], ["Kühlung und Strom", 10, 13], ["Kern", 14, 16]]
const ZONE_TONE := [294, 330, 370, 440, 494]
## Abläufe auf der Levelseite, wenn etwas fertig wird, in Sekunden
const FILL := 0.62             ## Gold füllt eine Lötstelle
const REACH := 0.26            ## Strom vom letzten Level zur Endlosrunde
const EIGHT := 0.9             ## einmal durch die Acht
const RING := 0.85             ## Leiterbahn um eine Zone
const PAUSE := 0.16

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
var closed := {}               ## was beim letzten Blick schon fertig war: full (Level), rows (Zonen), loop. Leer: Seite noch nicht gesehen
var result := {}
var round := {"best": 0, "far": 0, "open": {}}    ## Endlosrunde: Bestwert, weiteste Runde, wartende Runde mit stage, points, lives
var run := {}                  ## Stand der laufenden Etappe oder Ergebnis der Runde
var sound := true
var music := true
var buzz := true
var motor := false             ## das Gerät kann vibrieren, sonst fehlt der Schalter
var tilt := false
var grade := 1                 ## Schwierigkeit: 0 entspannt, 1 normal, 2 anspruchsvoll
var held := false              ## die Einstellungen sind aus der Pause geöffnet
var text := "godot"            ## offener Lizenztext: godot, sora oder die Nummer einer Komponente
var text_from := "info"
var wipe := false              ## es gibt Fortschritt und kein Level wartet in der Pause, dann führt eine Lötstelle zum Zurücksetzen
var wiped := {}                ## gerade gelöscht: Sterne je Level (stars), best und open der Endlosrunde, für den Ablauf danach
var zeroed := false            ## Der Nullpunkt gilt, die Nullpunktseite darf verlassen werden
var zero_out := "ready"        ## Lüfter der Nullpunktseite danach: „ready“ geht weiter, „done“ zurück zu den Einstellungen
var _halo := Kit.radial([[0.0, "ff961457"], [0.1, "ff961457"], [1.0, "ff8c0a00"]])
var _shade := Kit.radial([[0.0, "000000ff"], [0.72, "000000cc"], [1.0, "00000000"]])
var _steel := GradientTexture2D.new()
var _key := GradientTexture2D.new()
var _full := GradientTexture2D.new()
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
	_full.gradient = Kit._ramp([[0.0, "fffbe8"], [0.22, "ffe39a"], [0.6, "e6b548"], [1.0, "b07f22"]])
	_full.fill = GradientTexture2D.FILL_RADIAL
	_full.fill_from = Vector2(0.35, 0.29)
	_full.fill_to = Vector2(0.99, 0.29)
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
		"reset": return _reset()
		"grade": return _grade()
		"pause": return _halt()
		"round", "clear", "hold", "over": return _loop(m)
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


## Nummer, Name und erreichte Ziele eines Levels als Text
func spell(n: int) -> String:
	var l: Dictionary = levels[n - 1]
	return ", ".join(["%d %s" % [n, l.name]] + range(3).filter(func(i): return l.stars[i]).map(func(i): return Words.t(STAR[i])))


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
## Ein Tipp auf die Mulde setzt den Nullpunkt, die Seite bleibt offen. mini: kleine Mulde in der Pause
func _dish(x: float, y: float, g: float, mini_ := false) -> void:
	var c := g / 2
	k.nine("fraese", x - c, y - c, g, g, g / (170.0 if mini_ else 230.0))
	for q in [[0.66, 1.0, 0.65], [0.36, 1.8, 1.0]] if mini_ else [[0.74, 1.4, 0.6], [0.5, 1.4, 0.75], [0.24, 3.0, 1.0]]:
		k.trace(Kit.shut(Kit.oct(V(x, y), c * q[0])), q[1], q[2])
	for q in [V(1, 0), V(-1, 0), V(0, 1), V(0, -1)]:
		k.trace([V(x, y) + q * c * (0.44 if mini_ else 0.3), V(x, y) + q * c * (0.72 if mini_ else 0.86)], 1.0 if mini_ else 1.5)
	for i in 0 if mini_ else 4:
		var a := i * PI / 2 + PI / 4
		k.put("punkt", x + cos(a) * c * 0.62, y + sin(a) * c * 0.62, 1.2)


## Taste mit kleiner Mulde zwischen den beiden Bausteinen der Pause, nur bei Steuerung durch Neigen
func _middle() -> Dictionary:
	var h := 100.0 if small() else 118.0
	var y := low() - h / 2 - 2
	var mw := minf(112, (vw - 118) / 2 - 10)
	var w := minf(mw, vw - 36 - 2 * mw - 16)
	var x := vw / 2
	var foot := 31.0 if small() else 36.0
	var g := minf(w - 16, h - foot - 14)
	var at := V(x, y - h / 2 + 9 + g / 2)
	return {"ball": {"p": at, "g": g, "mini": true}, "item": btn("zero", x - w / 2, y - h / 2, w, h, [], [tx("Nullpunkt", "", 0, h - foot, w, 0.5, true)], {"then": "Nullpunkt"}),
		"high": func():
			k.nine("modul", x - w / 2, y - h / 2, w, h, 0.8)
			_dish(at.x, at.y, g, true)}


func _zero() -> Dictionary:
	var ct := top0() + (34 if small() else 46)
	var cb := low()
	var g := minf(vw - 96, minf(cb - ct - 78, 290))
	var x := vw / 2
	var y := ct + g / 2 + maxf(0, (cb - ct - 78 - g) * 0.42)
	var py := minf(cb - 34, y + g / 2 + 58 + maxf(0, (cb - ct - 78 - g) * 0.2))
	var free := py - y - g / 2
	var end := minf(cb - 10, py - 46) if vw < 350 else cb - 10
	return {
		"ball": {"p": V(x, y), "g": g, "mini": false},
		"main": zero_out if zeroed else "zero", "head": ["Halte das Gerät bequem", "So liegt die Scheibe später still."],
		"wires": [{"id": "auf", "p": [V(x, DY - DR + 4), V(x, py + 13)]}, {"id": "zu", "p": [V(x, py - 13), V(x, y + g / 2 - 6)]}, via_disc(), from_disc(zero_out)],
		"low": func():
			rail(2, x - 34)
			rail(x + 34, vw - 9, true, false)
			for q in [-1, 1]:
				k.bundle([V(x + q * (g / 2 - 4), y - g * 0.18), V(x + q * (g / 2 + 22), y - g * 0.18), V(x + q * (g / 2 + 22), y - g * 0.44)], 5, {"r": 12.0, "ve": 1})
				k.bundle([V(x + q * (g / 2 - 4), y + g * 0.2), V(x + q * (g / 2 + 26), y + g * 0.2), V(x + q * (g / 2 + 26), end)], 6, {"r": 16.0, "ve": 1})
			if free > 70:
				k.vias(x - 96, py - 14, 4, 4)
			corners(),
		"high": func():
			_dish(x, y, g)
			k.put("loch", x, py, 0.95)
			if free > 70:
				k.fill(x - 128, y + g / 2 + 22, 96, free - 44, 1)
				k.fill(x + 34, y + g / 2 + 22, 96, free - 56, 4)
				k.fill(x - 128, py + 22, 100, cb - py - 26, 6)
				k.fill(x + 34, py + 30, 96, cb - py - 34, 3)
			if y - g / 2 - ct > 16:
				k.fill(x - 90, y - g / 2 - 34, 180, 27, 0),
		"items": [btn("zero", x - g / 2, y - g / 2, g, g),
			btn("zero", x - 32, py - 28, minf(vw / 2 + 20, 214), 56, [["lot", 32, 28, 0.95]], [tx("Neu setzen" if zeroed else "Setzen", "so wie jetzt", 66, 7, 130)], {"on": zeroed, "then": "Neu setzen"})]}


# ---------------------------------------------------------------- Level: fünf Kapitel an einer Hauptleitung vom Lüfter zum Prozessor
static func zone(n: int) -> int:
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


## Fertig sind Level mit allen Errungenschaften, Zonen ohne offenes Level und nach dem letzten Level der Weg zur Endlosrunde
func finished() -> Dictionary:
	return {"full": levels.filter(func(l): return l.stars.all(func(on): return on)).map(func(l): return l.n), "loop": loop_open(),
		"rows": range(ZONES.size()).filter(func(i): return range(ZONES[i][1], ZONES[i][2] + 1).all(func(n): return levels[n - 1].stars[0]))}


## Was seit dem letzten Blick fertig wurde und wann es an der Reihe ist: Lötstellen, Endlosrunde, Zonen, dann läuft das Bauteil an
func _newly(now: Dictionary) -> Dictionary:
	var old: Dictionary = closed if closed else now
	var out := {"full": now.full.filter(func(n): return not old.full.has(n)), "rows": now.rows.filter(func(i): return not old.rows.has(i)), "loop": now.loop and not old.loop and not round.open}
	var t := 1.33 if fresh() else 0.35           # ein neu geöffnetes Level zündet zuerst
	out.full_at = t
	if out.full:
		t += FILL + PAUSE
	out.loop_at = t
	if out.loop:
		t += REACH + EIGHT + PAUSE
	out.rows_at = t
	out.part_at = t + RING - 0.06
	return out


## Leiterbahn um eine Zone: vom letzten Platz zum Rand, dann oben und unten herum. Unter der Hauptleitung bx taucht sie zwischen zwei Durchkontaktierungen weg
func _loop_way(from: Vector2, y: float, h: float, bx: float) -> Dictionary:
	var r := vw - 13.5
	var lx := 13.5
	var e := 3.0 if vw < 350 else 9.0            # auf schmalen Bildschirmen schnitte eine größere Ecke den Namen an
	var out := {"stub": [from, V(r, y)], "right": [], "left": [], "vias": []}
	for side in [-1, 1]:
		var q: float = y + side * (h / 2 - 1)
		out.right.append([V(r, y), V(r, q - side * 9), V(r - 9, q), V(bx + 7, q)])
		out.left.append([V(bx - 7, q), V(lx + e, q), V(lx, q - side * e), V(lx, y)])
		out.vias.append_array([V(bx + 7, q), V(bx - 7, q)])
	return out


## u: Anteil des Wegs, der schon liegt
func _strip(q: Array, w: float, u := 1.0) -> void:
	var part := q if u >= 1 else Kit.span(q, 0, Kit.length(q) * u) if u > 0 else []
	if part.size() > 1:
		k.line(part, Color("050607"), w + 2)
		k.line(part, Color("b98a34"), w)


## Leiterbahn um eine fertige Zone, t: Sekunden seit Beginn. Ein Licht läuft den beiden Spitzen voraus
func _draw_way(way: Dictionary, t := 99.0) -> void:
	if t <= 0:
		return
	var a := Kit.length(way.right[0])
	var b := Kit.length(way.left[0])
	var end := RING - 0.06
	var mid := 0.06 + (end - 0.06) * a / (a + b)
	_strip(way.stub, 2, t / 0.06)
	for i in 2:
		_strip(way.right[i], 1.5, (t - 0.06) / (mid - 0.06))
		_strip(way.left[i], 1.5, (t - mid) / (end - mid))
	var on := clampf((t - mid + 0.04) / 0.08, 0, 1)
	for p in way.vias if on > 0 else []:
		k.dot(p, 2.5, Color(Kit.GOLD, on))
		k.dot(p, 1, Color("0c0d0f", on))
	var u := (t - 0.06) / (end - 0.06)
	for i in 2 if u > 0 and u < 1 else 0:
		var q: Array = way.right[i] + way.left[i]
		k.glow(_spark, Kit.span(q, 0, maxf(0.5, Kit.length(q) * u))[-1], 12.7, Color(1, 1, 1, minf(1, minf(u / 0.02, (1 - u) / 0.03))))


## Das Gold einer frisch vollen Lötstelle wächst aus den drei Bahnen zur Mitte
func _pour_in(p: Vector2, q: float, t: float) -> void:
	if t <= 0:
		return
	var u := clampf(t / FILL, 0, 1)
	var a := minf(1, t / 0.06)
	var inner := 17.6 - lerpf(2.2, 22, Kit.ease_css(u, 0.45, 0, 0.35, 1))
	if inner <= 0.4:
		_tin(p, 19.5 * q, _full, a)
	else:
		var gap := 0.17 * (1 - Kit.ease_css(minf(1, u / 0.35), 0, 0, 0.58, 1))
		for i in 3:
			var rim := []
			var hole := []
			for j in 25:
				var w := -PI / 2 + i * TAU / 3 + lerpf(gap, TAU / 3 - gap, j / 24.0)
				var v := Vector2.from_angle(w) * q / cos(fposmod(w + PI / 8, PI / 4) - PI / 8)
				rim.append(v * 19.5)
				hole.push_front(v * inner)
			var all := rim + hole
			k.c.draw_colored_polygon(k.pxs(all.map(func(v): return p + v)), Color(1, 1, 1, a), PackedVector2Array(all.map(func(v): return v / (39 * q) + V(0.5, 0.5))), _full)
	var edge := clampf((t - FILL + 0.12) / 0.16, 0, 1)
	if edge > 0:
		k.line(Kit.shut(Kit.oct(p, 19.5 * q)), Color(Color("ffe9b8"), 0.55 * edge), 0.9)


## Der Strom läuft einmal durch die Acht, dann schließt sich der Ring. t: Sekunden, seit er den Platz erreicht hat
func _eight_in(p: Vector2, q: float, t: float) -> void:
	if t <= 0:
		return
	var a := clampf((t - EIGHT + 0.12) / 0.24, 0, 1)
	if a > 0:
		k.glow(_shine, p, 36 * q, Color(1, 1, 1, 0.5 * a))
		_wreath(p, q, [true, true, true], 0.0, a)
	var u := Kit.ease_css(clampf(t / EIGHT, 0, 1), 0.4, 0, 0.5, 1)
	var way := _infinity(p, 9 * q)
	var part := Kit.span(way, 0, maxf(0.5, Kit.length(way) * u))
	k.line(part, Color("ffcf6b"), 2.5 * q)
	if t < EIGHT:
		k.glow(_spark, part[-1], 8.5, Color(1, 1, 1, minf(1, minf(u / 0.03, (1 - u) / 0.04))))


## Lötstelle, mit einem Verlauf gefüllt
func _tin(p: Vector2, r: float, tex: Texture2D, a := 1.0) -> Array:
	var o := Kit.oct(p, r)
	k.c.draw_colored_polygon(k.pxs(o), Color(1, 1, 1, a), PackedVector2Array(o.map(func(v): return (v - p) / (2 * r) + V(0.5, 0.5))), tex)
	return o


## Errungenschaften am Rand der Lötstelle: drei Bahnen im Uhrzeigersinn ab oben, Ziel, alle Zellen, ohne Verlust
func _wreath(p: Vector2, q: float, have: Array, gap := 0.17, shown := 1.0) -> void:
	for i in 3:
		var arc := []
		for j in 65:
			var a := -PI / 2 + i * TAU / 3 + lerpf(gap, TAU / 3 - gap, j / 64.0)
			arc.append(p + Vector2.from_angle(a) * 17.6 * q / cos(fposmod(a + PI / 8, PI / 4) - PI / 8))
		k.line(arc, Color("050607", shown), 6.4 * q)
		k.line(arc, Color(Kit.GOLD if have[i] else Color("3b3017"), shown), 4.4 * q)
		if have[i]:
			k.line(arc.map(func(v): return v - V(0.5, 0.6)), Color("ffe39a", shown), 1.5 * q)


## Lötstelle eines offenen Levels. Erst mit allen drei Errungenschaften ist sie ganz aus Gold
func _spot(p: Vector2, q: float, stars: Array, gold: bool) -> void:
	if gold:
		k.put("pad", p.x, p.y, q)
		_tin(p, 19.5 * q, _full)
	else:
		k.put("padzu", p.x, p.y, q)
		_wreath(p, q, stars)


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
	var pos := levels.map(func(l): return V(x0 + cell * (l.n - ZONES[zone(l.n)][1] + 0.5), by.call(zone(l.n))))
	# Start am Rand des Lüfters, unter 45 Grad zur Hauptleitung, dann gerade nach oben
	var u := vw / 2 - DR * 0.72
	var root := [V(u, DY - DR * 0.7), V(bx, DY - DR * 0.7 - (u - bx))] if bx < u else [V(bx, DY - sqrt(maxf(0, DR * DR - pow(vw / 2 - bx, 2))) + 3)]
	var way := func(n: int) -> Array: return Kit.bend(root + [V(bx, by.call(zone(n))), pos[n - 1]], 7)
	var face := _shield(cy, cw, ch)
	var mine := zone(sel)
	var had := was if was > 0 else sel
	var other := zone(had) != mine
	var neu := fresh()
	var nx := up_next()
	# Der Strom fließt ab dem Stück, das alter und neuer Weg gemeinsam haben, in derselben Zone zieht er sich auch zurück
	var path: Array = way.call(sel)
	var long := Kit.length(path)
	var flow := {"q": path, "path": path, "from": long, "to": long, "wait": 0.56 if neu and had != sel else 0.0}
	if other:
		flow.from = Kit.length(root + [V(bx, by.call(mini(zone(had), mine)))]) - 7
	elif had != sel:
		flow.from = Kit.length(way.call(had))
		if had > sel:
			flow.path = way.call(had)
		else:
			flow.from = minf(long, flow.from)
	var late: float = flow.wait + 0.25
	var done := finished()
	var news := _newly(done)
	var now := {"full": [], "rows": [], "loop": false} if Kit.calm else news    # bei reduzierter Bewegung steht sofort alles
	var gold := func(l: Dictionary) -> bool: return done.full.has(l.n) and not now.full.has(l.n)
	var free: bool = done.loop and not now.loop
	var last := V(x0 + cell * 3.5, by.call(ZONES.size() - 1))      # letzter Platz: die Endlosrunde
	var items := [settings_button(), btn("start", 16, cy, cw, ch)]
	for l in levels:
		var p: Vector2 = pos[l.n - 1]
		items.append(btn("L%d" % l.n, p.x - cell / 2, p.y - bh / 2, cell, bh, [["padring", cell / 2, bh / 2, pk]] if l.n == nx else [], [],
			{"num": l.n, "part": l.open and not gold.call(l) and l.n != nx, "gold_at": news.full_at + FILL * 0.45 if now.full.has(l.n) else -1.0, "lock": not l.open, "on": l.n == sel, "k": pk, "next": l.n == nx, "fresh": l.n == neu}))
	var ways := {}
	for i in done.rows:
		ways[i] = _loop_way(last if i == ZONES.size() - 1 else pos[ZONES[i][2] - 1], by.call(i), bh - 3, bx)
	var tones := []
	if news.full:
		tones.append([466, 0.13, news.full_at + FILL - 0.06])
	if news.loop:
		tones.append([587, 0.16, news.loop_at + REACH + EIGHT - 0.06])
	if news.rows:
		tones.append([ZONE_TONE[news.rows[0]] / 2.0, 0.2, news.part_at])
	items.append(btn("round", last.x - cell / 2, last.y - bh / 2, cell, bh))
	return {
		"main": "start", "head": ["Level|viele", ""], "wires": [via_disc(), from_pad("set")], "items": items, "flow": flow,
		"tone": [587, 0.24, 0.92] if neu else [ZONE_TONE[mine], 0.12, 0.25] if other else [], "tones": tones,
		"grow": func(age: float):                    # über dem Strom, unter den Teilen
			for i in now.rows:
				_draw_way(ways[i], age - news.rows_at)
			if now.loop:
				_strip([pos[-1], last], 2.4, (age - news.loop_at) / REACH),
		"low": func():
			rail(2, vw - 172)
			for i in ZONES.size():
				k.pour(12, by.call(i) - bh / 2 + 1.5, vw - 24, bh - 3, 10)
			var o := nx if nx else levels.size()
			var top_: float = by.call(zone(o))
			k.trace([V(bx, top_), V(bx, cy + ch - 6)], 3.2, 1.0 if levels[-1].stars[0] else 0.42)
			k.trace(root + [V(bx, top_)], 3.2)
			for i in ZONES.size():
				k.trace([V(bx, by.call(i)), pos[ZONES[i][2] - 1]], 2.4, 0.42)
				if levels[ZONES[i][1] - 1].open:
					k.trace([V(bx, by.call(i)), pos[clampi(o, ZONES[i][1], ZONES[i][2]) - 1]], 2.6)
			k.trace([pos[-1], last], 2.4, 1.0 if free else 0.42)
			for i in ways:
				if not now.rows.has(i):
					_draw_way(ways[i])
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
				if not l.open or l.n == nx:
					k.put("padzu", p.x, p.y, pk)
				else:
					_spot(p, pk, l.stars, gold.call(l))
			_eight(last, pk, free)
			k.put("loch", vw - 44, top0() + 15, 0.56),
		"alive": func(age: float):
			for i in ZONES.size():
				var t := 99.0                             # das Bauteil einer fertigen Zone bleibt in Betrieb
				var spin := deg_to_rad(Time.get_ticks_msec() * 0.08)
				if now.rows.has(i):
					t = age - news.part_at
					spin = air_turn(t)
				elif not done.rows.has(i):
					if i != mine:
						if i == 3:
							_wake(3, kx, kw, y0.call(3), h, 0, 0)
						continue
					t = age - late if other and not Kit.calm else 99.0
					spin = air_turn(age - late if other else age + 1.15)
				_wake(i, kx, kw, y0.call(i), h, t, 0.0 if Kit.calm else spin)
			for n in now.full:
				_pour_in(pos[n - 1], pk, age - news.full_at)
			if now.loop:
				_eight_in(last, pk, age - news.loop_at - REACH),
		"key": func(p: Vector2, q: float, a: float, halo: bool):    # leuchtende Taste
			if halo:
				k.glow(_shine, p, 46 * q, Color(1, 1, 1, a))
			k.line(Kit.shut(_tin(p, 19.5 * q, _key, a)), Color(Color("fff6dc"), a), 1.1),
		"ring": func(p: Vector2, q: float, a: float):    # Rahmen der Wahl, lässt die Mitte frei
			for w in [[24.5, 7.0, "050607"], [25.5, 3.2, "ffb02e"], [25.0, 0.9, "ffe9b8"]]:
				k.line(Kit.shut(Kit.oct(p, w[0] * q)), Color(Color(w[2]), a), w[1] * q)}


# ---------------------------------------------------------------- Endlosrunde: ein Platz hinter dem letzten Level und vier Tafeln mit Zählwerk
func loop_open() -> bool:
	return levels[-1].stars[0]


## Liegende Acht als Leiterbahn
static func _infinity(p: Vector2, q: float) -> Array:
	var c := Curve2D.new()
	for a in [[V(0, 0), V(-0.55, 0.78), V(0.55, -0.78)], [V(1.25, 0), V(0, -0.62), V(0, 0.62)], [V(0, 0), V(0.55, 0.78), V(-0.55, -0.78)], [V(-1.25, 0), V(0, -0.62), V(0, 0.62)], [V(0, 0), V(-0.55, 0.78), V(0, 0)]]:
		c.add_point(p + a[0] * q, a[1] * q, a[2] * q)
	return Array(c.tessellate(5, 2))


## Der Platz im Levelmenü. Eine offene Runde lässt ihn leuchten, drei Punkte darunter zeigen ihre Scheiben
func _eight(p: Vector2, q: float, free: bool) -> void:
	var open: Dictionary = round.open
	if free:
		k.glow(_shine, p, (48 if open else 36) * q, Color(1, 1, 1, 1.0 if open else 0.5))
	k.put("padzu", p.x, p.y, q)
	if free and open:
		k.line(Kit.shut(_tin(p, 19.5 * q, _key)), Color("fff6dc"), 1.1)
	elif free:
		_wreath(p, q, [true, true, true], 0.0)
	k.line(_infinity(p, 9 * q), Color("8d9092") if not free else Color("201603") if open else Color("ffcf6b"), 2.5 * q)
	for i in 3 if free and open else 0:
		var d := p + V((i - 1) * 8, 25 * q + 4)
		var on: bool = i < open.lives
		k.dot(d, 2.85, Color("ffb02e") if on else Color("6d5522"))
		k.dot(d, 1.95, Color("ffe2a0") if on else Color("08090a"))


static func number(n: int) -> String:
	var t := str(n)
	for i in range(t.length() - 3, 0, -3):
		t = t.insert(i, "," if Words.english else ".")
	return t


## Faktor der Serie, „×1,4“
static func times(f: float) -> String:
	return "×" + str(snappedf(f, 0.1)).trim_suffix(".0").replace(".", "." if Words.english else ",")


## Unterteil der Tafeln: links „Neue Runde“ oder Bestückung, rechts zurück zu den Leveln
func _foot(fresh_: bool) -> Dictionary:
	var cb := low()
	var h := 100.0 if small() else 118.0
	var mw := minf(112, (vw - 118) / 2 - 10)
	var y := cb - h / 2 - 2
	var xl := 18 + mw / 2
	var xr := vw - 18 - mw / 2
	var ty := h - (31 if small() else 36)
	var wires := [{"id": "levels", "p": [V(vw / 2 + DR - 4, DY), V(xr, DY), V(xr, y + h / 2 - 4)]}]
	var items := [btn("levels", xr - mw / 2, y - h / 2, mw, h, [], [tx("Level|viele", "", 0, ty, mw, 0.5, true)]), pin("levels", V(xr, DY))]
	if fresh_:
		wires.append({"id": "new", "p": [V(vw / 2 - DR + 4, DY), V(xl, DY), V(xl, y + h / 2 - 4)]})
		items.append(btn("new", xl - mw / 2, y - h / 2, mw, h, [], [tx("Neue Runde", "", 0, ty, mw, 0.5, true)]))
		items.append(pin("new", V(xl, DY)))
	return {"top": cb - h - 4, "wires": wires, "items": items, "low": func():
		if not fresh_:
			k.pour(xl - mw / 2, y - h / 2, mw, h, 10),
	"high": func():
		if fresh_:
			k.nine("modul", xl - mw / 2, y - h / 2, mw, h, 0.8)
			k.put("zNochmal", xl, y - 12, 1.05)
			k.put("loch", xl, DY, 0.62)
		else:
			k.fill(xl - mw / 2 + 8, y - h / 2 + 10, mw - 16, h - 20, 3)
		k.nine("modul", xr - mw / 2, y - h / 2, mw, h, 0.8)
		k.put("zLevel", xr, y - 12, 1.05)
		k.put("loch", xr, DY, 0.62)}


func _loop(m: String) -> Dictionary:
	match m:
		"clear":
			return _panel({"main": "onward", "head": [Words.t("Etappe %s geschafft", [run.stage]), "Ohne Verlust: Eine Scheibe ist zurück." if run.back else "Zellen und Serie zählen extra." if run.stage == 1 else ""], "name": "Punkte",
				"from": run.points - run.won, "to": run.points, "plus": "+" + number(run.won), "lives": run.lives, "back": run.back, "cols": _bill(run.parts, run.cells, run.won, times(run.next)), "split": [0, 0.37, 0.67, 1]})
		"hold":
			return _panel({"main": "resume", "head": ["Pause", ""], "name": "Etappe", "big": str(run.stage), "lives": run.lives, "fresh": true, "mid": _middle() if tilt else {}})
		"over":
			return _panel({"main": "anew", "head": ["Runde zu Ende", "Das ist dein neuer Bestwert." if run.record else Words.t("Dein Bestwert: %s", [number(run.best)])], "name": "Punkte", "from": 0, "to": run.points, "lives": 0, "lamp": run.record,
				"cols": _bill(run.done, run.cells, run.points, ""), "split": [0, 0.37, 0.67, 1]})
	var far := [Words.t("%s Abschnitt" if round.far == 1 else "%s Abschnitte", [round.far]), "Weiteste Runde"] if round.far else ["–", "Noch keine Runde gespielt"]
	var open: Dictionary = round.open
	if open:
		return _panel({"main": "goon", "head": ["Idle Loop", Words.t("Deine Runde wartet vor Etappe %s.", [open.stage])], "name": "Punkte", "from": open.points, "to": open.points, "lives": open.lives, "fresh": true,
			"cols": [[number(round.best), "Bestwert|kurz"], far] if round.best else []})
	return _panel({"main": "begin", "head": ["Idle Loop", "Drei Scheiben je Runde. Etappe ohne Verlust: Eine kommt zurück."], "name": "Bestwert", "from": round.best, "to": round.best, "lives": 3, "cols": [["+" + str(int(Endless.book().rules.base)), "Abschnitt"], ["+" + str(int(Endless.book().rules.cell)), "Zelle"], [Words.t("bis %s", [times(Endless.book().rules.most)]), "Ohne Verlust|Serie"]], "split": [0, 0.3, 0.54, 1]})


## Rechnung unter dem Zählwerk: Die drei Teile ergeben zusammen die Punkte
func _bill(parts: int, cells: int, all: int, next: String) -> Array:
	var r: Dictionary = Endless.book().rules
	var a := int(r.base) * parts
	var b := int(r.cell) * cells
	return [[number(a), Words.t("%s Abschnitt" if parts == 1 else "%s Abschnitte", [parts])], ["+" + number(b), Words.t("%s Zelle" if cells == 1 else "%s Zellen", [cells])], ["+" + number(all - a - b), Words.t("Serie") + (" " + next if next else "")]]


## Tafel, um die die Hauptleitung als geschlossene Schleife zum Lüfter zurückläuft.
## q: main, head, name, from und to (Zählwerk) oder big, lives, back (eine Scheibe kommt zurück), cols [[Wert, Name]], fresh (Taste „Neue Runde“), lamp, mid (Taste „Nullpunkt“)
func _panel(q: Dictionary) -> Dictionary:
	var f := _foot(q.get("fresh", false))
	var sm := small()
	var big: String = q.get("big", "")
	var cols: Array = q.get("cols", [])
	var rows := k.lines(Words.t(q.head[1]), sub_wide(), 14.0 if sm else 15.0, 400).size() if q.head[1] else 0
	var r0 := 10.0 if sm else 15.0
	var cx := 27.0
	var cw := vw - 54
	var l0: float = top0() + (32 if sm else 38) + rows * (19 if sm else 20.5) + (8 if sm else 16)
	var room: float = f.top - l0 - 2 * r0 - (8 if sm else 14)
	var ch := minf(room, 150.0 if big else (240.0 if vw > 410 else 226.0) if cols else 176.0)
	var lo: float = l0 + minf(46, maxf(0, (room - ch) * 0.28))
	var cy: float = lo + r0
	var lu: float = cy + ch + r0
	var m := 16.0 if cw < 240 else 20.0
	var ix := cx + m
	var iw := cw - 2 * m
	var p := 13.0 if sm and ch < 190 else 19.0
	var ko: float = cy + p + (12 if sm else 14)
	var foot := 40.0 if cols else 0.0
	var wy: float = ko + ((18.0 if sm else 22.0) if big else 25.0 if sm else 31.0)
	var wh := minf(92.0 if big else 80.0, cy + ch - p - foot - ((13.0 if sm else 20.0) if cols else 0.0 if big else 8.0) - wy)
	var sy: float = cy + ch - p - 36
	var part: Array = q.get("split", range(cols.size() + 1).map(func(i): return i / maxf(1, cols.size())))      # Spalten der unteren Zeile als Anteile
	var disc := func(i: int) -> Vector2: return V(cx + cw - m - 14 - (2 - i) * 32, ko - 1)
	var back: bool = q.get("back", false)
	var mid: Dictionary = q.get("mid", {})
	var out := {
		"ball": mid.get("ball", {}), "main": q.main, "title": true, "head": q.head,
		"said": [["%s %s" % [Words.t(q.name), big if big else number(q.to)], Rect2(cx, cy, cw, ch - foot)]] + range(cols.size()).map(func(i): return ["%s %s" % [Words.t(cols[i][1]), cols[i][0]], Rect2(ix + iw * part[i], sy, iw * (part[i + 1] - part[i]), 36)]),
		"items": f.items + ([mid.item] if mid else []),
		"wires": [{"id": q.main, "p": [V(vw / 2 - 7, DY - DR + 4), V(vw / 2 - 7, lu), V(12, lu), V(12, lo), V(vw - 12, lo), V(vw - 12, lu), V(vw / 2 + 7, lu), V(vw / 2 + 7, DY - DR + 4)]}] + f.wires,
		"low": func():
			f.low.call()
			var gap: float = f.top - lu
			if gap > 64:
				for a in [-1, 1]:
					k.bundle([V(vw / 2 + a * 46, lu + gap / 2), V(vw / 2 + a * (vw / 2 + 8), lu + gap / 2)], 7 if gap > 150 else 5, {"vs": 1})
			corners(),
		"high": func():
			k.nine("kern", cx, cy, cw, ch, 0.72 if sm else 0.85)
			if not big:
				Counter.housing(k, ix, wy, iw, wh, Counter.places(q.from, q.to))
			for i in 3:
				var d: Vector2 = disc.call(i)
				if i < q.lives and not (back and i == q.lives - 1):
					k.fan("", d, 11.52 * 74 / 54, i * 0.4)
				else:
					k.put("minileer", d.x, d.y, 0.72)
			if q.get("lamp"):
				k.put("zelle", ix + 7, ko - 1, 0.4)
			k.row(Words.t(q.name), ix + (21 if q.get("lamp") else 0), ko - 10, 17.5, 13, 400, Kit.MATT)
			if q.has("plus"):
				k.row(q.plus, ix + k.wide(Words.t(q.name), 13, 400) + 9, ko - 10, 17.5, 14, 700, Kit.CELL)
			if big:
				k.row(big, ix - 3, wy + 4, wh * 0.8, wh, 700, Kit.PRINT, 0, -0.06)
			for i in cols.size():
				var left: float = ix + iw * part[i]
				var sw: float = iw * (part[i + 1] - part[i])
				var x := left + (10 if i else 0)
				if i:
					k.line([V(left, sy + 3), V(left, sy + 35)], Color(1, 1, 1, 0.12), 1)
				var fs := fit(cols[i][0], sw - (14 if i else 8), 18, 13)
				k.row(cols[i][0], x, sy, fs * 1.15, fs, 700, Kit.PRINT, 0, -0.03)
				k.row(Words.t(cols[i][1]), x, sy + fs * 1.15 + 2, 16, 12.5, 400, Kit.MATT)
			f.high.call()
			if mid:
				mid.high.call()}
	if not big:
		out.count = [Rect2(ix, wy, iw, wh), q.from, q.to]
	if q.get("lamp"):                                # neuer Bestwert: leuchtet erst, wenn die letzte Walze eingerastet ist
		out.alive = func(age: float):
			var t := 1.0 if Kit.calm else clampf((age - Counter.done(q.from, q.to)) / 0.2, 0, 1)
			if t > 0:
				k.glow(_shine, V(ix + 7, ko - 1), 24 * lerpf(0.6, 1, t))
				k.put("zelle", ix + 7, ko - 1, 0.4)
	if back:
		out.alive = func(age: float):
			var t := 1.0 if Kit.calm else clampf((age - 1.9) / 0.42, 0, 1)
			var e := Kit.ease_css(t, 0.3, 0, 0.3, 1)
			if t > 0:
				k.fan("", disc.call(q.lives - 1) - V(0, 9 * (1 - e)), 11.52 * 74 / 54 * lerpf(1.18, 1, e), 0.0, Color(1, 1, 1, minf(1, t / 0.6)))
	return out


## Breite des Satzes unter der Überschrift
func sub_wide() -> float:
	return minf(286, vw - 62)


# ---------------------------------------------------------------- Einstellungen: Lötbrücken schalten Piezo, Flachspule und Sensor zu
func _settings() -> Dictionary:
	var ct := top0() + (34 if small() else 46)
	var cb := low() - 4
	var list := [["sound", "Ton", "", sound, "piezo", 0.94], ["music", "Musik", "", music, "wendel", 0.94]] + ([["buzz", "Vibration", "", buzz, "", 0.94]] if motor else [])
	list.append(["control", "Neigen", "Das Gerät steuert" if tilt else "Der Finger steuert", tilt, "sensor", 0.66])
	var n := list.size()
	var rh := (cb - ct) / n
	var tight := rh < 104                          # vier Zeilen auf kleinen Bildschirmen: kleinere Lötbrücken
	var jk := 0.74 if tight else 0.92
	var q := minf(1.12, minf((rh - 10) / 100, vw / 375))
	var dy := 15 * minf(1, q + 0.1)
	var rows := []
	var wires := []
	var items := []
	for i in n:
		var o: Array = list[i]
		var l := i % 2 == 1
		var y := ct + rh * (i + 0.5)
		var cx := vw - 28 - 52 * q if l else 28 + 52 * q
		var jx := 76.0 if l else vw - 76
		var d := 1 if l else -1
		var jy := y + dy
		rows.append({"l": l, "y": y, "cx": cx, "jx": jx, "s": d, "n": o[4], "k": q * o[5]})
		var e := (12.0 if i == 1 else 19.0) if l else vw - (19 if i == 2 else 10)
		var dx := vw / 2 - d * (DR - 6)
		var ly: float = DY + [6, 0, -14, -14][i]
		wires.append({"id": o[0], "p": [V(dx, ly), V(e, ly), V(e, jy), V(jx - d * 39 * jk, jy)]})
		wires.append({"id": o[0], "quiet": true, "p": [V(jx + d * 39 * jk, jy), V(cx - d * 40 * q, jy)]})
		var y0 := y - rh / 2 + 2
		var label := tx(o[1], o[2], jx - 46 if l else vw - 192, jy - (21 if tight else 26) - (41 if o[2] else 25) - y0, 150, 0.0 if l else 1.0)
		items.append(btn(o[0], 6, y0, vw - 12, rh - 4, [["zu", jx - 6, jy - y0, jk]], [label], {"on": o[3]}))
	wires.append(from_left([V(ML, rows[0].y), V(rows[0].cx - 44 * q, rows[0].y)]))
	wires.append(from_pad("info"))
	wires.append(seam("x-grade", [V(44, port()), V(64, grade_port()), V(vw + 8, grade_port())]))
	items.append(btn("grade", 18, top0() - 9, 150, 48, [["lot", 26, 24, 0.56]], [tx("Schwierigkeit", "", 48, 14, 102, 0, true)]))
	items.append(btn("info", vw - 132, top0() - 9, 112, 48, [["lot", 88, 24, 0.56]], [tx("Info", "", 0, 14, 68, 1.0, true)]))
	if tilt:
		items.append(btn("rezero", 8, DY - 26, 84, 74, [["lot", 36, 26, 0.7]], [tx("Nullpunkt", "", 0, 52, 84, 0, true)]))
	if wipe:
		wires.append(seam("x-reset", [V(vw - 44, DY), V(vw - 26, DY + 18), V(vw + 8, DY + 18)]))
		items.append(btn("reset", vw - 108, DY - 26, 100, 74, [["lot", 64, 26, 0.7]], [tx("Neu anfangen", "", 0, 52, 100, 1.0, true)]))
	var out := {
		"main": "back", "head": ["Einstellungen", ""], "wires": wires, "items": items,
		"low": func():
			k.trace([V(2, port()), V(44, port())], 1.6, 0.75)
			for r in rows:
				var left: float = -20.0 if r.l else r.cx - 54 * q
				k.pour(left, r.y - rh / 2 + 3, r.cx + 54 * q + 60 if r.l else vw - left + 20, rh - 6, 16)
				if rh > 120:
					k.bundle([V(r.jx + r.s * 30, r.y + dy + 30), V(r.cx - r.s * 30 * q, r.y + dy + 30)], 3, {"vs": 1, "ve": 1, "stag": 9.0})
			corners(),
		"high": func():
			for i in n:
				var r: Dictionary = rows[i]
				if r.n:
					k.put(r.n, r.cx, r.y, r.k)
				if r.n == "sensor":
					k.put("masse", r.cx, r.y, r.k)
				k.put("offen", r.jx, r.y + dy, jk)
				if rh > 112:
					k.fill(118.0 if r.l else 102 * q + 22, r.y - rh / 2 + 12, vw - 228 if r.l else 82.0, 52 if rh > 150 else 27, i * 4 + 1)
			k.put("loch", vw - 44, port(), 0.56)
			k.put("loch", 44, port(), 0.56)
			if wipe:
				k.put("loch", vw - 44, DY, 0.7)
			if tilt:
				k.put("loch", 44, DY, 0.7)}
	if motor:                                    # der Motor bewegt sich, darum liegt er über den ruhenden Bildern
		out.turned = -9.0
		out.alive = func(age: float): _shaker(V(rows[2].cx, rows[2].y), rows[2].k, 9.0 if Kit.calm else age - out.turned)
	return out


## Vibrationsmotor: Stahldose mit Fenster, darin die Unwucht aus Messing. t: Sekunden seit dem Einschalten, dann läuft er kurz an
func _shaker(p: Vector2, q: float, t: float) -> void:
	var u := clampf(t / 0.6, 0, 1)
	var a := -0.6 + TAU * 2 * (1 - pow(1 - u, 2.4))
	p.x += sin(t * 90) * 0.9 * (1 - u)
	var r := 43.0 * q
	for i in [-1, 1]:                            # zwei Anschlussfahnen
		k.area([V(0, -6), V(17, -6), V(17, 6), V(0, 6)].map(func(v): return p + (v + V(37, i * 13)) * q), Color("8f6a20"))
		k.area([V(0, -5), V(15, -5), V(15, 4), V(0, 4)].map(func(v): return p + (v + V(38, i * 13)) * q), Color("d9ac4c"))
		k.dot(p + V(49, i * 13) * q, 2.4 * q, Color("0c0d0f"))
	k.glow(_shade, p + V(2, 5) * q, r + 11 * q)
	_steel_disc(p, r)
	k.dot(p, r - 3 * q, Color("2b2e30"))
	_steel_disc(p, r - 4 * q)
	k.dot(p, r - 9 * q, Color("050607"))
	k.dot(p, r - 10.5 * q, Color("121416"))
	var half := func(from: float, to: float, far: float, wide: float) -> Array:
		var pts := []
		for i in 25:
			pts.append(p + Vector2.from_angle(lerpf(a - far, a + far, i / 24.0)) * to)
		for i in 13:
			pts.append(p + Vector2.from_angle(lerpf(a + wide, a - wide, i / 12.0)) * from)
		return pts
	k.area(half.call(7 * q, r - 12 * q, 1.42, 1.9).map(func(v): return v + V(1.2, 2.2) * q), Color("000000aa"))
	k.area(half.call(7 * q, r - 12 * q, 1.42, 1.9), Color("8f6a20"))
	k.area(half.call(8 * q, r - 13.5 * q, 1.38, 1.8), Color("c4963b"))
	k.ring(p, r - 15 * q, Color("ffe39a", 0.8), 1.2 * q, a - 1.3, a + 1.3)
	k.ring(p, r - 22 * q, Color("8f6a20"), 1.0 * q, a - 1.2, a + 1.2)
	_steel_disc(p, 9 * q)
	k.dot(p, 4 * q, Color("34383a"))
	k.dot(p, 2.6 * q, Color("0a0b0c"))


func _steel_disc(p: Vector2, r: float) -> void:
	var pts := []
	var uv := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(i * TAU / 48)
		pts.append(p + v * r)
		uv.append(V(0.5, 0.5) + v * 0.5)
	k.c.draw_colored_polygon(k.pxs(pts), Color.WHITE, uv, _steel)
	k.ring(p, r, Color("4d5356"), 0.6)


# ---------------------------------------------------------------- Schwierigkeit: drei Leiterbahnen, je schmaler, desto weniger Spielraum
## Höhe der Bahn von der Taste „Schwierigkeit“ zu ihrer Seite, über der Taste „Info“ hinweg
func grade_port() -> float:
	return port() - 20


func _grade() -> Dictionary:
	var sm := small()
	var l0 := top0() + (23.0 if sm else 26.0) * 1.12 + (14.0 if sm else 15.0) * 1.35 + (20 if sm else 34)
	var bus := low() - 2
	var gap := 6.0 if sm else 12.0
	var room := bus - 12 - l0
	var rh := minf((room - 2 * gap) / 3, 78.0 if sm else 96.0)
	var y0 := l0 + (room - 3 * rh - 2 * gap) * 0.3
	var px := vw - 44
	var wires := [seam("in", [V(-8, grade_port()), V(ML, grade_port()), V(ML, DY), V(vw / 2 - DR + 4, DY)])]
	var items := []
	var ys := range(3).map(func(i): return y0 + i * (rh + gap) + rh / 2)
	var list := [["Entspannt", "Mehr Zeit, mehr Halt"], ["Normal", "So ist es gedacht"], ["Anspruchsvoll", "Keine Nachsicht"]]
	for i in 3:
		wires.append({"id": "g%d" % i, "p": [V(vw / 2, DY - DR + 4), V(vw / 2, bus), V(px, bus), V(px, ys[i])]})
		items.append(btn("g%d" % i, 16, ys[i] - rh / 2, vw - 24, rh, [["lot", px - 16, rh / 2, 0.8]], [tx(list[i][0], list[i][1], 66, rh / 2 - (18 if sm else 21), vw - 170)], {"on": grade == i}))
	var free: float = bus - ys[2] - rh / 2
	var out := {
		"main": "back", "title": true, "head": ["Schwierigkeit", "Gilt ab der nächsten Scheibe." if held else "Gilt nicht im Idle Loop."], "wires": wires, "items": items,
		"low": func():
			if free > 70:
				k.bundle([V(24, bus - free / 2), V(vw / 2 - 30, bus - free / 2)], 5, {"vs": 1, "ve": 1})
			corners(),
		"high": func():
			for i in 3:
				k.nine("modul", 16, ys[i] - rh / 2, vw - 100, rh, 0.5)
				_lane(V(48, ys[i]), rh - 26, [26.0, 15.0, 5.0][i])
				k.put("loch", px, ys[i], 0.8)}
	return out


## Ausschnitt mit einer Leiterbahn der Breite w, darauf die Scheibe: So viel Platz bleibt ihr
func _lane(p: Vector2, h: float, w: float) -> void:
	k.area(Kit.cham(p.x - 17, p.y - h / 2, 34, h, 5), Color("050607"))
	k.line(Kit.shut(Kit.cham(p.x - 17, p.y - h / 2, 34, h, 5)), Color(1, 1, 1, 0.13), 1)
	var a := p - V(0, h / 2 - 1)
	var b := p + V(0, h / 2 - 1)
	k.line([a, b], Color("8f6a20"), w)
	k.line([a, b], Color("a67a28"), w - 1.6)
	k.line([a - V(w / 2 - 1.2, 0), b - V(w / 2 - 1.2, 0)], Color("ffe39a", 0.7), 0.9)
	k.glow(_shade, p + V(1.5, 2.5), 12)
	k.fan("", p, 9.5 * 74 / 54, 0.3)


# ---------------------------------------------------------------- Fortschritt zurücksetzen: Löschbrücke wie auf einer Hauptplatine
## Oben, was verloren geht, unten die Steckbrücke. Umgesteckt löscht sie: Das Zinn verschwindet vom letzten Level an, das Zählwerk läuft auf null
func _reset() -> Dictionary:
	var sm := small()
	var gone := not wiped.is_empty()
	var stars: Array = wiped.stars if gone else levels.map(func(l): return l.stars)
	var best: int = wiped.best if gone else round.best
	var open: Dictionary = wiped.open if gone else round.open
	var ask := ["Fortschritt zurücksetzen", "Lässt sich nicht rückgängig machen. Einstellungen bleiben."]
	var h2 := 23.0 if sm else 26.0
	var f := 14.0 if sm else 15.0
	var bh := 62.0 if sm else 78.0
	var by := low() - bh - 2
	# Die Lage richtet sich immer nach der Frage, damit danach nichts springt
	var l0 := top0() + k.wrap(Words.t(ask[0]), vw - 48, h2, 700, -0.035).size() * h2 * 1.12 + k.lines(Words.t(ask[1]), sub_wide(), f, 400).size() * f * 1.35 + (14 if sm else 24)
	var room := by - l0 - (10 if sm else 20)
	var loop: bool = best > 0 or not open.is_empty()
	var m := 14.0 if sm else 20.0
	var ix := 16 + m
	var iw := vw - 32 - 2 * m
	var cell := minf(iw / 8, 44)
	var rest := 2 * m + 24 + 2 * cell
	var wh := clampf(room - rest - 38, 40, 72)
	var ch := minf(room, rest + (38 + wh if loop else 0.0))
	var cy := l0 + maxf(0, (room - ch) * 0.3)
	var ly := cy + m + 24 + 2 * cell + 8
	var q := cell / 50
	var at := func(i: int) -> Vector2: return V(ix + iw / 8 * (i % 8 + 0.5), cy + m + 24 + cell * (floorf(i / 8.0) + 0.5))
	var done := 0 if gone else stars.filter(func(s): return s[0]).size()
	var count := Words.t("%s von %s Level geschafft", [done, stars.size()])
	var post := func(i: int) -> Vector2: return V(46 + i * 23, by + bh / 2)
	var free := by - cy - ch
	var out := {
		"main": "back", "title": true, "head": ["Alles auf Anfang", "Die Geschichte beginnt von vorn."] if gone else ask, "armed": -9.0,
		"said": [[count, Rect2(16, cy, vw - 32, m + 24 + 2 * cell)]] + ([["%s %s" % [Words.t("Bestwert"), number(0 if gone else best)], Rect2(16, ly, vw - 32, cy + ch - ly)]] if loop else []),
		"wires": [seam("in", [V(-8, DY + 18), V(20, DY + 18), V(38, DY), V(vw / 2 - DR + 4, DY)]), {"id": "wipe", "p": [V(vw / 2, DY - DR + 4), V(vw / 2, by + bh - 4)]}],
		"items": [] if gone else [btn("wipe", 16, by, vw - 32, bh, [], [tx("Löschen", "", 106, bh / 2 - (10 if sm else 11), vw - 150)])],
		"low": func():
			if free > 44:
				for a in [-1, 1]:
					k.bundle([V(vw / 2 + a * 46, cy + ch + free / 2), V(vw / 2 + a * (vw / 2 + 8), cy + ch + free / 2)], 5, {"vs": 1})
			corners(),
		"high": func():
			k.nine("kern", 16, cy, vw - 32, ch, 0.72 if sm else 0.85)
			k.row(count, ix, cy + m - 1, 17.5, 13, 400, Kit.MATT)
			for i in stars.size():
				var p: Vector2 = at.call(i)
				if gone or not stars[i][0]:
					k.put("padzu", p.x, p.y, q)
				else:
					_spot(p, q, stars[i], not stars[i].has(false))
			if loop:
				k.row(Words.t("Bestwert"), ix, ly, 17.5, 13, 400, Kit.MATT)
				k.row(Words.t("Offene Runde: Etappe %s", [open.stage]) if open and not gone else "Idle Loop", ix + iw, ly, 17.5, 13, 400, Kit.MATT, 1.0)
				Counter.housing(k, ix, ly + 28, iw, wh, Counter.places(best, 0))
			k.nine("modul", 16, by, vw - 32, bh, 0.6 if sm else 0.8)
			if gone:
				k.row(Words.t("Gelöscht"), 122, by + bh / 2 - (10 if sm else 11), 21, 16 if sm else 18, 600, Kit.MATT, 0, -0.02)
			for i in 3:
				_post(post.call(i))}
	if loop:
		out.count = [Rect2(ix, ly + 28, iw, wh), best, 0 if gone else best]
	out.alive = func(age: float):
		var way := 0.0
		var up := 0.0
		if gone:
			way = 1.0 if Kit.calm else Kit.ease_css(clampf((age - 0.15) / 0.3, 0, 1), 0.5, 0, 0.2, 1)
			up = 0.0 if Kit.calm else sin(PI * way)
		elif out.armed >= 0 and not Kit.calm:
			up = smoothstep(0, 0.16, age - out.armed)
		_bridge(post.call(0).lerp(post.call(1), way), up)
		var n := 0
		for i in range(stars.size() - 1, -1, -1) if gone and not Kit.calm else []:
			if stars[i][0]:
				_drain(at.call(i), q, stars[i], 1 - clampf((age - 0.5 - n * 0.07) / 0.22, 0, 1))
				n += 1
	return out


## Lötstelle eines gelöschten Levels, a: was noch zu sehen ist
func _drain(p: Vector2, q: float, stars: Array, a: float) -> void:
	if a <= 0:
		return
	if stars.has(false):
		_wreath(p, q, stars, 0.17, a)
	else:
		k.put("pad", p.x, p.y, q, Color(1, 1, 1, a))
		_tin(p, 19.5 * q, _full, a)


## Stift einer Steckleiste
func _post(p: Vector2) -> void:
	k.area(Kit.cham(p.x - 10.5, p.y - 11, 21, 22, 4), Color("060708"))
	k.line(Kit.shut(Kit.cham(p.x - 10.5, p.y - 11, 21, 22, 4)), Color(1, 1, 1, 0.13), 1)
	k.area(Kit.cham(p.x - 4.5, p.y - 4.5, 9, 9, 1.5), Color("8f6a20"))
	k.area(Kit.cham(p.x - 4.5, p.y - 4.5, 7.5, 7.5, 1.5), Color("ffe39a"))


## Steckbrücke über zwei Stiften, p: der linke. up: 0 steckt, 1 abgezogen
func _bridge(p: Vector2, up: float) -> void:
	var c := p + V(11.5, 0)
	var z := 1 + 0.1 * up
	var box := func(w: float, h: float, e: float, d: Vector2) -> Array: return Kit.cham(c.x - w / 2 * z + d.x, c.y - h / 2 * z + d.y, w * z, h * z, e * z)
	k.area(box.call(45, 29, 6, V(2, 3) * (1 + 2.2 * up)), Color(0, 0, 0, 0.55 - 0.2 * up))
	var lift := V(0, -3 * up)
	k.area(box.call(43, 27, 5, lift), Color("3b4043"))
	k.area(box.call(41, 25, 4.5, lift + V(0.7, 0.8)), Color("1b1e20"))
	k.line([c + lift + V(-17, -13) * z, c + lift + V(17, -13) * z], Color("c9cfd1", 0.75), 1)
	k.area(box.call(27, 9, 2.5, lift), Color("08090a"))          # Schlitz mit dem Kontaktblech
	k.area(box.call(23, 4, 1, lift), Color("d8a63a"))


# ---------------------------------------------------------------- Unterteil von Pause und Levelende
func _trio(next: String, mid := {}) -> Dictionary:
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
	if mid:
		items.append(mid.item)
	elif next:
		items.append(btn(next, vw / 2 - 40, y - h / 2, 80, h, [["zuh", 40, h / 2, 0.92]]))
	items.append(pin("again", V(xl, DY)))
	items.append(pin("levels", V(xr, DY)))
	return {"h": h, "y": y, "top": cb - h - 4, "wires": wires, "items": items, "high": func():
		for x in [xl, xr]:
			k.nine("modul", x - mw / 2, y - h / 2, mw, h, 0.8)
		k.put("zNochmal", xl, y - 12, 1.05)
		k.put("zLevel", xr, y - 12, 1.05)
		if mid:
			mid.high.call()
		elif next:
			k.put("offenh", vw / 2, y, 0.92)
		k.put("loch", xl, DY, 0.62)
		k.put("loch", xr, DY, 0.62)}


func _halt() -> Dictionary:
	var mid := _middle() if tilt else {}
	var t := _trio("play", mid)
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
		"ball": mid.get("ball", {}), "main": "play", "head": ["Pause", ""], "said": [[spell(level), Rect2(16, ct, vw - 32, ch)]], "wires": t.wires + [from_pad("set")], "items": t.items + [settings_button()],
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
	var line := Words.t("%s geschafft", [l.name]) if r.won else Words.t("Verbindung getrennt")
	var lost := Words.t("%s Scheiben verloren" if r.lost > 1 else "%s Scheibe verloren", [r.lost]) if r.lost else Words.t("keine Scheibe verloren")
	return {
		"said": [[line, Rect2(16, cy, vw - 32, 40)]] + g.filter(func(a): return a.on).map(func(a): return [Words.t(a.t), Rect2(a.x - 50, a.y - 24 * q, 100, 48 * q + 18)])
			+ [["%s %d / %d" % [Words.t("Zellen"), r.cells, l.cells], Rect2(16, cy + 40, (vw - 32) / 2, ch - 40)], [lost, Rect2(vw / 2, cy + 40, (vw - 32) / 2, ch - 40)]],
		"main": "next" if on else "levels" if gone else "again",
		"title": gone, "head": ["Der Computer ist aus", "Alle 16 Level geschafft"] if gone else ["", ""],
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
				k.row(line, 42, cy + 15, 19.2, 16, 600, Kit.PRINT, 0, -0.02)
			var fs := 31.0 if small() else 38.0
			var by := my - (24 if ch < 100 else 28)
			k.row(str(int(r.cells)), 42, by, fs, fs, 700, Kit.PRINT, 0, -0.05)
			k.ink(" / %d" % l.cells, 42 + k.wide(str(int(r.cells)), fs, 700, -0.05), by + fs * 0.84, 19, 600, Kit.MATT, 0, -0.02)
			k.row(Words.t("Zellen"), 43, my + 12, 17.5, 13, 400, Kit.MATT)
			k.row(lost, vw - 36, my + 12, 17.5, 13, 400, Kit.MATT, 1.0)}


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
	var version := Words.t("Version %s (%s)", [ProjectSettings.get_setting("application/config/version"), ProjectSettings.get_setting("application/config/build")])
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
		items.append(btn(q[0], q[2] - lw / 2, ly - lh / 2, lw, lh, [], [tx(q[1], "Im Browser", 14, lh / 2 - (18 if sm else 20), lw - 20, 0, true)]))
		items.append(pin(q[0], V(q[2], DY)))
	return {
		"main": "back", "head": ["Info & Lizenzen", ""], "said": [["Silicon Nebula, " + version, Rect2(16, ct, vw - 32, hc)]], "wires": wires, "items": items,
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
