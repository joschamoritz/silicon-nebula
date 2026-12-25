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
const RUSH := 10.0           ## Tempo auf der Tempostrecke. Dort lenkt man nur seitlich
const TURBO := 14.0          ## Tempo auf ihrem Turbostück
const DRIFT_PUSH := 4.0      ## Seitenzug der Tempostrecke
const BELT_PUSH := 3.0       ## Bandtempo, nur am Boden
const RADIUS := 0.36
const BEAM := 0.1            ## halbe Dicke einer Schranke
const DISC := 0.48           ## sichtbarer Radius, gilt für den Überhang am Abgrund
const TIP := 0.75            ## ab diesem Anteil über dem Abgrund fällt die Scheibe, ohne Hilfe
const SLIP := 3.2            ## Tempo, mit dem sie beim Fallen ganz von der Kante rutscht
const BULLET_SPEED := 5.5
const BULLET_EVERY := 1.8
const ALONG_SPEED := 4.0     ## Schüsse nach oben und unten: langsamer und seltener, weil man ihnen im Schacht entgegenläuft
const ALONG_EVERY := 2.6
const SLANT_SPEED := 4.8     ## schräge Schüsse, Tempo entlang der Flugbahn
const SLANT_EVERY := 2.2
const TURN_EVERY := 1.6      ## drehendes Geschütz: Takt, und wie lange es nach dem Schuss noch stehen bleibt
const TURN_WAIT := 0.25
const SHIELD := 1.0          ## Sekunden Schutz, nachdem die Sicherung einen Treffer abgefangen hat
const SOLDER := 1.5          ## Sekunden, bis ein Lötpunkt geschmolzen ist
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
const PLATE_HOLD := 0.85
const PLATE_GONE := 3.5

## Schiebeteil: Schiebetempo, Auslauf je Sekunde, ab welchem Winkel (Kosinus) die Scheibe es neu und schon geführt mitnimmt,
## Zug der Scheibe dahinter, wievielmal kürzer sie beim Schieben gleitet, Fang und Zug des Sockels
const B_RADIUS := 0.42
const B_SPEED := 5.0
const B_SLIDE := 8.0
const B_GRIP := 0.45
const B_GRIP_HELD := 0.35
const B_ALIGN := 8.0
const B_DRAG := 2.0
const B_SNAP := 0.6
const B_PULL := 2.0
const B_BACK := 1.0          ## Sekunden bis zur Rückkehr nach einem Sturz
const B_RECALL := B_BACK - 0.4   ## beim Zurückholen geht es schneller
## Haftende Batterie: Anteil am Tempo der Scheibe, Abstand zum Anheften, Abstand bis sie nach dem Abreißen wieder haftet,
## Sekunden bis zum Abreißen, Fang des Sockels
const B_TOW := 0.7
const B_NEAR := 0.06
const B_FAR := 0.3
const B_TEAR := 0.45
const B_DOCK := 1.0
const B_UNLOCK := 1.4        ## Sekunden vom Einrasten bis zum offenen Riegel

## Lüfterrad: Tempo an der Nabe, fällt bis zur Reichweite auf 0, bläst und ruht im Wechsel (Sekunden)
const F_FORCE := 9.0
const F_REACH := 4.5
const F_AIR := 0.7
const F_ON := 1.5
const F_OFF := 1.1
const F_RAMP := 0.2

## Funkenlüfter: schleudert alle R_EVERY Sekunden Funken in alle Richtungen, sie fliegen R_LIFE Sekunden und werden dabei langsamer.
## R_SPREAD = Streuung beim Abflug in Sekunden, R_THICK = Radius eines Funkens, ab Höhe R_OVER fliegt man darüber
const R_EVERY := 1.9
const R_SPARKS := 10
const R_SPREAD := 0.34
const R_LIFE := 0.8
const R_FROM := 0.5
const R_REACH := 3.4
const R_THICK := 0.08
const R_OVER := 0.7

## Unsichtbare Hilfe je Stufe: Schüsse langsamer, Pausen länger (Anteil), Platten halten länger (Sekunden), mehr Überhang bis zum Sturz.
## H_BACK = Kontrollpunkte ohne Verlust, nach denen es eine Stufe zurückgeht
const H_MOST := 3
## Schwierigkeit: entspannt gilt immer die volle Hilfe, normal steigt sie mit den Verlusten, anspruchsvoll gibt es keine
const RELAXED := 0
const NORMAL := 1
const HARD := 2
const H_SLOW := 0.1
const H_PAUSE := 0.1
const H_HOLD := 0.1
const H_TIP := 0.05
const H_BACK := 2

## Freistehende Wände: ab Höhe WALL_OVER fliegt man darüber, wer darauf landet, rutscht mit Tempo WALL_SLIP herunter
const WALL_OVER := 0.9
const WALL_SLIP := 5.0
const WAYS := [[0, -1], [1, 0], [0, 1], [-1, 0]]

