class_name Machines
extends RefCounted
## Bewegliche und geladene Bauteile: Ladefelder, Schranken, Geschütze, Bänder, Kolben, Spulen, Platten.
## Tempostrecke, Schieberätsel, Lüfter und Lötpunkte stehen in track.gd, latch.gd, air.gd und solder.gd.

const WALL := "#TtUV137982[]{}MW"
const PIT := " xo"
const TONE := {"green": Color("3dff6a"), "pink": Color("ff3d8b"), "hot": Color("9b78ff")}
const COIL_TONE := {"green": Color("55b57c"), "pink": Color("c9648f")}
const SHOT := Color("ff5a36")
const GREY := Color("6f7679")
const BELT := "<>nv"
const BELT_SHOWN := 1.5        ## sichtbares Tempo der Bänder in Feldern je Sekunde
const LINKS := 6

var gates: Array[Dictionary] = []
var pads: Array[Dictionary] = []
var coils: Array[Dictionary] = []
var _v: LevelView
var _g: Rules
var _press: Array[Dictionary] = []
var _squash := {}
var _wires: Array[Dictionary] = []
var _flying: Array[Dictionary] = []
var _hits: Array[Dictionary] = []
var _belt: Fields
var _wave := 0.0
var _wave_at := Vector2.ZERO
var _ride := 0.0
var _sheet: Fields
var _state: Image
var _state_map: ImageTexture
var _tiles: Array[Dictionary] = []
var _links: Array[Fields] = []
var _beams: Array[Fields] = []
var _struts: Array[Array] = []
var _aims: Array[float] = []   # sichtbarer Winkel der Läufe


func _init(view: LevelView, lanes: Array) -> void:
	_v = view
	_g = view.g
	_build_belt()
	_build_sheet()
	_build_banks()
	_build_coils()
	for y in _g.rows.size():
		var row: String = _g.rows[y]
		var a := -1
		var z := -1
		for c in row.length():
			if Rules.PAD.has(row[c]):
				pads.append({"x": c - 5.0, "y": float(y), "color": Rules.PAD[row[c]]})
				if row[c] == "h":
					_add_iron(pads[-1])
			if Rules.GATE.has(row[c]):
				a = c if a < 0 else a
				z = c if z < 0 or z == c - 1 else z
		if a >= 0:
			_add_gate(y, a - 5.5, z - 4.5, Rules.GATE[row[a]])
	for l in lanes:
		for t in _g.turrets:
			if t.x == l.gun[0] - 5.0 and t.y == l.gun[1]:
				_wires.append(_lane(l, t))
	for t in _g.turrets:
		_aims.append(atan2(-t.dy, t.dir))


func event(e: Dictionary) -> void:
	match e.type:
		"belt":
			_wave = 1.0
			_wave_at = Vector2(_g.x, _g.y)
		"gate":
			var k: Dictionary = gates[0]
			for c in gates:
				if absf(c.y - _g.y) < absf(k.y - _g.y):
					k = c
			k.hit = 1.0
			_v.flare(0.6, k.tone)
		"deny":
			for k in gates:
				if k.y == e.y:
					k.hit = 1.0
		"magnet":
			for k in coils:
				if k.x == e.x and k.y == e.y:
					k.hit = 1.0
		"crush":
			_squash = {"x": e.x, "y": e.y, "dir": 1.0, "late": null, "t": 0.0}
			for k in _press:
				if k.p.phase == "push" and absf(k.y - e.y) < k.n / 2.0 + 0.1 and (e.x - k.x) * k.dir > 0.0 and absf(e.x - k.x) < 4.5:
					_squash.dir = k.dir
					_squash.late = k.late
					break


## Zerdrückte Scheibe: [Mitte, Breite, Höhe], sonst leer
func squashed() -> Array:
	if not _squash:
		return []
	var f := minf(1.0, _squash.t / 0.09)
	var w := 1.0 - 0.62 * f if _squash.t < 0.16 else 0.0
	return [Vector2(_squash.x + _squash.dir * 0.31 * f, _squash.y), w, 1.0 + 0.18 * f]


