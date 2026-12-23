class_name LevelView
extends Node2D
## Bild eines Levels. Ändert nie den Spielstand.
## Bewegliche Bauteile stehen in machines.gd.

const WIDE := 9.4
const LIGHTS := 9
const BEAMS := 3
const CELL := Color("ffb02e")
const GOLD := Color("d8a63a")
const BONE := Color("f4f5f3")
const GLOW := 0.7                 ## ruhiges Licht der Ladefelder und des Ziels
const ARC := Color("d9ccff")       ## Entladung der heißen Ladung
const GROOVE := Color("3b3a37")   ## leere Laderille
## Kleiner Abschluss, Zeiten in Sekunden
const DOCK := 0.22
const GRIP := [0.26, 0.44]
const PINS := [0.52, 0.62, 0.72]
const LAMP := 0.86
## Abschalten im letzten Level: erst fallen die Abschnitte der Platine von außen nach innen ab, dann der Schalter
const OFF_DOCK := 0.35
const OFF_TURN := 0.55
const OFF_CLICK := 0.95
const OFF_ZONES := [1.15, 1.40, 1.65, 1.90, 2.15]
const OFF_CORE := 2.6
const OFF_DARK := 3.1

var g: Rules
var nr := 0
var t := 0.0
var cam := Vector2.ZERO
var _framed := false
var tall := 8.0
var charged := 0.0
var last := false             ## letztes Level: am Ziel sitzt der Hauptschalter
var layers := {}
var machines: Machines
var cues: Array[Dictionary] = []     ## Klänge, die erst das Bild auslöst. main.gd holt sie ab
var _track: Track
var _latch: Latch
var _air: Air
var _solder: Solder
var _shake := 0.0
var _flash := 0.0
var _flash_color := BONE
var _gone := 0.0
var _spin := 0.0
var _turn := 0.5               # Drehung in rad/s; das Tempo zeigt vor allem der Wischer, sonst flimmern die Flügel
var _blur := 0.0               # Anteil des Wischers, 0 = einzelne Flügel
var _kick := {}
var _arrive := {}
var _seat := {}
var _eaten := {}
var _route: Array[Dictionary] = []
var _route_len := 0.0
var _chunks: Array[ShaderMaterial] = []
var _charge_tone := BONE
var _boards: Array[Fields] = []
var _shown: Array[String] = []  ## je Abschnitt der Pfad, der gerade zu sehen ist
var _slabs: Slabs
var _tilt := false
var _night: Fields
var _trays: Array[Array] = []
var _eye := Vector2.ZERO


## Der Aufdruck am Start von Level 1 nennt die gewählte Steuerung
func steer(tilt: bool) -> void:
	_tilt = tilt


