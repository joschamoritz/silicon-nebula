class_name Rules
extends RefCounted
## Spielregeln und Physik. Kennt weder Grafik noch Ton.
## x: Spalte (Mitte = 0), y: Zeile (nach unten positiv), h: Höhe über dem Boden.
## Bewusst einfache float-Werte (64 Bit) statt Vector2 (32 Bit): test/parity.gd vergleicht mit aufgezeichneten Läufen.

const DT := 1.0 / 120.0

const SPEED := 7.7           ## Tempo bei voller Neigung, am Boden wie im Sprung
const GLIDE := 5.1           ## so schnell folgt die Scheibe der Neigung, je Sekunde. Aus vollem Tempo gleitet sie noch 1,5 Felder aus
const FADE := 4.0            ## so schnell baut sich fremder Schub (Band, Spule, Kolben, Beschleuniger) auf und ab, je Sekunde
const GRAVITY := 16.0
const JUMP_UP := 8.8         ## Flugzeit 1,1 s; Richtung und Weite bestimmt allein die Neigung
const BOOST := 13.8          ## Zusatztempo auf dem Beschleuniger
const BELT_PUSH := 3.0       ## Bandtempo, nur am Boden
const RADIUS := 0.36
const BEAM := 0.1            ## halbe Dicke einer Schranke
const DISC := 0.48           ## sichtbarer Radius, gilt für den Überhang am Abgrund
const TIP := 0.75            ## ab diesem Anteil über dem Abgrund fällt die Scheibe
const SLIP := 3.2            ## Tempo, mit dem sie beim Fallen ganz von der Kante rutscht
const BULLET_SPEED := 5.5
const BULLET_EVERY := 1.8
const CAPSULES_PER_BALL := 20
const LIVES := 3

## Kolben: Hub in Feldern, Takt in Sekunden, ab Höhe P_OVER fliegt man darüber
const P_REACH := 3.0
const P_REST := 1.1
const P_WARN := 0.3
const P_PUSH := 0.4
const P_HOLD := 0.3
const P_BACK := 0.3
const P_OVER := 0.9

## Spule: Tempo am Kern, fällt gleichmäßig bis zur Reichweite auf 0; M_AIR = Anteil im Sprung
const M_FORCE := 6.5
const M_REACH := 3.6
const M_AIR := 0.7

## Platte: Sekunden von der ersten Berührung bis zum Wegbrechen, danach bis zur Rückkehr
const PLATE_HOLD := 0.7
const PLATE_GONE := 6.0

const SOLID := "#Tt][}{MW"
const PLATE := "xo"
const MAGNET := {"M": "green", "W": "pink"}
const PISTON := {"]": [1.0, 0.0], "[": [-1.0, 0.0], "}": [1.0, 0.5], "{": [-1.0, 0.5]}   # Richtung, Versatz im Takt
const BELT := {"<": [-1.0, 0.0], ">": [1.0, 0.0], "n": [0.0, -1.0], "v": [0.0, 1.0]}
const PAD := {"g": "green", "p": "pink"}
const GATE := {"G": "green", "P": "pink"}

## Gleichmäßig verteilte Punkte auf der Scheibe, für den Überhang
static var _spots: Array = _make_spots()

var rows: Array
var time := 0.0
var clock := 0.0
var state := "play"          ## play, falling, broken, won, over
var timer := 0.0
var over := 0.0              ## Anteil der Scheibe über dem Abgrund
var lives := LIVES
var got := 0
var capsules: Array[Dictionary] = []
var turrets: Array[Dictionary] = []
var pistons: Array[Dictionary] = []
var magnets: Array[Dictionary] = []
var plates: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var events: Array[Dictionary] = []
var exit_x := 0.0
var exit_y := 0.0
var field_x := 0.0
var field_y := 0.0

# Scheibe. charge: "" (keine), "green" oder "pink"
var x := 0.0
var y := 0.0
var h := 0.0
var vx := 0.0
var vy := 0.0
var vh := 0.0
var _sx := 0.0               # Anteil der Steuerung an vx und vy
var _sy := 0.0
var wx := 0.0                ## Anteil des fremden Schubs an vx und vy
var wy := 0.0
var _ox := 0.0               # Tempo im vorigen Schritt, nach allen Stößen
var _oy := 0.0
var charge := ""