func draw_frame(dt: float, pos: Vector2, quiet: bool) -> void:
	_draw_belt(dt, pos)
	_draw_pads()
	_draw_gates(dt)
	_draw_turrets(dt, quiet)
	_draw_press(dt)
	_draw_sheet(dt)
	_draw_coils(dt, pos)


func _near(y: float, more := 1.5) -> bool:
	return absf(y - _v.cam.y) < _v.tall + more


func _at(c: int, y: int) -> String:
	if y < 0 or y >= _g.rows.size() or c < 0 or c > 10:
		return "#"
	return _g.rows[y][c]


# ---- Ladefelder und Schranken ----

func _add_gate(y: int, x0: float, x1: float, color: String) -> void:
	var k := {"y": y, "x0": x0, "x1": x1, "tone": TONE[color], "hit": 0.0}
	gates.append(k)
	var f := Fields.make(_v, "beam", 60)
	f.position = Vector2((x0 + x1) / 2.0, y)
	f.add(Rect2(-(x1 - x0) / 2.0, -0.7, x1 - x0, 1.4))
	f.shader.set_shader_parameter("color", Vector3(k.tone.r, k.tone.g, k.tone.b))
	f.shader.set_shader_parameter("two", 1.0 if color == "pink" else 0.0)
	_beams.append(f)


func _draw_pads() -> void:
	for k in pads:
		if _near(k.y):
			if k.color == "hot":
				_draw_hot(k)
				continue
			_v.layers.pad.put(k.x, k.y, 1.0, 1.0)
			_v.layers["two" if k.color == "pink" else "one"].put(k.x, k.y, 1.0, 1.0, 0.0, TONE[k.color], _v.GLOW)


## Lötkolben auf dem ersten freien Nachbarfeld: rechts, links, darunter, darüber
func _add_iron(k: Dictionary) -> void:
	var to := Vector2i(0, 1)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if _at(int(k.x) + 5 + d.x, int(k.y) + d.y) == ".":
			to = d
			break
	k.iron = Vector2(k.x + to.x / 2.0, k.y + to.y / 2.0)
	k.far = to.x > 0 or to.y < 0
	k.lean = atan2(-to.y, to.x)


func _draw_hot(k: Dictionary) -> void:
	_v.layers.pad_hot.put(k.x, k.y, 1.0, 1.0)
	_v.layers["iron_far" if k.far else "iron"].put(k.iron.x, k.iron.y, 1.0, 2.0, k.lean + PI / 2.0)
	_v.layers.three.put(k.x, k.y, 1.0, 1.0, k.lean - PI / 2.0, TONE.hot, _v.GLOW * 1.1)
	var tip := 0.62 + (0.0 if Kit.calm else 0.05 * sin(_v.t * 3.0))
	_v.layers.iron_tip.put(k.x, k.y, tip, tip, 0.0, TONE.hot, 1.1)
	for j in [1, 2]:
		_v.layers.leap.put(k.x, k.y, 0.873, 0.873, k.lean - PI / 2.0 - j * TAU / 3.0, _v.ARC, _v.leap(j, k.x + k.y * 0.37))


func _draw_gates(dt: float) -> void:
	for i in gates.size():
		var k := gates[i]
		k.hit = maxf(0.0, k.hit - dt * 2.2)
		_beams[i].visible = _near(k.y)
		if _near(k.y):
			_beams[i].shader.set_shader_parameter("hit", k.hit * 0.3)
			_beams[i].shader.set_shader_parameter("t", _v.t)
			_v.layers.post.put(k.x0, k.y, 0.56, 0.56)
			_v.layers.post.put(k.x1, k.y, 0.56, 0.56)


# ---- Geschütze: laden sichtbar auf, kurz vor dem Schuss knistert es, die Bahn glimmt mit ----