func setup(rules: Rules, level: int, final: bool, slabs: Slabs) -> void:
	g = rules
	nr = level
	last = final
	_slabs = slabs
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dir := "res://art/level%d/" % (level + 1)
	for i in Slabs.span(0, g.rows.size() - 1, g.rows.size()):
		var chunk := Fields.make(self, "board", 0)
		chunk.position = Vector2(-5.5, i * Slabs.ROWS - 0.5)
		chunk.add(Rect2(0, 0, 11, Slabs.ROWS))
		chunk.shader.set_shader_parameter("origin", chunk.position)
		chunk.hide()
		_boards.append(chunk)
		_shown.append("")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "plan.json"))
	var way: Array = plan.main
	for k in range(1, way.size()):
		var a := Vector2(way[k - 1][0] - 5.0, way[k - 1][1])
		var b := Vector2(way[k][0] - 5.0, way[k][1])
		_route.append({"a": a, "b": b, "at": _route_len, "len": a.distance_to(b)})
		_route_len += a.distance_to(b)
	# Name, Bild, Reihenfolge, additiv
	for l in [["socket", "socket", 10, false], ["corner", "check", 10, false], ["pulse", "glow", 11, true], ["pins0", "pins0", 11, true], ["pins1", "pins1", 11, true], ["pins2", "pins2", 11, true],
			["lamp", "seatlamp", 12, true], ["reached", "glow", 15, true], ["beacon", "glow", 20, true], ["blade_shade", "bladeshade", 20, false], ["cell_shade", "shade", 20, false], ["blade", "blade", 22, false],
			["blade_light", "bladelight", 24, true], ["disc_shade", "shade", 30, false], ["cell_glow", "glow", 31, true], ["under", "glow", 40, true], ["jaw", "jaw", 45, false], ["cell", "cell", 90, false],
			["disc", "disc/spiel-ring", 100, false], ["blur", "disc/spiel-wisch", 105, false], ["rotor", "disc/spiel-rotor", 110, false], ["shine", "disc/spiel-licht", 115, false], ["hub", "disc/spiel-nabe", 120, false], ["ring", "disc/rille", 130, true], ["bloom", "glow", 140, true],
			["pad", "pad", 10, false], ["one", "one", 20, true], ["two", "two", 20, true], ["post", "post", 80, false], ["ring2", "disc/rille2", 130, true],
			["lane", "lane", 11, true], ["prongs", "prongs", 70, false], ["can", "can", 80, false], ["eye", "glow", 90, true], ["arc", "arc", 90, true],
			["surge0", "surge0", 130, true], ["surge1", "surge1", 130, true], ["surge2", "surge2", 130, true], ["burst", "burst", 140, true],
			["rail", "bar", 16, false], ["shard", "shard", 140, false], ["strut", "strut", 14, false],
			["choke1", "choke1", 60, false], ["choke2", "choke2", 60, false], ["coil_glow", "glow", 61, true],
			["tongue1", "tongue1", 92, false], ["tongue2", "tongue2", 92, false], ["tongue3", "tongue3", 92, false], ["tongue4", "tongue4", 92, false],
			["coil1", "coil1", 93, false], ["coil2", "coil2", 93, false], ["coil3", "coil3", 93, false], ["coil4", "coil4", 93, false],
			["head1", "head1", 94, false], ["head2", "head2", 94, false], ["head3", "head3", 94, false], ["head4", "head4", 94, false],
			["pad_hot", "padh", 10, false], ["three", "three", 20, true], ["leap", "bogen", 21, true], ["iron", "kolben", 11, false], ["iron_far", "kolbenum", 11, false], ["iron_tip", "spitze", 22, true],
			["ring3", "ring3", 130, true], ["arc3", "funke", 131, true], ["strike0", "blitz0", 132, true], ["strike1", "blitz1", 132, true], ["strike2", "blitz2", 132, true],
			["main", "main", 10, false], ["main_ring", "mainring", 11, false], ["main_slit", "mainslit", 12, true], ["main_on", "maini", 12, true],
			["main_off", "maino", 12, true], ["main_sign", "mainsign", 12, true], ["main_gap", "maingap", 46, true]]:
		layers[l[0]] = Sprites.make(self, load("res://art/%s.png" % (l[1] if "/" in l[1] else "parts/" + l[1])), l[2], l[3])
	_find_trays()
	machines = Machines.new(self, plan.lanes)
	if Track.needed(g.rows):
		_track = Track.new(self, way)
	if g.latches or g.parts:
		_latch = Latch.new(self)
	if Air.needed(g.rows):
		_air = Air.new(self)
	if g.solders:
		_solder = Solder.new(self)
	if last:
		_night = Fields.make(self, "night", 95)
		_night.add(Rect2(g.exit_x - 45.0, g.exit_y - 45.0, 90, 90))
		_night.shader.set_shader_parameter("heart", Vector2(g.exit_x, -g.exit_y))
		_night.hide()


## Hält die Platine rund um die Kamera und um den Kontrollpunkt bereit, zu dem ein Verlust zurückführt
func _load_board() -> void:
	var n := g.rows.size()
	var seen := Slabs.span(cam.y - tall - 0.5, cam.y + tall + 0.5, n)
	var need := {}
	for i in seen + Slabs.span(cam.y - tall - Slabs.ROWS, cam.y + tall + Slabs.ROWS, n) + Slabs.span(g.check_y - tall * 1.2, g.check_y + tall, n):
		need[i] = Slabs.path(nr, i, _tilt)
	_slabs.hold("view", need.values())
	_chunks.clear()
	for i in _boards.size():
		var b := _boards[i]
		if not need.has(i):
			if _shown[i]:
				_shown[i] = ""
				b.map = null
				b.shader.set_shader_parameter("normals", null)
				b.hide()
			continue
		if _shown[i] != need[i]:
			var s := _slabs.take(need[i], seen.has(i))
			if not s:
				continue
			_shown[i] = need[i]
			b.map = s.color
			b.shader.set_shader_parameter("normals", s.normal)
			b.queue_redraw()
			b.show()
		_chunks.append(b.shader)