var check_x := 0.0
var check_y := 0.0
var check_charge := ""

var _plate_at := {}          # Feldnummer → Platte
var _boosting := false
var _belt := ""
var _near := -1
var _last_gate := -1


func _init(level_rows: Array) -> void:
	rows = level_rows
	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			var ch := row[c]
			var px := float(c - 5)
			var py := float(r)
			if ch == "S":
				check_x = px
				check_y = py
			elif ch == "E":
				exit_x = px
				exit_y = py
			if PLATE.contains(ch):
				var p := {"x": px, "y": py, "state": "firm", "t": 0.0}
				plates.append(p)
				_plate_at[r * 11 + c] = p
			if ch == "c" or ch == "o":
				capsules.append({"x": px, "y": py, "taken": false})
			if PISTON.has(ch):
				pistons.append({"x": px, "y": py, "dir": PISTON[ch][0], "shift": PISTON[ch][1], "out": 0.0, "speed": 0.0, "phase": "rest", "part": 0.0})
			if MAGNET.has(ch):
				magnets.append({"x": px, "y": py, "color": MAGNET[ch]})
			if ch == "T" or ch == "t":
				turrets.append({"x": px, "y": py, "dir": 1.0 if ch == "T" else -1.0, "wait": 0.5 + fmod(turrets.size() * 0.6, BULLET_EVERY)})
	_place()


## Ein Schritt von dt Sekunden. tilt_x und tilt_y jeweils -1 bis 1.
func step(dt: float, tilt_x: float, tilt_y: float) -> void:
	if state == "won" or state == "over":
		return
	time += dt
	if state == "falling" or state == "broken":
		_step_lost(dt)
		return

	var air := h > 0.0
	var here := cell(x, y)
	var k := FADE * dt
	var boosting := not air and here == "^"
	if boosting:
		wy -= BOOST * k
		if not _boosting:
			_emit("boost")
	_boosting = boosting
	if not air:
		if BELT.has(here):
			wx += BELT[here][0] * BELT_PUSH * k
			wy += BELT[here][1] * BELT_PUSH * k
			if _belt != here:
				_emit("belt", {"dir": here})
			_belt = here
		else:
			_belt = ""
	_magnetism()
	wx += field_x * k
	wy += field_y * k
	_notice_magnet()
	var slow := exp(-k)
	wx *= slow
	wy *= slow
	_ox = vx
	_oy = vy
	var follow := 1.0 - exp(-GLIDE * dt)
	_sx += (tilt_x * SPEED - _sx) * follow
	_sy += (tilt_y * SPEED - _sy) * follow
	vx = _sx + wx
	vy = _sy + wy
	x += vx * dt
	y += vy * dt
	_push_pistons(dt)
	_collide()
	if _crushed():
		_die("crush")
		return

	if air or vh > 0.0:
		vh -= GRAVITY * dt
		h += vh * dt
		if h <= 0.0:
			h = 0.0
			vh = 0.0
			if overhang()[0] < TIP:
				_emit("land")

	_step_plates(dt)
	var now := cell(x, y)
	over = 0.0 if h > 0.0 else overhang()[0]
	if h <= 0.0:
		if over >= TIP:
			_die("fall")
			return
		if now == "J":
			vh = JUMP_UP
			h = 0.001
			_emit("jump")
		if PAD.has(now) and charge != PAD[now]:
			charge = PAD[now]
			_emit("charge", {"color": charge})
		if now == "K" and check_y > _round(y):
			check_x = _round(x)
			check_y = _round(y)
			check_charge = charge
			_emit("check")
	if GATE.has(now) and absf(y - _round(y)) < 0.3 and _last_gate != int(_round(y)):
		_last_gate = int(_round(y))
		_emit("gate", {"color": charge})

	_collect()
	if _shoot(dt):
		return
	if _dist(exit_x - x, exit_y - y) < 0.8:
		state = "won"
		_emit("won")