const SOLID := "#Tt][}{MWDFfXRQUVL137982"
## Schräge Geschütze wie auf dem Ziffernblock. Drehende: 8 beginnt oben und dreht rechtsherum, 2 beginnt unten und dreht linksherum
const SLANT := {"7": [-1.0, -1.0], "9": [1.0, -1.0], "1": [-1.0, 1.0], "3": [1.0, 1.0]}
const TURN := {"8": [0, 1], "2": [4, -1]}
const FACES := [[0.0, -1.0], [1.0, -1.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0], [-1.0, 1.0], [-1.0, 0.0], [-1.0, -1.0]]
const TRACK := "=z*Z()"
const DRIFT := {"(": -1.0, ")": 1.0}
const PLATE := "xo"
const MAGNET := {"M": "green", "W": "pink"}
const PISTON := {"]": [1.0, 0.0], "[": [-1.0, 0.0], "}": [1.0, 0.5], "{": [-1.0, 0.5]}   # Richtung, Versatz im Takt
const BELT := {"<": [-1.0, 0.0], ">": [1.0, 0.0], "n": [0.0, -1.0], "v": [0.0, 1.0]}
const PAD := {"g": "green", "p": "pink", "h": "hot"}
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
var parts: Array[Dictionary] = []      ## lose Bauteile: loose, set (im Sockel) oder lost
var tow := {}                          ## die Batterie, die gerade an der Scheibe haftet
var _lean_x := 0.0
var _lean_y := 0.0
var sockets: Array[Dictionary] = []
var latches: Array[Dictionary] = []    ## Riegel, left = Sekunden bis zum Öffnen
var solders: Array[Dictionary] = []    ## Lötpunkte, left = Sekunden bis zum Schmelzen
var fans: Array[Dictionary] = []
var rotors: Array[Dictionary] = []
var bullets: Array[Dictionary] = []
var shield := false
var safe := 0.0              ## Sekunden Schutz nach einem abgefangenen Treffer
var fair := false             ## Endlosrunde: keine Hilfe, keine Scheibe für Zellen, ungesicherte Zellen kommen nach einem Verlust zurück
var help := 0                ## Hilfestufe, wirkt beim nächsten Einsetzen
var grade := NORMAL          ## gewählte Schwierigkeit, wirkt beim nächsten Einsetzen
var praise: Array[Dictionary] = []     ## Stellen, deren Bewältigung gelobt wird
var rushing := 0.0           ## Tempo der Strecke, auf der die Scheibe gerade treibt
var pushing := false
var events: Array[Dictionary] = []
var exit_x := 0.0
var exit_y := 0.0
var field_x := 0.0
var field_y := 0.0

# Scheibe. charge: "" (keine), "green", "pink" oder "hot"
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
var check_shield := false

var tip := TIP               ## Überhang bis zum Sturz, mit der Hilfestufe
var hold := PLATE_HOLD
var pause := 1.0             ## Länge der Pausen, mit der Hilfestufe
var _slow := 1.0
var _calm := 0               # Kontrollpunkte ohne Verlust
var _clean := true           # kein Verlust seit dem letzten Kontrollpunkt
var _kept := []              # Zellen, die beim letzten Kontrollpunkt schon geholt waren
var _on := ""
var _zap := false
var _grid: Array[String] = []   # Zeichen je Feld im jetzigen Zustand: offene Riegel sind Boden, weggebrochene Platten Abgrund
var _plate_at := {}          # Feldnummer → Platte
var _solder_at := {}
var _low := PackedByteArray()   # 1 = Feld einer freistehenden Wand
var _perched := false
var _boosting := false
var _belt := ""
var _near := -1
var _last_gate := -1


## level_help: Hilfestufe zu Beginn. level_praise: gelobte Stellen als [Reihe, Wort, Spalte der Hauptleitung]
func _init(level_rows: Array, level_help := 0, level_praise := [], level_grade := NORMAL) -> void:
	rows = level_rows
	grade = level_grade
	help = level_help
	for p in level_praise:
		praise.append({"y": float(p[0]), "x": float(p[2]), "word": p[1], "done": false})
	for r in rows.size():
		var row: String = rows[r]
		for c in row.length():
			var ch := row[c]
			var px := float(c - 5)
			var py := float(r)
			_grid.append(ch)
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
			if "cozZ".contains(ch):
				capsules.append({"x": px, "y": py, "taken": false})
			if PISTON.has(ch):
				pistons.append({"x": px, "y": py, "dir": PISTON[ch][0], "shift": PISTON[ch][1], "out": 0.0, "speed": 0.0, "phase": "rest", "part": 0.0})
			if ch == "R" or ch == "Q":
				rotors.append({"x": px, "y": py, "dir": 1.0 if ch == "R" else -1.0})
			if ch == "F" or ch == "f":
				fans.append({"x": px, "y": py, "shift": 0.5 if ch == "f" else 0.0, "power": 0.0})
			if ch == "b":
				parts.append({"x": px, "y": py, "home_x": px, "home_y": py, "to_x": px, "to_y": py, "state": "loose", "t": 0.0, "vx": 0.0, "vy": 0.0, "held": 0.0, "free": false, "tear": 0.0})
			if ch == "u":
				sockets.append({"x": px, "y": py, "full": false})
			if ch == "D" and (not latches or latches[-1].y != py):
				latches.append({"y": py, "open": false, "left": 0.0})
			if ch == "L":                  # nebeneinander liegende Lötpunkte schmelzen zusammen
				if c > 0 and row[c - 1] == "L":
					solders[-1].x1 = px
				else:
					solders.append({"y": py, "x0": px, "x1": px, "open": false, "left": 0.0})
				_solder_at[r * 11 + c] = solders[-1]
			if MAGNET.has(ch):
				magnets.append({"x": px, "y": py, "color": MAGNET[ch]})
			# dir und dy: Schussrichtung quer und längs
			if ch == "U" or ch == "V":
				_add_turret(px, py, 0.0, 1.0 if ch == "V" else -1.0, ALONG_EVERY, BULLET_EVERY)
			if ch == "T" or ch == "t":
				_add_turret(px, py, 1.0 if ch == "T" else -1.0, 0.0, BULLET_EVERY, BULLET_EVERY)
			if SLANT.has(ch):
				_add_turret(px, py, SLANT[ch][0], SLANT[ch][1], SLANT_EVERY, SLANT_EVERY)
			if TURN.has(ch):
				_add_turret(px, py, 0.0, 0.0, TURN_EVERY, TURN_EVERY)
				turrets[-1].first = TURN[ch][0]
				turrets[-1].spin = TURN[ch][1]
	_find_low()
	_place()