## Unter jeder Reihe Sprungfedern liegt eine gemeinsame Schale
func _find_trays() -> void:
	for y in g.rows.size():
		var c := 0
		while c < 11:
			var n := 0
			while c + n < 11 and g.rows[y][c + n] == "J":
				n += 1
			if n:
				var key := "tray%d" % n
				if not layers.has(key):
					layers[key] = Sprites.make(self, load("res://art/parts/%s.png" % key), 10)
				_trays.append([key, c - 5.0 + (n - 1) / 2.0, float(y), float(n)])
			c += maxi(1, n)


## Gemeinsame Werte aller Shader, die in Feldern rechnen
func common(m: ShaderMaterial) -> void:
	m.set_shader_parameter("eye", Vector2(_eye.x, -_eye.y))
	m.set_shader_parameter("tall", tall)
	m.set_shader_parameter("t", t)


func event(e: Dictionary) -> void:
	machines.event(e)
	match e.type:
		"bump", "deny": _shake = maxf(_shake, minf(0.09, e.force * 0.009))
		"land":
			_shake = 0.1
			flare(0.35, BONE)
		"jump":
			flare(0.5, BONE)
			_kick = {"x": g.x, "y": roundf(g.y), "t": 0.0}
		"check":
			flare(0.5, BONE)
			_arrive = {"y": g.check_y, "t": 0.0}
		"charge": flare(1.0, Machines.TONE[e.color])
		"melt": flare(0.8, Machines.TONE.hot)
		"shield": flare(0.6, BONE)
		"shieldout":
			_shake = 0.15
			flare(0.8, BONE)
		"shotdown":
			_shake = 0.3
			_gone = 1.0
			flare(1.0, BONE)
		"shove":
			_shake = maxf(_shake, 0.07)
			flare(0.5, BONE)
		"crush":
			_shake = 0.25
			flare(1.0, Machines.SHOT)
		"won": _seat = {"x": g.x, "y": g.y, "t": 0.0}


func draw_frame(dt: float) -> void:
	t += 0.0 if Kit.calm else dt        # stehende Zeit hält alles an, was nur schmückt
	for l in layers.values():
		l.clear()
	var done := 0.0                       # Zeit seit dem Ziel
	var pos := Vector2(g.x, g.y)
	var speed := Vector2(g.vx, g.vy).length()
	if _seat:
		var before: float = _seat.t
		_seat.t += dt
		done = _seat.t
		pos = Vector2(_seat.x, _seat.y).lerp(Vector2(g.exit_x, g.exit_y), 1.0 if Kit.calm else _ramp(0.0, OFF_DOCK if last else DOCK, done))
		speed = 0.0
		var click := OFF_CLICK if last else float(GRIP[1])
		if before < click and done >= click:
			flare(0.5 if last else 0.45, CELL)
			_shake = 0.05
		if last and before < OFF_DOCK and done >= OFF_DOCK:
			flare(0.35, BONE)
	var off := done if last else 0.0      # Zeit seit dem Abschalten
	_move_camera(dt, pos, off)
	_draw_disc(dt, pos, speed, off)
	_draw_parts(dt, pos)
	machines.draw_frame(dt, pos, off > 0.0)
	if _track:
		_track.draw_frame(dt)
	if _latch:
		_latch.draw_frame(dt)
	if _air:
		_air.draw_frame(dt)
	if _solder:
		_solder.draw_frame()
	if last:
		_draw_switch(off)
	else:
		_draw_goal(done)
	_light(pos, 1.0 - _ramp(OFF_CORE, OFF_DARK, off))


func flare(power: float, color: Color) -> void:
	_flash = maxf(_flash, power)
	_flash_color = color