## Zeichen des Felds. Eine weggebrochene Platte ist Abgrund.
func cell(px: float, py: float) -> String:
	var r := int(_round(py))
	var c := int(_round(px)) + 5
	if r < 0 or r >= rows.size() or c < 0 or c > 10:
		return "#"
	var ch: String = rows[r][c]
	if PLATE.contains(ch) and _plate_at[r * 11 + c].state == "gone":
		return " "
	return ch


## [Anteil über dem Abgrund, Richtung x, Richtung y vom Boden weg]
func overhang() -> Array:
	var pit := 0
	var dx := 0.0
	var dy := 0.0
	for s in _spots:
		if cell(x + s[0], y + s[1]) == " ":
			pit += 1
		else:
			dx -= s[0]
			dy -= s[1]
	return [float(pit) / _spots.size(), dx, dy]


# ---- Verlust ----

func _place() -> void:
	x = check_x
	y = check_y
	h = 0.0
	vx = 0.0
	vy = 0.0
	vh = 0.0
	_sx = 0.0
	_sy = 0.0
	wx = 0.0
	wy = 0.0
	charge = check_charge
	state = "play"
	bullets.clear()
	clock = 0.0                  # Kolben beginnen nach jedem Verlust gleich, damit man den Takt lernt
	for p in pistons:
		_set_piston(p, 0.0)
	for p in plates:
		p.state = "firm"
		p.t = 0.0


func _die(how: String) -> void:
	if state != "play":
		return
	state = "falling" if how == "fall" else "broken"
	timer = 0.9
	over = 0.0
	lives -= 1
	_emit(how, {"x": x, "y": y})


func _step_lost(dt: float) -> void:
	_step_plates(dt)             # brechen weiter, sonst fiele man durch eine sichtbare Platte
	if state == "falling":
		vh -= GRAVITY * dt
		h += vh * dt
		x += vx * dt * 0.3
		y += vy * dt * 0.3
		var o := overhang()      # ganz über das Loch, nie durch den Boden
		var l := _dist(o[1], o[2])
		if o[0] < 1.0 and l > 0.0:
			x += (o[1] / l) * SLIP * dt
			y += (o[2] / l) * SLIP * dt
	timer -= dt
	if timer <= 0.0:
		if lives <= 0:
			state = "over"
			_emit("over")
		else:
			_place()
			_emit("respawn")


# ---- Bauteile ----

## firm → loose (berührt, zittert) → gone → firm. Es zählt nur das Feld unter der Mitte der Scheibe.
func _step_plates(dt: float) -> void:
	for p in plates:
		if p.state == "firm":
			continue
		p.t += dt
		if p.state == "loose" and p.t >= PLATE_HOLD:
			p.state = "gone"
			p.t = 0.0
			if absf(p.y - y) < 9.0:
				_emit("drop", {"x": p.x, "y": p.y})
		elif p.state == "gone" and p.t >= PLATE_GONE:
			p.state = "firm"
			p.t = 0.0
	if state != "play" or h > 0.0 or not PLATE.contains(cell(x, y)):
		return
	var here: Dictionary = _plate_at[int(_round(y)) * 11 + int(_round(x)) + 5]
	if here.state == "firm":
		here.state = "loose"
		here.t = 0.0
		_emit("crack", {"x": here.x, "y": here.y})


## Summe aller Spulen auf eine geladene Scheibe, als Tempo in field_x, field_y
func _magnetism() -> void:
	field_x = 0.0
	field_y = 0.0
	if charge == "":
		return
	for m in magnets:
		var dx: float = x - m.x
		var dy: float = y - m.y
		var d := _dist(dx, dy)
		if d >= M_REACH or d == 0.0:
			continue
		var k := M_FORCE * (1.0 - d / M_REACH) * (1.0 if m.color == charge else -1.0) * (M_AIR if h > 0.0 else 1.0) / d
		field_x += dx * k
		field_y += dy * k


