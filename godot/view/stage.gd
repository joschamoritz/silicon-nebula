class_name Stage
extends RefCounted
## Setzt die Platine einer Etappe aus den Bildern der Level und der eigenen Bausteine zusammen.
## Jeder Abschnitt kommt aus seinem Bild, Aufdrucke darin sind mit Flicken verdeckt. An den Kontrollpunkten, am Start und am Ziel liegen schmale Übergänge.

const GOAL := 25               ## Nummern in art/joint*: 0 bis 24 Kontrollpunkte (Leitung oben mal 5 plus unten), dann 5 Ziele und 5 Starts
const START := 30

var pieces: Array[Dictionary] = []    ## path: Bild mit %s für die Art, at: linke obere Ecke auf der Platine, size: Größe des Bilds, cut: sichtbarer Teil. Alles in Feldern
var plan := {"main": [], "lanes": []}
var marks: Array[Dictionary] = []     ## Aufdruck: text, x, y, plate: Aussparung im Schild statt weißer Schrift


func _init(run: Endless) -> void:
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
