class_name Track
extends RefCounted
## Tempostrecke: Leisten am Rand, Zungen an Anfang und Ende, Turbopfeile, Seitenzug und der Fahrtwind hinter der Scheibe.

const RIM := 4.34
const LANE := "=z*Z()"
const GOLD := Color("ffb02e")

var _v: LevelView
var _g: Rules
var _pen: Pen
var _art := {}
var _way: Array                ## Hauptleitung, damit kein Zeichen darauf liegt
var _in: Array[Dictionary] = []
var _out: Array[Dictionary] = []
var _rails := {}               ## Reihe -> Leisten
var _turbo: Array[Dictionary] = []
var _drag := {}                ## Reihe -> Pfeile des Seitenzugs
var _time := 0.0
var _wind := 0.0
var _last := 0.0
var _boosted := -9.0


static func needed(rows: Array) -> bool:
	return rows.any(func(r): return r.contains("=") or r.contains("*"))


func _init(view: LevelView, way: Array) -> void:
	_v = view
	_g = view.g
	_way = way
	_last = _g.y
	for n in ["anfang", "ende", "schiene", "kontakt", "spitze", "turbo", "zug"]:
		_art[n] = load("res://art/extra/bahn-%s.png" % n)
	_pen = Pen.make(view, 7, _draw)
	_build()


func _at(x: int, y: int) -> String:
	return "#" if y < 0 or y >= _g.rows.size() or x < -5 or x > 5 else _g.rows[y][x + 5]


func _full(x: float, y: float, w: float, h: float, kinds: String) -> bool:
	for j in range(floori(y - h), ceili(y + h) + 1):
		for i in range(floori(x - w), ceili(x + w) + 1):
			if not kinds.contains(_at(i, j)):
				return false
	return true


func _off_way(x: float, y: float) -> float:
	var best := 9.0
	var p := Vector2(x, y)
	for i in range(1, _way.size()):
		var a := Vector2(_way[i - 1][0] - 5.0, _way[i - 1][1])
		var b := Vector2(_way[i][0] - 5.0, _way[i][1])
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


func _build() -> void:
	for y in _g.rows.size():
		var row: String = _g.rows[y]
		var fast := row.contains("*") or row.contains("Z")
		if not fast and not row.contains("=") and not row.contains("z") and not row.contains("(") and not row.contains(")"):
			continue
		for x in range(-4, 5):
			if LANE.contains(_at(x, y)):
				if _at(x, y + 1) == ".":
					_in.append({"x": float(x), "y": y + 0.5, "t": 0.0})
				if _at(x, y - 1) == ".":
					_out.append({"x": float(x), "y": y - 0.5})
		var rails := []
		for s: int in [-1, 1]:
			var ch := _at(4 * s, y)
			if LANE.contains(ch):
				rails.append({"s": s, "fast": ch == "*" or ch == "Z", "pull": -1 if ch == "(" else 1 if ch == ")" else 0})
		if rails:
			_rails[y] = rails
		# Turbo beginnt: links und rechts ein Doppelpfeil im ersten freien Stück
		var before: String = _g.rows[y + 1] if y + 1 < _g.rows.size() else ""
		if fast and not before.contains("*") and not before.contains("Z") and not _gap(before):
			for x: float in [-2.5, 2.5]:
				var j := 1.6
				while j < 7.0:
					if _full(x, y - j, 1, 1, "*") and _off_way(x, y - j) > 1.15:
						_turbo.append({"x": x, "y": y - j, "t": 0.0})
						break
					j += 0.5
		# Seitenzug: alle drei Felder eine Reihe, zur Zugseite hin kräftiger
		if y % 3 == 0 and (row.contains("(") or row.contains(")")):
			var l := row.find("(")
			var r := row.find(")")
			var s := -1.0 if l >= 0 and (r < 0 or l < r) else 1.0
			var marks := []
			for x: float in [-3.0, -1.0, 1.0, 3.0]:
				if _full(x, y, 0.4, 0.4, "()") and _off_way(x, y) > 0.62:
					marks.append([x, s])
			_drag[y] = marks


## Drei Felder nebeneinander Sprungfeld oder Abgrund
static func _gap(row: String) -> bool:
	var n := 0
	for ch in row:
		n = n + 1 if ch == "J" or ch == " " else 0
		if n == 3:
			return true
	return false


func draw_frame(dt: float) -> void:
	_time += dt
	var y := _g.y
	for list in [_in, _turbo]:
		for k in list:
			var edge: float = k.y + (2.2 if list == _turbo else 0.0)
			if y < edge and _last >= edge:
				k.t = 0.001
			if k.t > 0.0:
				k.t = k.t + dt if k.t < 1.2 else 0.0
	# Klänge hängen an den Leisten, nicht am Tempo: Das fällt schon beim Streifen eines Lochrands kurz ab
	if _crossed(_in):
		_v.cues.append({"type": "antritt"})
	if _crossed(_out):
		_v.cues.append({"type": "auslauf"})
	var here := _at(int(Rules._round(_g.x)), int(Rules._round(y)))
	if here == "*" or here == "Z":
		if _time - _boosted > 1.5:
			_v.cues.append({"type": "turbo"})
		_boosted = _time
	_last = y
	_wind = lerpf(_wind, _g.rushing, 1.0 - exp(-5.0 * dt))
	_pen.refresh()