## Die Geschütze eines Levels schießen zeitversetzt
func _add_turret(px: float, py: float, dir: float, dy: float, base: float, spread: float) -> void:
	var start := 0.5 + fmod(turrets.size() * 0.6, spread)
	turrets.append({"x": px, "y": py, "dir": dir, "dy": dy, "base": base, "every": base, "start": start, "wait": start, "first": 0, "spin": 0, "face": 0, "fired": false})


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
	if not air and here != "J" and here != "H":     # Sprungfeld und Sicherung gehören zur Strecke, auf der sie liegen
		var speed := 0.0 if not TRACK.contains(here) else TURBO if here == "*" or here == "Z" else RUSH
		if speed > rushing:
			_emit("rush", {"turbo": speed > RUSH})
		rushing = speed
		if DRIFT.has(here):
			wx += DRIFT[here] * DRIFT_PUSH * k
	wy -= rushing * k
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
	if fans:
		var w := _wind()
		wx += w[0] * k
		wy += w[1] * k
	_notice_magnet()
	var slow := exp(-k)
	wx *= slow
	wy *= slow
	_ox = vx
	_oy = vy
	var follow := 1.0 - exp(-GLIDE * (B_DRAG if pushing or tow else 1.0) * dt)
	var pace := SPEED * (B_TOW if tow else 1.0)
	_lean_x = tilt_x
	_lean_y = tilt_y
	_sx += (tilt_x * pace - _sx) * follow
	_sy += ((0.0 if rushing > 0.0 else tilt_y * pace) - _sy) * follow
	vx = _sx + wx
	vy = _sy + wy
	x += vx * dt
	y += vy * dt
	_push_pistons(dt)
	if parts or latches:
		_step_parts(dt)
	for l in solders:
		if l.left > 0.0:
			l.left -= dt
			if l.left <= 0.0:
				l.left = 0.0
				l.open = true
				for c in range(int(l.x0), int(l.x1) + 1):
					_grid[int(l.y) * 11 + c + 5] = "."
	safe = maxf(0.0, safe - dt)
	_zap = false
	_collide()
	if (_zap or _burnt()) and not _saved():
		_die("shotdown")
		return
	if _crushed() and not _saved():
		_die("crush")
		return

	if air or vh > 0.0:
		var high := h >= WALL_OVER
		vh -= GRAVITY * dt
		h += vh * dt
		var off: Variant = _perch() if high and h < WALL_OVER else null
		if off:                      # auf der Wand gelandet: oben bleiben und herunterrutschen
			h = WALL_OVER
			vh = 0.0
			_sx = off[0] * WALL_SLIP
			_sy = off[1] * WALL_SLIP
			wx = 0.0
			wy = 0.0
			if not _perched:
				_emit("bump", {"force": 4.0})
		_perched = off != null
		if h <= 0.0:
			h = 0.0
			vh = 0.0
			if overhang()[0] < tip:
				_emit("land")

	_step_plates(dt)
	var now := cell(x, y)
	over = 0.0 if h > 0.0 else overhang()[0]
	if h <= 0.0:
		if over >= tip:
			_die("fall")
			return
		for p in praise:         # nur ohne Verlust seit dem letzten Kontrollpunkt, jede Stelle einmal
			if not p.done and y < p.y and y > p.y - 3.0 and absf(x - p.x) < 2.0 and _passed(p.y):
				p.done = true
				if _clean:
					_emit("praise", {"y": p.y, "word": p.word})
		if now == "J":
			vh = JUMP_UP
			h = 0.001
			_emit("jump")
		if PAD.has(now) and charge != PAD[now]:
			charge = PAD[now]
			_emit("charge", {"color": charge})
		if now == "H" and not shield:
			shield = true
			_emit("shield")
		if now == "r" and _on != "r":
			_recall()
		_on = now
		if now == "K" and check_y > _round(y):
			check_x = _round(x)
			check_y = _round(y)
			check_charge = charge
			check_shield = shield
			_clean = true
			_kept = capsules.filter(func(c): return c.taken)
			_calm += 1
			if _calm >= H_BACK:
				_calm = 0
				help = maxi(0, help - 1)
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


## Zeichen des Felds. Eine weggebrochene Platte ist Abgrund, ein offener Riegel Boden.
func cell(px: float, py: float) -> String:
	var r := int(floorf(py + 0.5))
	var c := int(floorf(px + 0.5)) + 5
	if r < 0 or r >= rows.size() or c < 0 or c > 10:
		return "#"
	return _grid[r * 11 + c]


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