## Schussbahn in Feldern: Mitte, Länge und Winkel
func _lane(l: Dictionary, gun: Dictionary) -> Dictionary:
	if l.has("dir"):
		return {"x": (l.x0 + l.x1) / 2.0, "y": (l.y0 + l.y1) / 2.0, "len": Vector2(l.x1 - l.x0, l.y1 - l.y0).length(), "turn": atan2(-l.dy, l.dir), "gun": gun, "dir": l.dir, "dy": l.dy}
	if l.get("up"):
		return {"x": l.x, "y": (l.y0 + l.y1) / 2.0, "len": l.y1 - l.y0, "turn": PI / 2.0, "gun": gun}
	return {"x": (l.x0 + l.x1) / 2.0 - 5.0, "y": l.y, "len": l.x1 - l.x0, "turn": 0.0, "gun": gun}


func _draw_turrets(dt: float, quiet: bool) -> void:
	var tick := int(_v.t * 18.0)
	for l in _wires:
		if _near(l.y, 1.5 + l.len / 2.0):
			var used: bool = not l.has("dir") or (l.gun.dir == l.dir and l.gun.dy == l.dy)
			_v.layers.lane.put(l.x, l.y, l.len, 0.46, l.turn, SHOT, 0.05 + (0.5 * pow(_load(l.gun), 2.0) if used else 0.0))
	for i in _g.turrets.size():
		var k := _g.turrets[i]
		if not _near(k.y):
			continue
		var warm := _load(k)
		var shot := clampf((k.wait - k.every + 0.16) / 0.16, 0.0, 1.0)
		# Drehende Geschütze schwenken sichtbar in die nächste Richtung
		var to := atan2(-k.dy, k.dir)
		_aims[i] = to if k.spin == 0 or Kit.calm else rotate_toward(_aims[i], to, dt * 5.0)
		var side := _aims[i]
		var at := Vector2(k.x, k.y)
		var way := Vector2(cos(side), -sin(side))
		var tip := at + way * 1.13
		var fork := at + way * (0.76 - shot * 0.05)
		var can := at + way * 0.12
		var spark := maxf(clampf((warm - 0.45) / 0.55, 0.0, 1.0), shot)
		_v.layers.prongs.put(fork.x, fork.y, 0.92, 0.80, side)
		_v.layers.can.put(can.x, can.y, 0.92, 0.92)
		var eye := 0.34 + warm * 0.62 + shot * 0.4
		_v.layers.eye.put(tip.x, tip.y, eye, eye, 0.0, SHOT, 0.28 + warm * 0.9 + shot)
		if spark > 0.0:
			_v.layers.arc.put(tip.x, tip.y, 0.28, 0.42, side + (PI if (tick + i) % 2 else 0.0), Color.WHITE, spark * (0.8 if Kit.calm else 0.55 + 0.45 * _hash(tick, i)))
	# Störimpuls: die Zacken wechseln. Wer an einem Chip endet, verpufft dort
	for s in _flying:
		if not _has(s) and (_blocked(s, 0.3, 0.3) or (s.dir != 0.0 and s.dy != 0.0 and (_blocked(s, 0.3, 0.0) or _blocked(s, 0.0, 0.3)))):
			_hits.append({"x": s.x - s.dir * 0.05, "y": s.y - s.dy * 0.05, "t": 0.0})
	_flying = _g.bullets.duplicate()
	for h in _hits:
		h.t += dt
	_hits = _hits.filter(func(h): return h.t < 0.2)
	for i in _g.bullets.size():
		var s := _g.bullets[i]
		if quiet or not _near(s.y):
			continue
		var long := 1.5 * clampf((Vector2(s.x - s.x0, s.y - s.y0).length() - 0.5) / 1.2, 0.3, 1.0)
		var lag := long * (0.27 if s.dir != 0.0 and s.dy != 0.0 else 0.38)
		_v.layers["surge%d" % ((tick + i) % 3)].put(s.x - s.dir * lag, s.y - s.dy * lag, long, 0.54, atan2(-s.dy, s.dir), Color.WHITE, 1.25)
	for h in _hits if not quiet else []:
		_v.layers.burst.put(h.x, h.y, 0.45 + h.t * 2.2, 0.45 + h.t * 2.2, h.y * 2.1, Color.WHITE, 1.0 - h.t / 0.2)