func _crossed(list: Array[Dictionary]) -> bool:
	for k in list:
		if _g.y < k.y and _last >= k.y and _last - k.y < 1.0:
			return true
	return false


func _draw() -> void:
	var y0 := maxi(0, floori(_v.cam.y - _v.tall - 1.5))
	var y1 := mini(_g.rows.size() - 1, ceili(_v.cam.y + _v.tall + 1.5))
	for y in range(y0, y1 + 1):
		for k in _drag.get(y, []):
			_pen.img(_art.zug, k[0], y, 1.0, PI if k[1] < 0 else 0.0, Color(1, 1, 1, 0.55 + 0.4 * (k[0] * k[1] + 3.0) / 6.0))
	for y in range(y0, y1 + 1):
		for r in _rails.get(y, []):
			_draw_rail(r, y)
	for k in _in:
		if k.y > y0 and k.y < y1:
			_pen.img(_art.anfang, k.x, k.y)
			if k.t > 0.0:              # Beim Überfahren leuchten die Zungen von der Scheibe aus auf
				_tongues(k.x, k.y - 0.1, clampf((k.t - absf(k.x - _g.x) * 0.03) / 0.08, 0, 1) * clampf(1.0 - (k.t - 0.25) / 0.6, 0, 1))
	for k in _out:
		if k.y > y0 and k.y < y1:
			_pen.img(_art.ende, k.x, k.y)
	for k in _turbo:
		if k.y > y0 and k.y < y1:
			_pen.img(_art.turbo, k.x, k.y, 1.0, 0.0, Color(1, 1, 1, 0.92))
			if k.t > 0.0:
				_pen.img(_art.turbo, k.x, k.y, 1.0, 0.0, Color(2.2, 1.9, 1.2, 0.55 * clampf(k.t / 0.12, 0, 1) * clampf(1.0 - (k.t - 0.3) / 0.6, 0, 1)))
	_draw_wind()


func _draw_rail(r: Dictionary, y: int) -> void:
	var x: float = r.s * RIM
	_pen.img(_art.schiene, x, y)
	var toward: bool = r.pull != 0 and r.pull == r.s
	var a := Vector2(x, y - 0.5)
	var b := Vector2(x, y + 0.5)
	if r.fast or toward:
		_pen.line([a, b], Color(GOLD, 0.16), 0.2)
		_pen.line([a, b], GOLD if r.fast else Color("c98a24"), 0.07 if r.fast else 0.045)
	if r.fast:
		if y % 3 == 0:
			_pen.img(_art.spitze, x, y)
	elif toward:
		if y % 3 == 0:
			_pen.img(_art.spitze, x, y, 1.0, r.s * PI / 2.0)
	elif y % 4 == 0:
		_pen.img(_art.kontakt, x, y)
	if Kit.calm:
		return
	# Bit in der Schiene: läuft der Scheibe voraus, alle 14 Felder eines
	var u := fposmod(y + _time * (18.0 if r.fast else 14.0), 14.0)
	var glow := 0.85 * (1.0 - absf(u - 0.8) / 1.4) if u < 2.1 else 0.0
	if glow > 0.02:
		_pen.line([a, b], Color(Color("ffe2a0"), glow), 0.05)


func _tongues(x: float, y: float, a: float) -> void:
	if a <= 0.0:
		return
	for u: float in [-0.25, 0.25]:
		_pen.glow(x + u, y, 0.3, Color(GOLD, 0.6 * a))
		_pen.area([Vector2(x + u - 0.07, y + 0.17), Vector2(x + u - 0.07, y - 0.12), Vector2(x + u, y - 0.17), Vector2(x + u + 0.07, y - 0.12), Vector2(x + u + 0.07, y + 0.17)], Color(Color("ffcf73"), 0.9 * a))


## Fahrtwind: zwei Fäden hinter der Scheibe, im Turbo länger und mit einem zweiten Paar in Bernstein
func _draw_wind() -> void:
	if _wind <= 0.5 or Kit.calm:
		return
	var at := Vector2(_g.x, _g.y)
	var turn := atan2(_g.vx, -_g.vy)
	var long := 0.35 + _wind * 0.10 + maxf(0.0, _wind - 10.0) * 0.18
	var fast := clampf((_wind - 10.0) / 4.0, 0, 1)
	for z: float in [-1.0, 1.0]:
		_pen.fade(at + Vector2(z * 0.4, 0.225).rotated(turn), at + Vector2(z * 0.4, 0.225 + long).rotated(turn), Color(Color("e9ebe8"), 0.42 * clampf(_wind / 10.0, 0, 1)), 0.045)
		if fast > 0.02:
			_pen.fade(at + Vector2(z * 0.225, 0.425).rotated(turn), at + Vector2(z * 0.225, 0.425 + long * 0.9).rotated(turn), Color(GOLD, 0.7 * fast), 0.05)