## Hilfestufe anwenden. Nur beim Einsetzen der Scheibe, damit der Takt nie mitten in der Bewegung wechselt
func _ease() -> void:
	var much := 0 if fair or grade == HARD else H_MOST if grade == RELAXED else help
	_slow = 1.0 - H_SLOW * much
	pause = 1.0 + H_PAUSE * much
	hold = PLATE_HOLD + H_HOLD * much
	tip = TIP + H_TIP * much
	for t in turrets:
		t.every = t.base * pause


func _aim(t: Dictionary, face: int) -> void:
	t.face = posmod(face, 8)
	t.dir = FACES[t.face][0]
	t.dy = FACES[t.face][1]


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
	shield = check_shield
	safe = 0.0
	rushing = 0.0
	_ease()
	clock = 0.0                  # Kolben beginnen nach jedem Verlust gleich, damit man den Takt lernt
	for p in pistons:
		_set_piston(p, 0.0)
	for t in turrets:            # auch die Drehung beginnt gleich
		if t.spin:
			t.wait = t.start
			t.fired = false
			_aim(t, t.first)
	for p in plates:
		_set_plate(p, "firm")
	tow = {}
	for p in parts:              # Gelöstes bleibt gelöst
		if p.state != "set":
			_bring_home(p)


func _die(how: String) -> void:
	if state != "play":
		return
	state = "falling" if how == "fall" else "broken"
	timer = 0.9
	over = 0.0
	lives -= 1
	help = 0 if fair else mini(H_MOST, help + 1)     # wirkt erst beim nächsten Einsetzen
	_calm = 0
	_clean = false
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
			if fair:
				for c in capsules:
					c.taken = _kept.has(c)
				got = _kept.size()
			_emit("respawn")


# ---- Schild und Lötpunkte ----

## Der Schild fängt einen Treffer ab und ist dann verbraucht. Danach bleibt kurz Zeit, um wegzukommen
func _saved() -> bool:
	if safe > 0.0:
		return true
	if not shield:
		return false
	shield = false
	safe = SHIELD
	_emit("shieldout", {"x": x, "y": y})
	return true


func _melt(l: Dictionary) -> void:
	if l.left > 0.0:
		return
	l.left = SOLDER
	charge = ""
	if check_charge == "hot":    # auch nach einem Verlust nur einmal
		check_charge = ""
	_emit("melt", {"x": (l.x0 + l.x1) / 2.0, "y": l.y})


# ---- Schieberätsel ----

## Nächster Riegel oberhalb einer Reihe: Er gehört zu allen Sockeln und Bauteilen darunter. -1: keiner
func _latch_of(row: float) -> int:
	var found := -1
	for i in latches.size():
		if latches[i].y < row:
			found = i
	return found


func _bring_home(p: Dictionary) -> void:
	p.x = p.home_x
	p.y = p.home_y
	p.state = "loose"
	p.t = 0.0
	p.vx = 0.0
	p.vy = 0.0
	p.free = false
	p.tear = 0.0


## Wände, Schranken, geschlossene Riegel und andere Bauteile halten ein Bauteil auf
func _fits(p: Dictionary, px: float, py: float) -> bool:
	const R := B_RADIUS - 0.01
	for cy in range(int(_round(py)) - 1, int(_round(py)) + 2):
		for cx in range(int(_round(px)) - 1, int(_round(px)) + 2):
			var ch := cell(cx, cy)
			if not SOLID.contains(ch) and not GATE.has(ch):
				continue
			if _dist(px - maxf(cx - 0.5, minf(px, cx + 0.5)), py - maxf(cy - 0.5, minf(py, cy + 0.5))) < R:
				return false
	for q in parts:
		if not is_same(q, p) and q.state == "loose" and _dist(q.x - px, q.y - py) < 2.0 * R:
			return false
	return true


## Nimmt der Scheibe Tempo, erst dem fremden Schub, dann der Steuerung, nie über den Stillstand hinaus
func _brake_x(by: float) -> void:
	var side := signf(by)
	var cut := minf(absf(by), maxf(0.0, wx * side))
	wx -= side * cut
	vx -= side * cut
	by -= side * cut
	cut = minf(absf(by), maxf(0.0, _sx * side))
	_sx -= side * cut
	vx -= side * cut


func _brake_y(by: float) -> void:
	var side := signf(by)
	var cut := minf(absf(by), maxf(0.0, wy * side))
	wy -= side * cut
	vy -= side * cut
	by -= side * cut
	cut = minf(absf(by), maxf(0.0, _sy * side))
	_sy -= side * cut
	vy -= side * cut


static func _push_out(p: Dictionary, ox: float, oy: float, least: float) -> void:
	var dx: float = p.x - ox
	var dy: float = p.y - oy
	var d := _dist(dx, dy)
	if d >= least or d == 0.0:
		return
	var ux := dx / d
	var uy := dy / d
	var vn: float = p.vx * ux + p.vy * uy
	p.x = ox + ux * least
	p.y = oy + uy * least
	if vn < 0.0:
		p.vx -= vn * ux
		p.vy -= vn * uy


## Schiebt ein Teil aus Wänden, Ecken und anderen Teilen heraus und nimmt ihm das Tempo dorthin
func _hold_part(p: Dictionary) -> void:
	for q in parts:
		if not is_same(q, p) and q.state == "loose":
			_push_out(p, q.x, q.y, 2.0 * B_RADIUS)
	for corners in [false, true]:            # erst Flächen, dann Ecken, wie bei der Scheibe
		var cy := int(_round(p.y)) - 1
		while cy <= int(_round(p.y)) + 1:
			var cx := int(_round(p.x)) - 1
			while cx <= int(_round(p.x)) + 1:
				var ch := cell(cx, cy)
				if SOLID.contains(ch) or GATE.has(ch):
					var ox := maxf(cx - 0.5, minf(p.x, cx + 0.5))
					var oy := maxf(cy - 0.5, minf(p.y, cy + 0.5))
					if (p.x != ox and p.y != oy) == corners:
						_push_out(p, ox, oy, B_RADIUS)
				cx += 1
			cy += 1