func _blocked(s: Dictionary, ahead: float, up: float) -> bool:
	return WALL.contains(_at(int(Rules._round(s.x + s.dir * ahead)) + 5, int(Rules._round(s.y + s.dy * up))))


func _has(shot: Dictionary) -> bool:
	for s in _g.bullets:
		if is_same(s, shot):
			return true
	return false


static func _load(gun: Dictionary) -> float:
	return clampf(1.0 - gun.wait / 0.7, 0.0, 1.0)


static func _hash(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)


# ---- Förderbänder: ein Rechteck je Feld, Laufrichtung und Ränder stecken in der Farbe ----

func _build_belt() -> void:
	for y in _g.rows.size():
		for c in 11:
			var ch := _at(c, y)
			if not BELT.contains(ch):
				continue
			if not _belt:
				_belt = Fields.make(_v, "belt", 5)
			var edges := 0
			for n in [_at(c - 1, y), _at(c + 1, y), _at(c, y - 1), _at(c, y + 1)]:
				edges = edges * 5 + (0 if n == ch else 4 if BELT.contains(n) else 2 if n == " " else 3 if WALL.contains(n) else 1)
			_belt.add(Rect2(c - 5.5, y - 0.5, 1, 1), Color(BELT.find(ch), edges, 0))


func _draw_belt(dt: float, pos: Vector2) -> void:
	if not _belt:
		return
	var on: bool = _g.h == 0.0 and _g.state == "play" and BELT.contains(_g.cell(pos.x, pos.y))
	_ride = lerpf(_ride, 1.0 if on else 0.0, 1.0 - exp(-14.0 * dt))
	_wave = 0.0 if Kit.calm else maxf(0.0, _wave - dt * 1.8)
	_v.common(_belt.shader)
	_belt.shader.set_shader_parameter("run", fmod(_v.t * 2.0 * BELT_SHOWN, 120.0))
	_belt.shader.set_shader_parameter("disc", Vector3(pos.x, pos.y, _ride))
	_belt.shader.set_shader_parameter("wave", Vector3(_wave_at.x, _wave_at.y, _wave))


# ---- Kolben: übereinanderliegende mit gleichem Zeichen bilden eine Bank mit einem Kopf ----

func _build_banks() -> void:
	for c in 11:
		var y := 0
		while y < _g.rows.size():
			var ch := _at(c, y)
			if not Rules.PISTON.has(ch):
				y += 1
				continue
			var n := 1
			while n < 4 and y + n < _g.rows.size() and _at(c, y + n) == ch:
				n += 1
			var dir: float = Rules.PISTON[ch][0]
			var reach := 0
			while reach < int(Rules.P_REACH) and not WALL.contains(_at(c + int(dir) * (reach + 1), y)):
				reach += 1
			for p in _g.pistons:
				if p.x == c - 5.0 and p.y == y:
					_press.append({"x": c - 5.0, "y": y + (n - 1) / 2.0, "n": n, "dir": dir, "len": float(reach), "late": "{}".contains(ch), "p": p})
			y += n