func _move_camera(dt: float, pos: Vector2, off: float) -> void:
	var size := get_viewport_rect().size
	var half := minf(5.5, maxf(WIDE / 2.0, 9.0 * size.x / size.y / 2.0)) * (1.0 if Kit.calm else 1.0 - 0.26 * _ramp(0.1, 1.3, off))
	tall = half * size.y / size.x
	var speed_y := 0.0 if _seat else g.vy
	var aim := Vector2(clampf(pos.x * 0.75, -5.5 + half, 5.5 - half),
			maxf(tall - 1.9, minf(g.rows.size() - tall + 3.0, pos.y - tall * 0.16 + clampf(speed_y * 0.18, -1.6, 1.6) - g.rushing * 0.32)))   # auf der Tempostrecke weiter vorausschauen
	if off > 0.0 and not Kit.calm:
		aim.y = g.exit_y + tall * 0.30
	if not _framed or absf(cam.y - aim.y) > 30.0:
		cam = aim
		_framed = true
	cam = cam.lerp(aim, 1.0 - exp(-5.0 * dt))
	_shake = 0.0 if Kit.calm else maxf(0.0, _shake - dt * 0.8)
	_eye = cam + Vector2(randf() - 0.5, randf() - 0.5) * _shake
	var px := size.x / (2.0 * half)
	scale = Vector2(px, px)
	position = size * 0.5 - _eye * px
	_load_board()
	for m in _chunks:
		common(m)


func _draw_disc(dt: float, pos: Vector2, speed: float, off: float) -> void:
	var ok := g.state != "broken"
	var h := 0.0 if _seat else g.h
	var fall := minf(0.0, h)
	var high := maxf(0.0, h)
	_flash = maxf(0.0, _flash - dt * 2.6)
	_gone = 0.0 if ok else maxf(0.0, _gone - dt * 5.0)
	var power := 1.0 - _ramp(OFF_CLICK, OFF_DARK, off)
	var charge := "" if off >= OFF_CLICK else g.charge
	if not Kit.calm:
		_turn = lerpf(_turn, 0.5 + 1.6 * (1.0 - exp(-speed / 3.0)), 1.0 - exp(-4.0 * dt))
		_blur = lerpf(_blur, smoothstep(1.0, 5.5, speed) * power, 1.0 - exp(-6.0 * dt))
	_spin -= dt * _turn * power
	if charge != "":
		_charge_tone = Machines.TONE[charge]
	charged = lerpf(charged, 1.0 if charge != "" else 0.0, 1.0 - exp(-10.0 * dt))
	var flat := machines.squashed()
	if flat:
		layers.disc.put(flat[0].x, flat[0].y, flat[1], flat[2])
		for n in ["rotor", "shine", "hub"]:
			layers[n].put(flat[0].x, flat[0].y, flat[1], flat[2])
		return
	var seen := 1.0 if ok else _gone
	if seen <= 0.02:
		return
	var size := (1.0 + high * 0.2) * maxf(0.05, 1.0 + fall * 0.09) * (1.0 if ok else 1.25 - 0.25 * _gone) * (1.0 - 0.03 * _ramp(0.0, OFF_DOCK, off))
	var dim := maxf(0.0, 1.0 + fall * 0.16) * seen * (1.0 - 0.72 * _ramp(OFF_CORE, OFF_DARK, off))
	if fall == 0.0:
		var s := 1.32 + high * 0.25
		layers.disc_shade.put(pos.x + 0.1 + high * 0.34, pos.y + 0.14 + high * 0.42, s, s)
		layers.under.put(pos.x, pos.y, 1.9, 1.9, 0.0, _flash_color if _flash > 0.05 else _charge_tone if charge != "" else BONE, 0.10 + charged * 0.22 + _flash * 0.35)
	layers.disc.put(pos.x, pos.y, size, size, 0.0, Color.WHITE, dim)
	if _blur > 0.01:
		layers.blur.put(pos.x, pos.y, size, size, 0.0, Color(1, 1, 1, _blur), dim)
	layers.rotor.put(pos.x, pos.y, size, size, _spin, Color(1, 1, 1, 1.0 - 0.62 * _blur), dim)
	layers.shine.put(pos.x, pos.y, size, size, 0.0, Color(1, 1, 1, 1.0 - _blur), dim)
	layers.hub.put(pos.x, pos.y, size, size, 0.0, Color.WHITE, dim)
	layers[{"pink": "ring2", "hot": "ring3"}.get(charge, "ring")].put(pos.x, pos.y, size, size, 0.0, _charge_tone if charge != "" else GROOVE, dim * power * (1.35 if charge == "hot" else 1.0))
	if charge == "hot":
		_draw_strikes(pos, size, dim * power)
	if _flash > 0.01:
		layers.bloom.put(pos.x, pos.y, size * 1.15, size * 1.15, 0.0, _flash_color, _flash * 0.55)