## loose → set (im Sockel, man gleitet darüber) oder → lost (abgestürzt, kehrt zurück).
## Das berührte Teil haftet an der Scheibe. Ein zweites und ein eben abgerissenes schiebt sie nur.
func _step_parts(dt: float) -> void:
	const R := DISC + B_RADIUS               # sichtbarer Rand der Scheibe, sonst lägen beide sichtbar übereinander
	pushing = false
	for l in latches:                        # erst dreht der Bolzen, dann ist der Weg frei
		if l.left > 0.0:
			l.left -= dt
			if l.left <= 0.0:
				l.left = 0.0
				l.open = true
				for c in 11:
					if _grid[int(l.y) * 11 + c] == "D":
						_grid[int(l.y) * 11 + c] = "."
	for p in parts:
		p.t += dt
		if p.state == "set":
			var far := _dist(p.to_x - p.x, p.to_y - p.y)
			var k := minf(1.0, B_PULL * dt / far) if far > 0.0 else 0.0
			p.x += (p.to_x - p.x) * k
			p.y += (p.to_y - p.y) * k
			continue
		if p.state == "lost":
			if p.t >= B_BACK and _dist(p.home_x - x, p.home_y - y) > R + 0.1 and _fits(p, p.home_x, p.home_y):
				_bring_home(p)
				_emit("partback", {"x": p.x, "y": p.y})
			continue
		if is_same(tow, p) or _cling(p, R):
			_tow_part(p, R, dt)
		else:
			_push_part(p, dt, R)
		_settle(p)


## Sockel, Loch und Rückholfeld
func _settle(p: Dictionary) -> void:
	var socket := {}
	for q in sockets:
		if not q.full and _dist(q.x - p.x, q.y - p.y) < (B_DOCK if is_same(tow, p) else B_SNAP):
			socket = q
			break
	if socket:
		_seat(p, socket)
	elif cell(p.x, p.y) == " ":
		p.state = "lost"
		p.t = 0.0
		_emit("partlost", {"x": p.x, "y": p.y})
	elif cell(p.x, p.y) == "r":          # sonst könnte ein Teil das Feld in der Ecke verstellen
		p.state = "lost"
		p.t = B_RECALL
		_emit("recall")

	if is_same(tow, p) and p.state != "loose":
		tow = {}


## Die Batterie haftet magnetisch an der Scheibe, sobald beide sich berühren, immer nur eine
func _cling(p: Dictionary, reach: float) -> bool:
	var d := _dist(p.x - x, p.y - y)
	if p.free and d > reach + B_FAR:
		p.free = false
	if tow or p.free or d > reach + B_NEAR or h > 0.0:
		return false
	tow = p
	p.tear = 0.0
	_emit("cling")
	return true


func _let_go(p: Dictionary) -> void:
	tow = {}
	p.free = true
	p.vx = 0.0
	p.vy = 0.0


## Sie hängt mit festem Abstand an der Scheibe und folgt ihr wie ein Anhänger. Klemmt sie irgendwo fest und man zieht weiter, reißt sie ab
func _tow_part(p: Dictionary, reach: float, dt: float) -> void:
	var ex: float = p.x - x
	var ey: float = p.y - y
	var l := _dist(ex, ey)
	if l == 0.0:
		l = 1.0
	if h > 0.0:
		_let_go(p)
		return
	p.vx = (x + ex / l * reach - p.x) / dt
	p.vy = (y + ey / l * reach - p.y) / dt
	var v := _dist(p.vx, p.vy)
	if v > SPEED * 1.2:
		p.vx *= SPEED * 1.2 / v
		p.vy *= SPEED * 1.2 / v
	p.x += p.vx * dt
	p.y += p.vy * dt
	_hold_part(p)
	ex = p.x - x
	ey = p.y - y
	l = _dist(ex, ey)
	if l == 0.0:
		l = 1.0
	ex /= l
	ey /= l
	var off := l - reach
	if absf(off) > 1e-6:
		x += ex * off
		y += ey * off
		var side := signf(off)
		var out := -(vx * ex + vy * ey) * side   # Tempo, mit dem die Scheibe gegen das festsitzende Teil zieht oder drückt
		if out > 0.0:
			_brake_x(-ex * out * side)
			_brake_y(-ey * out * side)
	var pull := -(_lean_x * ex + _lean_y * ey)
	p.tear = p.tear + dt if off > 1e-3 and pull > 0.35 else 0.0
	if p.tear > B_TEAR:
		_let_go(p)
		_emit("tear")