## Zwei graue Eckmarken zeigen die Reichweite. Angekündigt wird der Stoß nur durch das kurze Vorrücken.
func _draw_press(dt: float) -> void:
	var jam := 0.0
	if _squash:
		_squash.t += dt
		if _squash.t > 1.2 or (_g.state != "broken" and _g.state != "over"):
			_squash = {}
		else:
			jam = 1.0 - pow(1.0 - minf(1.0, _squash.t / 0.09), 2.0)
	for k in _press:
		if not _near(k.y, 3.0):
			continue
		var p: Dictionary = k.p
		var dir: float = k.dir
		var root: float = k.x + dir * 0.5
		var warn: bool = p.phase == "warn"
		var push: bool = p.phase == "push"
		var snap := 0.3 if push else 0.0
		if warn:
			var u := minf(1.0, p.part * 3.6)
			snap = 0.3 * (1.0 - pow(1.0 - u, 3.0)) + (0.0 if Kit.calm else 0.07 * sin(u * PI))
		var out := minf(k.len, maxf(p.out, snap) + (0.45 * jam if jam > 0.0 and push and k.late == _squash.late else 0.0))
		var half: float = k.n / 2.0 - 0.05
		var end: float = root + dir * (k.len - 0.04)
		var glint := 1.0 + 0.16 * (0.5 if Kit.calm else sin(minf(1.0, p.part * 1.3) * PI)) if warn else 1.0
		var card := out + 0.57
		_v.layers["coil%d" % k.n].put(k.x, k.y, dir, k.n)
		_v.layers["head%d" % k.n].put(root + dir * (out - 0.13), k.y, 0.5 * dir, k.n)
		_v.layers["tongue%d" % k.n].put(root + dir * (out - 0.15 - card / 2.0), k.y, card * dir, k.n, 0.0, Color.WHITE, glint, card / 3.6)
		for s in [-1.0, 1.0]:
			_v.layers.rail.put(end - dir * 0.13, k.y + s * half, 0.3, 0.04, 0.0, GREY)
			_v.layers.rail.put(end, k.y + s * (half - 0.13), 0.04, 0.3, 0.0, GREY)
	if _squash:
		var f := clampf((_squash.t - 0.08) / 0.75, 0.0, 1.0)
		var go := 0.12 if Kit.calm else 1.0 - pow(1.0 - f, 3.0)
		if f > 0.0 and f < 1.0:
			for i in 8:
				var a := (i + 0.5) / 8.0 * TAU
				var size := 0.95 * (1.0 - pow(f, 4.0))
				_v.layers.shard.put(_squash.x + _squash.dir * 0.2 + cos(a) * (0.16 + go * 0.55), _squash.y + sin(a) * (0.5 + go * 1.5), size, size, -a + go * (2.2 if i % 2 else -2.2))


# ---- Platten: ein Kupferblech, der Zustand je Feld steht in einem kleinen Bild ----

func _build_sheet() -> void:
	if not _g.plates:
		return
	_sheet = Fields.make(_v, "sheet", 13)
	_state = Image.create(11, _g.rows.size(), false, Image.FORMAT_RGBA8)
	for y in _g.rows.size():
		for c in 11:
			var ch := _at(c, y)
			_state.set_pixel(c, y, Color8(0 if ch == " " else 2 if PIT.contains(ch) else 1, 0, 0, 0))
	for p in _g.plates:
		_sheet.add(Rect2(p.x - 0.5, p.y - 0.5, 1, 1))
		_tiles.append({"p": p, "was": p.state, "pop": 0.0, "seed": 0, "code": -1})
	_state_map = ImageTexture.create_from_image(_state)
	_sheet.shader.set_shader_parameter("state", _state_map)
	_sheet.shader.set_shader_parameter("rows", float(_g.rows.size()))


## Reduzierte Bewegung, auch wenn sie erst in der Pause eingeschaltet wurde
func calm() -> void:
	if _sheet:
		_sheet.shader.set_shader_parameter("still", 1.0 if Kit.calm else 0.0)


func _draw_sheet(dt: float) -> void:
	if not _sheet:
		return
	_v.common(_sheet.shader)
	var changed := false
	for k in _tiles:
		var p: Dictionary = k.p
		if k.was == "gone" and p.state == "firm":
			k.pop = 1.0
		if k.was == "firm" and p.state != "firm":
			k.seed = randi_range(1, 255)
		k.was = p.state
		k.pop = maxf(0.0, k.pop - dt * 3.5)
		var kind := 2
		var part := 0.0
		if p.state == "loose":
			kind = 3
			part = p.t / _g.hold
		elif p.state == "gone":
			if p.t < 0.34:
				kind = 4
				part = p.t / 0.34
			elif p.t > Rules.PLATE_GONE - 0.9:
				kind = 5
				part = (p.t - Rules.PLATE_GONE + 0.9) / 0.9
			else:
				kind = 6
		var color := Color8(kind, roundi(clampf(part, 0.0, 1.0) * 255.0), roundi(k.pop * k.pop * 255.0), k.seed)
		var code := color.to_rgba32()
		if code != k.code:
			k.code = code
			_state.set_pixel(int(p.x) + 5, int(p.y), color)
			changed = true
	if changed:
		_state_map.update(_state)