## Heiße Ladung: Lichtbögen springen an den Lücken des Rings über, dazwischen schlagen Blitze über den Rand
func _draw_strikes(pos: Vector2, size: float, power: float) -> void:
	for i in 3:
		layers.arc3.put(pos.x, pos.y, size, size, -i * TAU / 3.0, ARC, leap(i) * 1.3 * power)
	if Kit.calm:
		return
	for j in 2:
		var q := t / 0.28 - j * 0.4
		var n := floorf(q)
		var u := q - n
		if u >= 0.8 or (j == 1 and fposmod(n, 2.0) != 1.0):
			continue
		var turn := -fposmod(n + j, 3.0) * TAU / 3.0 + (Machines._hash(n, 21 + j) - 0.5) * 0.7
		var s := size * (1.65 + 0.4 * Machines._hash(n, 31 + j))
		layers["strike%d" % int(Machines._hash(n, 11 + j) * 3.0)].put(pos.x, pos.y, s, s, turn, ARC, 2.0 * (1.0 - pow(u / 0.8, 2.0)) * (0.75 + 0.25 * sin(u * 50.0)) * power)


## Helligkeit des Lichtbogens an Lücke i: alle 0,4 s an der nächsten, bei reduzierter Bewegung schwach an allen
func leap(i: int, off := 0.0) -> float:
	if Kit.calm:
		return 0.45
	var q := (t + off) / 0.4
	var u := q - floorf(q)
	return 1.5 * maxf(0.0, 1.0 - u * 1.7) * (0.85 + 0.15 * sin(u * 40.0)) if posmod(floori(q), 3) == i else 0.0


func _draw_parts(dt: float, pos: Vector2) -> void:
	if _kick:
		_kick.t += dt
		if _kick.t > 1.2:
			_kick = {}
	if _arrive:
		_arrive.t += dt
		if _arrive.t > 1.1:
			_arrive = {}
	for k in _trays:
		if absf(k[2] - cam.y) < tall + 1.0:
			layers[k[0]].put(k[1], k[2], k[3], 1.0)
	var glad := pow(1.0 - _arrive.t / 1.1, 2.0) if _arrive else 0.0
	var own: Array[Vector2] = []
	for y in range(maxi(0, int(cam.y - tall) - 2), mini(g.rows.size(), int(cam.y + tall) + 3)):
		var row: String = g.rows[y]
		for c in row.length():
			if row[c] == "J":
				_draw_spring(c - 5.0, y)
			elif row[c] == "K":
				var fresh: bool = not _arrive.is_empty() and absf(y - _arrive.y) < 1.5
				var lit := g.check_y <= y
				var size := (0.96 if row.contains("KK") else 1.35) * (1.0 + glad * 0.16 if fresh and not Kit.calm else 1.0)
				layers.corner.put(c - 5.0, y, size, size, 0.0, Color.WHITE if lit else GOLD, 1.0 if lit else 0.9)
				if fresh:
					own.append(Vector2(c - 5.0, y))
	if own:
		var mid := 0.0
		for k in own:
			mid += k.x
		layers.reached.put(mid / own.size(), own[0].y, 4.6, 1.9, 0.0, CELL, glad * 1.1)
	# Zellen: beim Einsammeln zieht die Scheibe sie in ihren Kern
	for i in g.capsules.size():
		var k := g.capsules[i]
		var at := Vector2(k.x, k.y)
		var s := 1.0
		if k.taken:
			var was: float = _eaten.get(i, 0.0)
			var e := minf(1.0, was + dt / 0.17)
			_eaten[i] = e
			if e == 1.0 and was < 1.0:
				flare(0.55, CELL)
			at = at.lerp(pos, e * e)
			s = 1.0 - e * e * 0.75 if e < 1.0 else 0.0
		elif absf(at.y - cam.y) > tall + 1.0:
			continue
		else:
			layers.cell_shade.put(at.x + 0.06, at.y + 0.08, 0.72, 0.72)
		layers.cell.put(at.x, at.y, s * 0.5, s * 0.5)
		layers.cell_glow.put(at.x, at.y, s * 1.25, s * 1.25, 0.0, CELL, 0.36 * (1.0 if Kit.calm else 0.9 + 0.1 * sin(t * 2.2 + i * 1.7)))
	# Signale laufen auf der Hauptleitung zum Ziel
	for i in 0 if Kit.calm else 14:
		var at := fmod(i / 14.0 * _route_len + t * 2.4, _route_len)
		for s in _route:
			if at < s.at + s.len:
				var p: Vector2 = s.a.lerp(s.b, (at - s.at) / s.len)
				if absf(p.y - cam.y) < tall + 1.0 and not " xo<>nv".contains(g.rows[clampi(roundi(p.y), 0, g.rows.size() - 1)][clampi(roundi(p.x) + 5, 0, 10)]):
					var way: Vector2 = s.b - s.a
					layers.pulse.put(p.x, p.y, 0.85, 0.42, atan2(-way.y, way.x), Color("ffc860"), 0.42)
				break


