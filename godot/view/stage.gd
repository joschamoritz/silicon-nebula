class_name Stage
extends RefCounted
## Setzt die Platine einer Etappe aus den Bildern der Level und der eigenen Bausteine zusammen.
## Jeder Abschnitt kommt aus seinem Bild, Aufdrucke darin sind mit Flicken verdeckt. An den Kontrollpunkten, am Start und am Ziel liegen schmale Übergänge.

const GOAL := 25               ## Nummern in art/joint*: 0 bis 24 Kontrollpunkte (Leitung oben mal 5 plus unten), dann 5 Ziele und 5 Starts
const START := 30

var rows: Array = []                  ## nur für den Anfang: die Reihen aller Stellen
var pieces: Array[Dictionary] = []    ## path: Bild mit %s für die Art, at: linke obere Ecke auf der Platine, size: Größe des Bilds, cut: sichtbarer Teil. Alles in Feldern
var plan := {"main": [], "lanes": []}
var marks: Array[Dictionary] = []     ## Aufdruck: text, x, y, plate: Aussparung im Schild statt weißer Schrift


func _init(run: Endless = null) -> void:
	if not run:
		return
	var n := run.list.size()
	var high := run.rows.size()
	var strips: Array[Dictionary] = []
	var y := high - 3                  # Reihe unter dem Abschnitt
	for i in n:                        # von unten nach oben
		var s: Dictionary = run.list[i]
		var size: int = s.rows.size()
		var top := y - size            # Reihe seines Kontrollpunkts
		_add_section(s, top, size)
		for p: Array in s.main:
			plan.main.append([p[0], p[1] + top])
		for l: Dictionary in s.lanes:
			var m := l.duplicate()
			m.gun = [l.gun[0], l.gun[1] + top]
			for key in ["y", "y0", "y1"]:
				if m.has(key):
					m[key] += top
			plan.lanes.append(m)
		if i == 0:
			_joint(strips, s.under[0], START + int(s.under[1]), 3, Rect2(-5.5, high - 3.5, 11, 3), Slabs.english)
			plan.main.push_front([5.0, high - 2.0])
		if i == n - 1:
			_joint(strips, s.over[0], GOAL + int(s.over[1]), 2, Rect2(-5.5, -0.5, 11, 2))
			plan.main.append([5.0, 1.0])
		else:                          # obere Hälfte nach dem Rand darüber, untere nach dem darunter
			var up: Dictionary = run.list[i + 1]
			var nr := int(up.under[1]) * 5 + int(s.over[1])
			_joint(strips, up.under[0], nr, 1, Rect2(-5.5, top - 0.5, 11, 0.5))
			_joint(strips, s.over[0], nr, 1, Rect2(-5.5, top, 11, 0.5), false, top - 0.5)
			marks.append({"text": "0%d" % (i + 1), "x": _beside(int(up.under[1]), int(s.over[1])), "y": top + 0.15, "plate": false})
		y = top
	pieces.append_array(strips)
	marks.append({"text": str(run.stage + 1), "x": -3.03, "y": high - 2 + 0.22, "plate": true})


func _add_section(s: Dictionary, top: int, size: int) -> void:
	var from := int(s.top)
	var area := Rect2(-5.5, top + 0.5, 11, size - 1)
	for i in Slabs.span(from + 0.5, from + size - 0.51, 9999):
		var all := Rect2(-5.5, i * Slabs.ROWS - 0.5 - from + top, 11, Slabs.ROWS)
		pieces.append({"path": "res://art/%s/%%s%d.webp" % [s.art, i], "at": all.position, "size": all.size, "cut": all.intersection(area)})
	for p: Array in s.patches:
		var r := Rect2(p[1] - 5.0, p[2] + top, p[3], p[4])
		if p[3] == 11:
			r.position.x = -5.5
		pieces.append({"path": "res://art/%sbare/%%s%d.webp" % [s.art, int(p[0])], "at": r.position, "size": r.size, "cut": r})


func _joint(to: Array[Dictionary], edge: float, nr: int, high: int, cut: Rect2, english := false, y := INF) -> void:
	to.append({"path": "res://art/joint%d%s/%%s%d.webp" % [int(edge), "en" if english else "", nr], "at": Vector2(-5.5, minf(y, cut.position.y)), "size": Vector2(11, high), "cut": cut})


## Platz für die Nummer des Kontrollpunkts: in der Mitte oder neben der Hauptleitung. a, b: Stelle der Leitung oben und unten
static func _beside(a: int, b: int) -> float:
	var x := (a + b) * 0.25 + 4.0 - 5.0
	return 0.0 if absf(x) > 0.6 else 1.0 if x < 0 else -1.0