func _push_part(p: Dictionary, dt: float, reach: float) -> void:
	var dx: float = p.x - x
	var dy: float = p.y - y
	var d := _dist(dx, dy)
	var on := d < reach and h < 0.5
	var nx := dx / d if d > 0.0 else 0.0
	var ny := dy / d if d > 0.0 else -1.0
	var speed := _dist(vx, vy)
	var vn := vx * nx + vy * ny
	var hit := _ox * nx + _oy * ny
	var lost_x := 0.0                        # Tempo, das die Scheibe am schweren Teil verliert
	var lost_y := 0.0
	if on and vn > 0.0:
		var lead := maxf(0.0, minf(1.0, (vn / speed - (B_GRIP_HELD if p.held > 0.0 else B_GRIP)) / 0.15))   # 1 = geführt, 0 = nur gestreift
		if lead > 0.0:
			pushing = true                   # das schwere Teil bremst, so hält man es genauer an
		var go := lead * minf(speed, B_SPEED) / speed
		var tap := (1.0 - lead) * minf(vn, B_SPEED)
		p.vx = vx * go + nx * tap
		p.vy = vy * go + ny * tap
		var rest := (1.0 - lead) * maxf(0.0, vn - B_SPEED)
		lost_x = lead * vx - vx * go + nx * rest
		lost_y = lead * vy - vy * go + ny * rest
		var e := (dy * vx - dx * vy) / speed * B_ALIGN * dt      # seitlicher Versatz zur Fahrtrichtung
		x -= vy / speed * e
		y += vx / speed * e
	else:
		var k := exp(-B_SLIDE * dt)
		p.vx *= k
		p.vy *= k
	p.x += p.vx * dt
	p.y += p.vy * dt
	var px: float = p.vx
	var py: float = p.vy
	_hold_part(p)
	if on:
		# Die Scheibe bleibt außen am Teil. Was dem Teil an einer Wand an Tempo verloren geht, verliert auch sie
		var ex: float = p.x - x
		var ey: float = p.y - y
		var l := _dist(ex, ey)
		if l == 0.0:
			l = 1.0
		if l < reach:
			x -= ex / l * (reach - l)
			y -= ey / l * (reach - l)
		if vn > 0.0:
			_brake_x(px - p.vx + lost_x)
			_brake_y(py - p.vy + lost_y)
		if p.held <= 0.0 and hit > 1.0:
			_emit("nudge" if p.vx * nx + p.vy * ny > 0.3 else "bump", {"force": hit})
		p.held = 0.15
	else:
		p.held = maxf(0.0, p.held - dt)


func _seat(p: Dictionary, socket: Dictionary) -> void:
	socket.full = true
	p.state = "set"
	p.to_x = socket.x
	p.to_y = socket.y
	p.t = 0.0
	_emit("seated", {"x": socket.x, "y": socket.y})
	var i := _latch_of(socket.y)
	if i < 0 or latches[i].open or latches[i].left > 0.0:
		return
	for q in sockets:
		if not q.full and _latch_of(q.y) == i:
			return
	latches[i].left = B_UNLOCK
	_emit("unlock", {"y": latches[i].y})


## Lob in einem Raum mit Riegel gibt es erst, wenn er sich öffnet
func _passed(row: float) -> bool:
	var i := _latch_of(row)
	if i < 0 or latches[i].open or latches[i].left > 0.0:
		return true
	return range(int(latches[i].y) + 1, int(row)).any(func(r): return rows[r].contains("K"))


## Rückholfeld: alle losen Bauteile des Abschnitts verschwinden und kehren an ihren Start zurück
func _recall() -> void:
	var l := _latch_of(_round(y))
	var any := false
	for p in parts:
		if p.state == "loose" and _latch_of(p.home_y) == l and _dist(p.x - p.home_x, p.y - p.home_y) > 0.05:
			p.state = "lost"
			p.t = B_RECALL
			any = true
			if is_same(tow, p):
				tow = {}
	if any:
		_emit("recall")


# ---- Bauteile ----

func _set_plate(p: Dictionary, to: String) -> void:
	p.state = to
	p.t = 0.0
	var at := int(p.y) * 11 + int(p.x) + 5
	_grid[at] = " " if to == "gone" else rows[int(p.y)][int(p.x) + 5]


## Es zählt das Feld unter der Mitte der Scheibe, damit gestreifte Nachbarn liegen bleiben.
## Hängt die Mitte über einem Loch, trägt die nächste Platte darunter die Scheibe und bricht ebenso
func _plate_under() -> Dictionary:
	var here := cell(x, y)
	if PLATE.contains(here):
		return _plate_at[int(_round(y)) * 11 + int(_round(x)) + 5]
	var best := {}
	if here != " ":
		return best
	var near := DISC
	for p in plates:
		if p.state == "gone" or absf(y - p.y) > 2.0:
			continue
		var d := _dist(maxf(0.0, absf(x - p.x) - 0.5), maxf(0.0, absf(y - p.y) - 0.5))
		if d < near:
			near = d
			best = p
	return best


## Für den Ton: wie weit die Platte unter der Scheibe schon ist, 0 (berührt) bis 1 (bricht), -1 = keine
func plate_age() -> float:
	if not plates or state != "play" or h > 0.0:
		return -1.0
	var here := _plate_under()
	return here.t / hold if here and here.state == "loose" else -1.0


## firm → loose (berührt, zittert) → gone → firm. t = Zeit im jetzigen Zustand
func _step_plates(dt: float) -> void:
	for p in plates:
		if p.state == "firm":
			continue
		p.t += dt
		if p.state == "loose" and p.t >= hold:
			_set_plate(p, "gone")
			if absf(p.y - y) < 9.0:
				_emit("drop", {"x": p.x, "y": p.y})
		elif p.state == "gone" and p.t >= PLATE_GONE:
			_set_plate(p, "firm")
	if not plates or state != "play" or h > 0.0:
		return
	var here := _plate_under()
	if here and here.state == "firm":
		_set_plate(here, "loose")
		_emit("crack", {"x": here.x, "y": here.y})