## Meldung für Ton und Bild, sobald eine Spule die Scheibe erfasst
func _notice_magnet() -> void:
	var near := -1
	if charge != "":
		for i in magnets.size():
			if _dist(x - magnets[i].x, y - magnets[i].y) < M_REACH * 0.75:
				near = i
				break
	if near >= 0 and near != _near:
		var m := magnets[near]
		_emit("magnet", {"kind": "push" if m.color == charge else "pull", "x": m.x, "y": m.y})
	_near = near


## Stellung eines Kolbens zur Zeit t: out = ausgefahrene Länge, speed = Tempo des Kopfs
func _set_piston(p: Dictionary, t: float) -> void:
	var all := P_REST + P_WARN + P_PUSH + P_HOLD + P_BACK
	var s := fmod(t + p.shift * all, all)
	p.speed = 0.0
	p.out = 0.0
	if s < P_REST:
		p.phase = "rest"
		p.part = s / P_REST
		return
	s -= P_REST
	if s < P_WARN:
		p.phase = "warn"
		p.part = s / P_WARN
		return
	s -= P_WARN
	if s < P_PUSH:
		p.phase = "push"
		p.part = s / P_PUSH
		p.out = P_REACH * p.part
		p.speed = P_REACH / P_PUSH
		return
	s -= P_PUSH
	if s < P_HOLD:
		p.phase = "hold"
		p.part = s / P_HOLD
		p.out = P_REACH
		return
	s -= P_HOLD
	p.phase = "back"
	p.part = s / P_BACK
	p.out = P_REACH * (1.0 - p.part)


## Der Kopf schiebt die Scheibe mit seinem Tempo vor sich her. Von der Seite wirkt er wie eine Wand.
func _push_pistons(dt: float) -> void:
	const HALF := 0.46
	clock += dt
	for p in pistons:
		var was: String = p.phase
		_set_piston(p, clock)
		if p.phase != was and (p.phase == "warn" or p.phase == "push") and absf(p.y - y) < 7.0:
			_emit("piston", {"phase": p.phase, "x": p.x, "y": p.y})
		if p.out <= 0.0 or h >= P_OVER:
			continue
		var dir: float = p.dir
		var root: float = p.x + dir * 0.5
		var face: float = root + dir * p.out
		var nx := maxf(minf(root, face), minf(x, maxf(root, face)))
		var ny := maxf(p.y - HALF, minf(y, p.y + HALF))
		var dx := x - nx
		var dy := y - ny
		var d := _dist(dx, dy)
		if d >= RADIUS:
			continue
		var ux := 0.0
		var uy := 0.0
		if d == 0.0:
			var deep := (face - x) * dir       # so weit steckt die Mitte hinter der Stirnfläche
			if deep <= HALF - absf(y - p.y):
				ux = dir
				x = face + dir * RADIUS
			else:
				uy = signf(y - p.y) if y != p.y else 1.0
				y = p.y + uy * (HALF + RADIUS)
		else:
			ux = dx / d
			uy = dy / d
			x = nx + ux * RADIUS
			y = ny + uy * RADIUS
		var vn := vx * ux + vy * uy
		var push := maxf(0.0, p.speed * dir * ux)
		if vn < push:
			var more := push - vn
			var hit := _impact(ux, uy)
			vx += more * ux
			vy += more * uy
			if push > 0.0:
				wx += more * ux
				wy += more * uy
				if more > 2.0:
					_emit("shove", {"force": more})
			else:
				_halt(ux, uy)
				if hit > 2.0:
					_emit("bump", {"force": hit})


## Tempo, mit dem die Scheibe eben noch auf eine Fläche zufuhr. Wer schon anliegt, stößt nicht noch einmal an.
func _impact(ux: float, uy: float) -> float:
	return -(_ox * ux + _oy * uy)


## An einer Fläche endet alles Tempo, das in sie hineindrückt
func _halt(ux: float, uy: float) -> void:
	var n := wx * ux + wy * uy
	if n < 0.0:
		wx -= n * ux
		wy -= n * uy
	var m := _sx * ux + _sy * uy
	if m < 0.0:
		_sx -= m * ux
		_sy -= m * uy