## Sprungfeder: schnellt unter der Scheibe hoch und schwingt aus
func _draw_spring(x: float, y: float) -> void:
	var a := 0.0
	if _kick and absf(_kick.y - y) < 1.5:
		var k: float = _kick.t
		a = minf(1.0, k / 0.05) * exp(-k * 3.4) * (1.0 if Kit.calm else cos(maxf(0.0, k - 0.05) * 20.0)) * exp(-pow(_kick.x - x, 2.0) * 0.45)
	var lift := maxf(0.0, a)
	var tall := 0.80 * (1.0 + a * 0.30)
	var wide := 0.94 * (1.0 + a * 0.12)
	var mid := y + 0.345 - tall / 2.0
	var up := 0.035 + lift * 0.18
	layers.blade_shade.put(x + up, mid + up * 1.25, wide, tall)
	layers.blade.put(x, mid, wide, tall, 0.0, Color.WHITE, 0.94 + lift * 0.4)
	layers.blade_light.put(x, mid, wide, tall, 0.0, CELL, maxf(0.8, lift * 1.6))


## Fassung am Ziel. Nach dem Ziel greifen vier Backen, drei Kontaktringe und die Leuchte des Levels gehen an.
func _draw_goal(done: float) -> void:
	var at := Vector2(g.exit_x, g.exit_y)
	layers.socket.put(at.x, at.y, 2.3, 2.3)
	var pins := _ramp(PINS[0], PINS[2], done)
	layers.beacon.put(at.x, at.y, 1.7, 1.7, 0.0, CELL, (0.25 + GLOW * 0.4) * (1.0 - pins) + 0.6 * pins)
	layers.jaw.z_index = 145 if done > DOCK else 45     # erst über der Scheibe, wenn sie sitzt
	var reach := 0.68 - 0.235 * (float(done >= GRIP[1]) if Kit.calm else pow(_ramp(GRIP[0], GRIP[1], done), 2.0))
	for i in 4:
		var a := (i + 0.5) * TAU / 4.0
		layers.jaw.put(at.x + cos(a) * reach, at.y - sin(a) * reach, 1.15, 1.15, a)
	for i in 3:
		var s: float = PINS[0 if Kit.calm else i]
		var k := 0.45 * _ramp(s, LAMP, done) if Kit.calm else _ramp(s, s + 0.08, done) * (1.0 - 0.55 * _ramp(s + 0.1, s + 0.45, done))
		if k > 0.01:
			layers["pins%d" % i].put(at.x, at.y, 2.3, 2.3, 0.0, CELL, k)
	var step := nr * 9 / 14                # neun Leuchten für die vierzehn Level vor dem letzten
	for i in 9:
		var k := 1.2 if i < step else 0.0
		if i == step:
			k = 1.8 * _ramp(LAMP, LAMP + 0.1, done) - 0.6 * _ramp(LAMP + 0.12, LAMP + 0.4, done)
		if k > 0.01:
			layers.lamp.put(at.x - 0.611 + i * 0.1527, at.y - 0.903, 0.2, 0.2, 0.0, CELL, k)