## Lüfterräder: Kraft im Takt, dahinter ist Windschatten
func _wind() -> Array:
	var all := F_ON + F_OFF * pause
	var ax := 0.0
	var ay := 0.0
	for f in fans:
		var s := fmod(clock + f.shift * all, all)
		f.power = maxf(0.0, minf(minf(1.0, s / F_RAMP), (F_ON - s) / F_RAMP))
		var dx: float = x - f.x
		var dy: float = y - f.y
		var d := _dist(dx, dy)
		if f.power == 0.0 or d >= F_REACH or d == 0.0:
			continue
		var shut := false
		var q := 0.8
		while q < d - 0.3 and not shut:
			shut = SOLID.contains(cell(f.x + dx / d * q, f.y + dy / d * q))
			q += 0.3
		if shut:
			continue
		var k: float = F_FORCE * f.power * (1.0 - d / F_REACH) * (F_AIR if h > 0.0 else 1.0) / d
		ax += dx * k
		ay += dy * k
	return [ax, ay]


static func _chance(n: float) -> float:
	var v := sin(n * 127.1 + 11.7) * 43758.5453
	return v - floorf(v)


## [Nummer des Stoßes, Sekunden seitdem] eines Funkenlüfters. Alles folgt aus der Uhr
func volley(r: Dictionary) -> Array:
	var every := R_EVERY * pause
	var t: float = clock / every + (0.35 if r.dir > 0.0 else 0.85)
	return [floorf(t), (t - floorf(t)) * every]