## Zwischen Kopf und Wand ist weniger Platz, als die Scheibe breit ist
func _crushed() -> bool:
	if h >= P_OVER:
		return false
	for p in pistons:
		if p.phase == "push" and absf(y - p.y) < 0.46 \
				and (p.x + p.dir * (0.5 + p.out) - (x - p.dir * RADIUS)) * p.dir > 0.12 and (x - p.x) * p.dir > 0.0:
			return true
	return false


## Erst Flächen, dann Ecken: Sonst bliebe die Scheibe beim Entlanggleiten an den Fugen zwischen Wandfeldern hängen.
func _collide() -> void:
	_touch(false)
	_touch(true)


## Die Grenzen werden mit der gerade verschobenen Scheibe neu bestimmt, deshalb while statt for.
func _touch(corners: bool) -> void:
	var cy := int(_round(y)) - 1
	while cy <= int(_round(y)) + 1:
		var cx := int(_round(x)) - 1
		while cx <= int(_round(x)) + 1:
			_collide_cell(cx, cy, corners)
			cx += 1
		cy += 1


func _collide_cell(cx: int, cy: int, corners: bool) -> void:
	var ch := cell(cx, cy)
	var shut: bool = GATE.has(ch) and GATE[ch] != charge     # falsche Ladung: Der Strahl hält wie eine Wand
	if not shut and not SOLID.contains(ch):
		return
	var half := BEAM if shut else 0.5
	var nx := maxf(cx - 0.5, minf(x, cx + 0.5))
	var ny := maxf(cy - half, minf(y, cy + half))
	var dx := x - nx
	var dy := y - ny
	var d := _dist(dx, dy)
	if d >= RADIUS or d == 0.0 or (dx != 0.0 and dy != 0.0) != corners:
		return
	var ux := dx / d
	var uy := dy / d
	var vn := vx * ux + vy * uy
	x = nx + ux * RADIUS
	y = ny + uy * RADIUS
	if vn < 0.0:
		var hit := _impact(ux, uy)
		vx -= vn * ux
		vy -= vn * uy
		_halt(ux, uy)
		if hit > 2.0:
			_emit("deny" if shut else "bump", {"force": hit, "y": cy})


func _collect() -> void:
	for c in capsules:
		if c.taken or h >= 0.9 or _dist(c.x - x, c.y - y) >= 0.75:
			continue
		c.taken = true
		got += 1
		_emit("capsule", {"x": c.x, "y": c.y})
		if got % CAPSULES_PER_BALL == 0:
			lives += 1
			_emit("extra")


## Geschütze und Geschosse. Wahr, wenn die Scheibe getroffen wurde.
func _shoot(dt: float) -> bool:
	for t in turrets:
		t.wait -= dt
		if t.wait <= 0.0:
			t.wait += BULLET_EVERY
			bullets.append({"x": t.x + t.dir * 0.7, "y": t.y, "dir": t.dir})
			if absf(t.y - y) < 9.0:
				_emit("shot", {"far": absf(t.y - y) / 9.0})
	for i in range(bullets.size() - 1, -1, -1):
		var s := bullets[i]
		s.x += s.dir * BULLET_SPEED * dt
		if SOLID.contains(cell(s.x, s.y)):
			bullets.remove_at(i)
			continue
		if h < 0.7 and _dist(s.x - x, s.y - y) < RADIUS + 0.14:
			_die("shotdown")
			return true
	return false


# ---- Hilfen ----

func _emit(type: String, data := {}) -> void:
	data["type"] = type
	events.append(data)


static func _dist(dx: float, dy: float) -> float:
	return sqrt(dx * dx + dy * dy)


## Rundet wie Math.round in JavaScript: .5 immer nach oben. round() von Godot rundet -0.5 auf -1.
static func _round(v: float) -> float:
	return floorf(v + 0.5)


static func _make_spots() -> Array:
	var list := []
	for i in 120:
		var r := DISC * sqrt((i + 0.5) / 120.0)
		var a := i * 2.39996
		list.append([r * cos(a), r * sin(a)])
	return list