# ---- Spulen: Die Reichweite bleibt unsichtbar, mit Ladung zeigen Feldlinien zwischen Spule und Scheibe den Zug ----

func _build_coils() -> void:
	for m in _g.magnets:
		coils.append({"x": m.x, "y": m.y, "color": m.color, "tone": COIL_TONE[m.color], "hit": 0.0, "on": 0.0, "link": 0.0, "push": 0.0})
		_add_struts(m)
	for i in LINKS if coils else 0:
		var f := Fields.make(_v, "link", 45)
		f.add(Rect2(-0.5, -0.5, 1, 1))
		f.hide()
		_links.append(f)


## Über dem Abgrund halten Holme die Spule an den Nachbarn fest, nie von Spule zu Spule. Liegt sie an der Wand, braucht sie keine
func _add_struts(m: Dictionary) -> void:
	var sides: Array[Array] = []
	var across := false
	if [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return _at(int(m.x) + 5 + d.x, int(m.y) + d.y) == "#"):
		return
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := 1
		while n < 5 and _at(int(m.x) + 5 + d.x * n, int(m.y) + d.y * n) == " ":
			n += 1
		if n > 1 and n < 5 and not "MW".contains(_at(int(m.x) + 5 + d.x * n, int(m.y) + d.y * n)):
			sides.append([d, n - 1])
			across = across or d.x != 0
	for s in sides:
		if s[0].x != 0 or not across:
			var mid: float = 0.5 + s[1] / 2.0
			_struts.append([m.x + s[0].x * mid, m.y + s[0].y * mid, s[1] + 0.12, PI / 2.0 if s[0].y != 0 else 0.0])


func _draw_coils(dt: float, pos: Vector2) -> void:
	for s in _struts:
		if _near(s[1], 3.0):
			_v.layers.strut.put(s[0], s[1], s[2], 0.42, s[3])
	var used := 0
	var ok := _g.state != "broken"
	for k in coils:
		var d := Vector2(pos.x - k.x, pos.y - k.y)
		var far := maxf(d.length(), 0.001)
		var live := _g.charge != "" and ok and far < Rules.M_REACH
		var pull := 1.0 - far / Rules.M_REACH if live else 0.0
		k.hit = maxf(0.0, k.hit - dt * 2.5)
		k.on = lerpf(k.on, 0.45 + 0.55 * pull if live else 0.0, 1.0 - exp(-12.0 * dt))
		if not _near(k.y, Rules.M_REACH + 0.5):
			continue
		_v.layers["choke2" if k.color == "pink" else "choke1"].put(k.x, k.y, 1.06, 1.06)
		var glow: float = 1.9 + k.hit * 0.5
		_v.layers.coil_glow.put(k.x, k.y, glow, glow, 0.0, k.tone, 0.05 + _v.charged * 0.04 + k.on * 0.24 + k.hit * 0.25)
		k.link = lerpf(k.link, 1.0 if live else 0.0, 1.0 - exp(-7.0 * dt))
		if live:
			k.push = 1.0 if k.color == _g.charge else 0.0
		var power: float = k.link * (0.45 + 0.55 * maxf(0.0, 1.0 - far / Rules.M_REACH)) * clampf((far - 0.98) / 0.3, 0.0, 1.0)
		if not ok or power < 0.02 or used >= LINKS:
			continue
		var f := _links[used]
		used += 1
		f.show()
		f.position = Vector2(k.x, k.y) + d / 2.0
		f.rotation = d.angle()
		f.scale = Vector2(far, 2.6)
		for u in [["len", far], ["push", k.push], ["power", power], ["t", _v.t], ["tone", Vector3(k.tone.r, k.tone.g, k.tone.b)]]:
			f.shader.set_shader_parameter(u[0], u[1])
	for i in range(used, _links.size()):
		_links[i].hide()