## Funken in der Luft. Jeder Stoß hat eigene, leicht unregelmäßige Richtungen. u = Anteil der Flugzeit, wall = an der Wand zerplatzt
func sparks(r: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var now := volley(r)
	var n: float = now[0]
	var s: float = now[1]
	if s > clock or s > R_LIFE + R_SPREAD:
		return list
	for i in R_SPARKS:
		var w: float = r.x * 3.1 + r.y * 7.7 + n * 5.3 + i
		var u := (s - R_SPREAD * _chance(w)) / R_LIFE
		if u <= 0.0 or u >= 1.0:
			continue
		var a: float = r.dir * ((i + 0.8 * _chance(w + 40.0)) / R_SPARKS + _chance(r.y + n)) * PI * 2.0
		var dx := cos(a)
		var dy := sin(a)
		var far := R_FROM + (R_REACH - R_FROM) * (0.65 + 0.35 * _chance(w + 80.0)) * (1.0 - pow(1.0 - u, 1.5))
		var d := R_FROM
		while d < far and (d < 0.75 or not SOLID.contains(cell(r.x + dx * d, r.y + dy * d))):
			d += 0.05
		var wall := d < far
		d = minf(d, far)
		list.append({"i": i, "u": u, "dx": dx, "dy": dy, "d": d, "wall": wall, "x": r.x + dx * d, "y": r.y + dy * d})
	return list


## Verglühende und an der Wand zerplatzte Funken tun nichts mehr
func _burnt() -> bool:
	if h >= R_OVER:
		return false
	for r in rotors:
		if _dist(x - r.x, y - r.y) < R_REACH + 1.0:
			for f in sparks(r):
				if f.u < 0.92 and not f.wall and _dist(x - f.x, y - f.y) < RADIUS + R_THICK:
					return true
	return false


## Summe aller Spulen auf eine geladene Scheibe, als Tempo in field_x, field_y
func _magnetism() -> void:
	field_x = 0.0
	field_y = 0.0
	if charge != "green" and charge != "pink":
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
	var rest := P_REST * pause
	var all := rest + P_WARN + P_PUSH + P_HOLD + P_BACK
	var s := fmod(t + p.shift * all, all)
	p.speed = 0.0
	p.out = 0.0
	if s < rest:
		p.phase = "rest"
		p.part = s / rest
		return
	s -= rest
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
		if p.out <= 0.0 or h >= P_OVER or safe > 0.0:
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
## Freistehende Wände: Wandstücke, die weder mit dem Rand noch mit einem Riegel, einem Lötpunkt oder einer Schranke zusammenhängen.
## Nur diese kann man überspringen. Geräte daran (Geschütz, Kolben, Spule) halten weiter auf.
func _find_low() -> void:
	var n := rows.size() * 11
	var seen := PackedByteArray()
	seen.resize(n)
	_low.resize(n)
	for i in n:
		if seen[i] or _grid[i] != "#":
			continue
		var list := [i]
		var free := true
		seen[i] = 1
		var k := 0
		while k < list.size():
			var c: int = list[k] % 11
			var r: int = list[k] / 11
			var edge := c == 0 or r == 0 or c == 10 or r == rows.size() - 1
			if edge or "DLGP".contains(_grid[list[k]]):
				free = false
			k += 1
			if edge:
				continue
			for ny in range(r - 1, r + 2):
				for nx in range(c - 1, c + 2):
					var at := ny * 11 + nx
					if not seen[at] and (SOLID.contains(_grid[at]) or GATE.has(_grid[at])):
						seen[at] = 1
						list.append(at)
		if free:
			for at: int in list:
				if _grid[at] == "#":
					_low[at] = 1


func _is_low(cx: int, cy: int) -> bool:
	return cx >= -5 and cx <= 5 and cy >= 0 and cy < rows.size() and _low[cy * 11 + cx + 5] == 1


## Liegt die Scheibe auf einer freistehenden Wand auf? Dann die Richtung, in die sie herunterrutscht, sonst null.
func _perch() -> Variant:
	var cx := int(_round(x))
	var cy := int(_round(y))
	if not _is_low(cx, cy):      # Mitte schon frei: weg von allen Wandfeldern, die noch darunter liegen
		var ax := 0.0
		var ay := 0.0
		for j in range(cy - 1, cy + 2):
			for i in range(cx - 1, cx + 2):
				if not _is_low(i, j):
					continue
				var dx := x - maxf(i - 0.5, minf(x, i + 0.5))
				var dy := y - maxf(j - 0.5, minf(y, j + 0.5))
				var d := _dist(dx, dy)
				if d < RADIUS and d > 0.0:
					ax += dx / d
					ay += dy / d
		var l := _dist(ax, ay)
		return [ax / l, ay / l] if l > 1e-6 else null
	# Weg zum nächsten freien Feld, bei gleicher Länge in Flugrichtung. Boden geht bis drei Felder Entfernung vor Abgrund
	var ways := []
	for i in 4:
		ways.append([WAYS[i][0], WAYS[i][1], i, WAYS[i][0] * vx + WAYS[i][1] * vy])
	ways.sort_custom(func(p, q): return p[3] > q[3] or (p[3] == q[3] and p[2] < q[2]))
	var seen := {Vector2i(cx, cy): true}
	var list := [[cx, cy, 0, null]]
	var pit: Variant = null
	var k := 0
	while k < list.size():
		var s: Array = list[k]
		k += 1
		if pit and s[2] >= 3:
			break
		for w: Array in ways:
			var nx: int = s[0] + w[0]
			var ny: int = s[1] + w[1]
			var go: Array = s[3] if s[3] else w
			if seen.has(Vector2i(nx, ny)):
				continue
			seen[Vector2i(nx, ny)] = true
			if _is_low(nx, ny):
				list.append([nx, ny, s[2] + 1, go])
				continue
			var ch := cell(nx, ny)
			if SOLID.contains(ch):
				continue
			if ch != " ":
				return [float(go[0]), float(go[1])]
			if not pit:
				pit = go
	return [float(pit[0]), float(pit[1])] if pit else null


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
	if h >= WALL_OVER and _is_low(cx, cy):
		return
	var half := BEAM if shut else 0.5
	var nx := maxf(cx - 0.5, minf(x, cx + 0.5))
	var ny := maxf(cy - half, minf(y, cy + half))
	var dx := x - nx
	var dy := y - ny
	var d := _dist(dx, dy)
	if d >= RADIUS or d == 0.0 or (dx != 0.0 and dy != 0.0) != corners:
		return
	if ch == "X":
		_zap = true
	elif ch == "L" and charge == "hot" and h < R_OVER:
		_melt(_solder_at[cy * 11 + cx + 5])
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
		if not fair and got % CAPSULES_PER_BALL == 0:
			lives += 1
			_emit("extra")


## Geschütze und Geschosse. Wahr, wenn die Scheibe verloren ist.
func _shoot(dt: float) -> bool:
	for t in turrets:
		t.wait -= dt
		if t.fired and t.wait < t.every - TURN_WAIT:
			t.fired = false
			_aim(t, t.face + t.spin)
		if t.wait <= 0.0:
			t.wait += t.every
			t.fired = t.spin != 0
			var k := 0.72 if t.dir != 0.0 and t.dy != 0.0 else 0.7
			bullets.append({"x": t.x + t.dir * k, "y": t.y + t.dy * k, "dir": t.dir, "dy": t.dy, "x0": t.x, "y0": t.y})
			if absf(t.y - y) < 9.0:
				_emit("shot", {"far": absf(t.y - y) / 9.0})
	const V := SLANT_SPEED * 0.7071067811865476
	for i in range(bullets.size() - 1, -1, -1):
		var s := bullets[i]
		var slant: bool = s.dir != 0.0 and s.dy != 0.0
		s.x += s.dir * (V if slant else BULLET_SPEED) * _slow * dt
		s.y += s.dy * (V if slant else ALONG_SPEED) * _slow * dt
		# schräge Schüsse enden auch an Ecken und schlüpfen nicht zwischen zwei Wänden hindurch
		if SOLID.contains(cell(s.x, s.y)) or (slant and (SOLID.contains(cell(s.x + s.dir * 0.12, s.y)) or SOLID.contains(cell(s.x, s.y + s.dy * 0.12)))):
			bullets.remove_at(i)
			continue
		if h < 0.7 and _dist(s.x - x, s.y - y) < RADIUS + 0.14:
			if not _saved():
				_die("shotdown")
				return true
			bullets.remove_at(i)
	return false


# ---- Hilfen ----

func _emit(type: String, data := {}) -> void:
	data["type"] = type
	events.append(data)


static func _dist(dx: float, dy: float) -> float:
	return sqrt(dx * dx + dy * dy)


## Rundet .5 immer nach oben. round() von Godot rundet -0.5 auf -1.
static func _round(v: float) -> float:
	return floorf(v + 0.5)


static func _make_spots() -> Array:
	var list := []
	for i in 120:
		var r := DISC * sqrt((i + 0.5) / 120.0)
		var a := i * 2.39996
		list.append([r * cos(a), r * sin(a)])
	return list