# ---------------------------------------------------------------- Anfang der Geschichte
## Weg des Signals vom Kern zum Start: [Level, erste Reihe, letzte Reihe]. Die Schnitte liegen dort, wo beide Platinen gleich
## aussehen und die Hauptleitung an derselben Stelle läuft. Vor Level 1 sitzt sein echter Kontrollpunkt dazwischen
## und dafür fehlt im Bausteinbuch ein Flicken: Lob in Level 12, Reihe 84
const TALE_PATCH := [[12, 1, 1.375, 83.375, 3.5, 1.25]]
const TALE := [[16, 0, 18], [10, 133, 143], [12, 70, 83, 0.12], [8, 48, 62], [5, 17, 31], [1, 89, 118]]

static func tale(levels: Array, tilt: bool) -> Stage:
	var o := Stage.new()
	var pool: Array = Endless.book().pool
	var joints: Array[Dictionary] = []
	var y := 0
	var ways := []
	for part: Array in TALE:
		var nr: int = part[0]
		var a: int = part[1]
		var b: int = part[2]
		var by := y - a                    # so weit rückt das Level
		o.rows.append_array(levels[nr - 1].rows.slice(a, b + 1))
		var gate: bool = "K" in levels[nr - 1].rows[a]
		var lift: float = part[3] if part.size() > 3 else 0.0       # Schnitt etwas höher, wo sonst eine Kante hineinragt
		var next: Array = TALE[mini(TALE.find(part) + 1, TALE.size() - 1)]
		var low: float = next[3] if next.size() > 3 and next != part else 0.0
		var area := Rect2(-5.5, y - 0.5 - lift, 11, b - a + 1 + lift - low)
		if gate:
			area = Rect2(-5.5, y + 0.5, 11, b - a)
			var over: Array = []
			var under: Array = []
			var up: Array = TALE[TALE.find(part) - 1]
			for s in pool:
				if s.art == "level%d" % nr and int(s.top) == a:
					over = s.over
				if s.art == "level%d" % up[0] and int(s.top) + s.rows.size() == up[2] + 1:
					under = s.under
			var j := int(under[1]) * 5 + int(over[1])
			o._joint(joints, under[0], j, 1, Rect2(-5.5, y - 0.5, 11, 0.5))
			o._joint(joints, over[0], j, 1, Rect2(-5.5, y, 11, 0.5), false, y - 0.5)
		for i in Slabs.span(a, b, 9999):
			var all := Rect2(-5.5, i * Slabs.ROWS - 0.5 + by, 11, Slabs.ROWS)
			var path := Slabs.path(0, i, tilt) if nr == 1 else "res://art/level%d/%%s%d.webp" % [nr, i]
			o.pieces.append({"path": path, "at": all.position, "size": all.size, "cut": all.intersection(area)})
		if nr != 1:                        # Aufdrucke verdecken
			for s in pool:
				if s.art != "level%d" % nr:
					continue
				for p: Array in s.patches:
					var r := Rect2(-5.5 if p[3] == 11 else p[1] - 5.0, p[2] + s.top + by, p[3], p[4])
					if r.intersects(area):
						var cut := r.intersection(area)
						joints.append({"path": "res://art/%sbare/%%s%d.webp" % [s.art, int(p[0])], "at": r.position, "size": r.size, "cut": cut})
		for p: Array in TALE_PATCH:
			if p[0] == nr:
				var r := Rect2(p[2] - 5.0, p[3] + by, p[4], p[5])
				joints.append({"path": "res://art/level%dbare/%%s%d.webp" % [nr, p[1]], "at": r.position, "size": r.size, "cut": r.intersection(area)})
		var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/level%d/plan.json" % nr))
		ways.push_front(_clip(plan.main, a + 0.5 if gate else a - 0.5, b + 0.5, by))
		for l: Dictionary in plan.lanes:
			if l.gun[1] >= a and l.gun[1] <= b:
				var m := l.duplicate()
				m.gun = [l.gun[0], l.gun[1] + by]
				for key in ["y", "y0", "y1"]:
					if m.has(key):
						m[key] += by
				o.plan.lanes.append(m)
		y += b - a + 1
	o.pieces.append_array(joints)
	for w: Array in ways:
		o.plan.main.append_array(w)
	return o


## Teil der Leitung zwischen zwei Reihen, von unten nach oben
static func _clip(way: Array, top: float, low: float, by: int) -> Array:
	var out := []
	for k in range(1, way.size()):
		var a := Vector2(way[k - 1][0], way[k - 1][1])
		var b := Vector2(way[k][0], way[k][1])
		if a.y < top or b.y > low:
			continue
		if a.y > low:
			a = a.lerp(b, (a.y - low) / (a.y - b.y))
		if b.y < top:
			b = a.lerp(b, (a.y - top) / (a.y - b.y))
		if not out:
			out.append([a.x, a.y + by])
		out.append([b.x, b.y + by])
	return out