## Hauptschalter im letzten Level: Die Scheibe rastet als Drehknopf ein und dreht den Ring von I auf O
func _draw_switch(off: float) -> void:
	var glow := 1.0 - _ramp(OFF_CORE, OFF_DARK, off)
	var turn := float(off >= OFF_CLICK) if Kit.calm else _ramp(OFF_TURN, OFF_CLICK, off)
	var way := -turn * TAU / 4.0
	layers.main.put(g.exit_x, g.exit_y, 2.7, 2.7)
	layers.main_ring.put(g.exit_x, g.exit_y, 2.7, 2.7, way)
	for l in [["main_slit", glow, way], ["main_on", 0.9 * (1.0 - turn), 0.0], ["main_off", 0.9 * _ramp(OFF_CLICK - 0.02, OFF_CLICK + 0.1, off) * glow, 0.0],
			["main_sign", 0.85 * (1.0 - _ramp(0.0, OFF_DOCK, off)), 0.0], ["main_gap", 0.8 * _ramp(OFF_DOCK - 0.1, OFF_DOCK + 0.1, off) * glow, 0.0]]:
		if l[1] > 0.01:
			layers[l[0]].put(g.exit_x, g.exit_y, 2.7, 2.7, l[2], CELL, l[1])
	layers.beacon.put(g.exit_x, g.exit_y, 1.7, 1.7, 0.0, CELL, 0.22 * glow)
	if off > 0.0:
		_night.show()
		_night.shader.set_shader_parameter("zone", PackedFloat32Array(OFF_ZONES.map(func(z): return _ramp(OFF_ZONES[0], OFF_CORE, off) if Kit.calm else _ramp(z, z + 0.14, off))))
		_night.shader.set_shader_parameter("core", 1.0 - glow)


## Neun Lichter: die Scheibe, dann das Nächstgelegene. Dazu die drei nächsten Schranken
func _light(pos: Vector2, glow: float) -> void:
	var near: Array[Dictionary] = [{"x": g.exit_x, "y": g.exit_y, "r": 2.4, "k": 0.7 * glow, "c": CELL}]
	for s in g.bullets:
		near.append({"x": s.x, "y": s.y, "r": 1.5, "k": 0.8, "c": Machines.SHOT})
	for k in machines.pads:
		near.append({"x": k.x, "y": k.y, "r": 1.6, "k": 0.6 * GLOW, "c": Machines.TONE[k.color]})
	for k in machines.coils:
		near.append({"x": k.x, "y": k.y, "r": 1.9, "k": 0.10 + k.on * 0.3, "c": k.tone})
	for c in g.capsules:
		if not c.taken:
			near.append({"x": c.x, "y": c.y, "r": 1.3, "k": 0.5, "c": CELL})
	near.sort_custom(func(a, b): return Vector2(a.x, a.y).distance_squared_to(cam) < Vector2(b.x, b.y).distance_squared_to(cam))
	var flat := g.state != "broken" and (g.h >= 0.0 or not _seat.is_empty())
	var tone := _flash_color if _flash > 0.05 else _charge_tone if g.charge != "" else BONE
	var power := 0.45 + charged * 0.4 + _flash if flat else 0.0
	var lp := PackedVector3Array([Vector3(pos.x, -pos.y, 2.4 + _flash)])
	var lc := PackedVector3Array([Vector3(tone.r, tone.g, tone.b) * power])
	for i in LIGHTS - 1:
		if i < near.size():
			lp.append(Vector3(near[i].x, -near[i].y, near[i].r))
			lc.append(Vector3(near[i].c.r, near[i].c.g, near[i].c.b) * near[i].k)
		else:
			lp.append(Vector3.ZERO)
			lc.append(Vector3.ZERO)
	var gates := machines.gates.duplicate()
	gates.sort_custom(func(a, b): return absf(a.y - cam.y) < absf(b.y - cam.y))
	var bp := PackedVector2Array()
	var bc := PackedVector3Array()
	for i in BEAMS:
		var k: Dictionary = gates[i] if i < gates.size() else {}
		bp.append(Vector2(-k.y, 0.22 + k.hit * 0.2) if k else Vector2.ZERO)
		bc.append(Vector3(k.tone.r, k.tone.g, k.tone.b) if k else Vector3.ZERO)
	for m in _chunks:
		m.set_shader_parameter("bp", bp)
		m.set_shader_parameter("bc", bc)
		m.set_shader_parameter("lp", lp)
		m.set_shader_parameter("lc", lc)


static func _ramp(from: float, to: float, v: float) -> float:
	var k := clampf((v - from) / (to - from), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)
