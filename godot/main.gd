extends Node
## Verbindet Eingabe, Regeln, Bild und Menü. Finger, Neigung oder Pfeiltasten/WASD.

const STICK := 55.0            ## Weg des Fingers bis zur vollen Neigung
const FULL := 17.5             ## Grad: volle Neigung
const DEAD := 0.8              ## Grad: Ruhezone

## Vibration bei Ereignissen: Dauer in ms und Stärke
const BUZZ := {"deny": [25, 0.6], "shotdown": [80, 1.0], "crush": [80, 1.0], "shove": [25, 0.7], "land": [15, 0.5], "jump": [20, 0.6],
	"shieldout": [50, 0.8], "seated": [40, 0.7]}

signal buzzed(ms: int, power: float)

var level := 0
var g: Rules
var view: LevelView
var menu: Menu
var hud: Hud
var progress: Progress
var sound: Sound
var slabs := Slabs.new()
var _parts := []               ## Bilder und Shader der Bauteile: erst Pfade, ab dem ersten Start die Dateien selbst
var flow := 0.0                ## Tempo der Scheibe, geglättet: steuert die Musik
var playing := false
var tilt_on := false
var edges := Vector2.INF       ## test/menu.gd gibt hier die sicheren Ränder vor
var bot := Callable()          ## test/shots.gd steuert hierüber, sonst leer; dann startet das Level ohne Menü
var language := ""             ## test/menu.gd gibt hier die Sprache vor
var _levels: Array
var _last := -1                ## Level des vorigen Laufs
var _owed := 0.0
var _finger := -1
var _from := Vector2.ZERO
var _pull := Vector2.ZERO
var _ended := 0.0
var _zero := Vector2.ZERO
var _stick: Node2D
var _quiet := 0.0              ## s bis zum nächsten Ticken an der Kante
var _haptics: Object           ## Vibrationsmotor des iPhones; iPads haben keinen


func _ready() -> void:
	# Godot 4.8 kennt die Einstellung auf dem iPhone nicht, dort reicht sie app/calm.cpp als Umgebungsvariable herein
	Kit.calm = DisplayServer.accessibility_should_reduce_animation() == 1 or OS.get_environment("REDUCE_MOTION") == "1"
	Words.english = (language if language else OS.get_locale_language()) != "de"
	Slabs.english = Words.english
	RenderingServer.set_default_clear_color(Color("08090b"))
	_levels = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	if OS.has_feature("mobile"):
		get_window().content_scale_factor = DisplayServer.screen_get_scale()
	if Engine.has_singleton("iOS") and Engine.get_singleton("iOS").supports_haptic_engine():
		_haptics = Engine.get_singleton("iOS")
	progress = progress if progress else Progress.new()
	sound = Sound.new()
	add_child(sound)
	for key in ["sound", "music"]:
		sound.set_option(key, progress.get_option(key))
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	hud.resized.connect(_fit_hud)
	_fit_hud()
	hud.hide()
	_stick = Node2D.new()
	_stick.draw.connect(func():
		_stick.draw_arc(Vector2.ZERO, 59, 0, TAU, 64, Color(LevelView.BONE, 0.6), 2, true)
		_stick.draw_circle(_pull * STICK, 23, Color(LevelView.BONE, 0.6), true, -1, true))
	_stick.hide()
	ui.add_child(_stick)
	if bot.is_valid():
		sound.start()
		begin()
		return
	menu = Menu.new()
	ui.add_child(menu)
	menu.setup(self)
	menu.clicked.connect(sound.click)
	hud.paused.connect(menu.pause)


func _fit_hud() -> void:
	hud.top = safe_edges().x
	hud.fit()


## Sichere Ränder oben und unten in Punkten (Kamerainsel, Home-Balken)
func safe_edges() -> Vector2:
	if edges.is_finite():
		return edges
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var all := DisplayServer.window_get_size()
	return Vector2(safe.position.y, all.y - safe.end.y) / get_window().content_scale_factor


# ---------------------------------------------------------------- vom Menü gerufen
func level_list() -> Array:
	var list := []
	var open := []
	for i in _levels.size():
		var l: Dictionary = _levels[i]
		var stars := progress.stars(l.id)
		var all := "".join(l.rows)
		list.append({"n": i + 1, "name": l.name, "rows": l.rows, "cells": ["c", "o", "z", "Z"].reduce(func(n, c): return n + all.count(c), 0), "stars": stars, "open": i == 0 or stars[0] or list[i - 1].stars[0] or progress.is_open(l.id)})
		if list[i].open:
			open.append(l.id)
	progress.keep_open(open)
	return list


func set_option(key: String, on: bool) -> void:
	if key == "control":
		tilt_on = on              # wird bei jedem Start neu gewählt, samt Nullpunkt
	else:
		progress.set_option(key, on)
		sound.set_option(key, on)


func play(nr: int, fresh: bool) -> void:
	if fresh:
		level = nr
		begin()
	else:
		_resume()


func pause_game() -> bool:
	if not playing or g.state != "play":
		return false
	_stop()
	return true


# ---------------------------------------------------------------- Spiel
func begin() -> void:
	if _parts and _parts[0] is String:
		_parts = _parts.map(ResourceLoader.load_threaded_get)
	if view:
		view.queue_free()
	# Wer alle Scheiben verloren hat, beginnt dasselbe Level mit der erreichten Hilfestufe
	var help := g.help if g and g.state == "over" and _last == level else 0
	_last = level
	g = Rules.new(_levels[level].rows, help, _levels[level].get("praise", []))
	view = LevelView.new()
	add_child(view)
	view.setup(g, level, level == _levels.size() - 1, slabs)
	_owed = 0.0
	_ended = 0.0
	flow = 0.0
	hud.lives(g.lives, true)
	_resume()


func _resume() -> void:
	playing = true
	view.steer(tilt_on)
	if _haptics:
		_haptics.start_haptic_engine()    # läuft vorab an, damit der erste Stoß nicht verspätet kommt
	hud.modulate.a = 1
	_fit_hud()
	hud.show()


func _stop() -> void:
	playing = false
	hud.hide()
	_lift()


func _finish() -> void:
	if bot.is_valid():
		return
	_stop()
	var l: Dictionary = menu.pages.levels[level]
	var lost: int = Rules.LIVES + g.got / Rules.CAPSULES_PER_BALL - g.lives
	menu.end({"won": g.state == "won", "cells": g.got, "lost": lost, "now": progress.record(_levels[level].id, g.state == "won", g.got, l.cells, lost)})


func _process(delta: float) -> void:
	if view:
		view.visible = playing or not menu or not menu.covers()
	var dt := minf(0.05, delta)
	var want := minf(1, Vector2(g.vx, g.vy).length() / 7) if playing and g.state == "play" else 0.0
	flow += (want - flow) * (1 - exp(-dt * (2.2 if want > flow else 0.8)))
	sound.update(delta, flow)
	if not playing:
		_load_ahead()
		return
	var tilt := _input_tilt()
	_owed += dt
	while _owed >= Rules.DT:
		_owed -= Rules.DT
		if bot.is_valid():
			tilt = bot.call()
		g.step(Rules.DT, tilt.x, tilt.y)
	for e in g.events:
		view.event(e)
		var off: bool = e.type == "won" and view.last
		sound.play({"type": "poweroff"} if off else {"type": "heiss"} if e.type == "charge" and e.color == "hot" else e)
		if BUZZ.has(e.type):
			_buzz(BUZZ[e.type][0], BUZZ[e.type][1], BUZZ[e.type][0] / 1000.0 + 0.05)
		if off:                                # Der Computer schaltet ab, die Anzeige geht mit aus
			create_tween().tween_property(hud, "modulate:a", 0.0, 0.6).set_delay(0.95)
	g.events.clear()
	_quiet -= dt
	if g.state == "play" and g.over > 0 and _quiet <= 0:    # an der Kante: Ticken, mit dem Überhang dichter und kräftiger
		var k := minf(1, g.over / g.tip)
		_buzz(roundi(6 + 16 * k), 0.35 + 0.65 * k, 0.15 - 0.11 * k)
	view.draw_frame(dt)
	for e in view.cues:
		sound.play(e)
	view.cues.clear()
	hud.cells(g.got, g.capsules.size())
	hud.lives(g.lives)
	if g.state == "won" or g.state == "over":
		var before := _ended
		_ended += dt
		var wait := 0.7 if g.state == "over" else 3.6 if view.last else 1.3
		if before <= wait and _ended > wait:
			_finish()


## Lädt den Anfang der Level, die vom Menü aus gleich starten können
func _load_ahead() -> void:
	var next: Array = {"levels": [menu.pages.sel - 1], "pause": [level], "end": [level, level + 1]}.get(menu.mode, []) if menu else []
	var paths := []
	for nr in next:
		if nr < _levels.size():
			var rows: Array = _levels[nr].rows
			for i in Slabs.span(rows.size() - 24, rows.size(), rows.size()):
				paths.append(Slabs.path(nr, i, tilt_on))
	slabs.hold("ahead", paths)
	if not _parts and menu and menu.mode != "start":
		for dir in ["res://art/parts/", "res://art/extra/", "res://view/shader/"]:
			for file in ResourceLoader.list_directory(dir):
				_parts.append(dir + file)
		_parts = _parts.filter(func(p): return ResourceLoader.load_threaded_request(p) == OK)


func _exit_tree() -> void:
	slabs.clear()


func _buzz(ms: int, power: float, pause: float) -> void:
	_quiet = pause
	buzzed.emit(ms, power)
	if _haptics or OS.has_feature("android"):
		Input.vibrate_handheld(ms, power)


# ---------------------------------------------------------------- Eingabe
func _unhandled_input(e: InputEvent) -> void:
	if not playing or tilt_on:
		return
	if e is InputEventScreenTouch:
		if e.pressed and _finger < 0:
			_finger = e.index
			_from = e.position
			_pull = Vector2.ZERO
			_stick.position = _from
			_stick.show()
			_stick.queue_redraw()
		elif not e.pressed and e.index == _finger:
			_lift()
	elif e is InputEventScreenDrag and e.index == _finger:
		_pull = (e.position - _from).limit_length(STICK) / STICK
		_stick.queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _stick:    # Anruf, App-Wechsel, Mitteilungszentrale
		_lift()
		if menu:
			menu.pause(false)


func _lift() -> void:
	_finger = -1
	_pull = Vector2.ZERO
	_stick.hide()


## Lage des Geräts in Grad: x zur Seite, y nach vorn. Berechnet aus der Schwerkraft
func _pose() -> Vector2:
	var v := Input.get_gravity()
	if v.length() < 0.1:
		v = Input.get_accelerometer()
	if v.length() < 0.1:
		return Vector2.INF
	v = v.normalized()
	if OS.has_feature("android"):
		v = -v
	return Vector2(rad_to_deg(asin(clampf(v.x, -1, 1))), rad_to_deg(atan2(-v.y, -v.z)))


func enable_tilt() -> bool:
	for i in 12:
		if _pose().is_finite():
			return true
		await get_tree().create_timer(0.1).timeout
	return false


func set_zero() -> void:
	var p := _pose()
	if p.is_finite():
		_zero = p


static func _curve(deg: float) -> float:
	var a := absf(deg) - DEAD
	return 0.0 if a <= 0 else signf(deg) * pow(minf(1, a / (FULL - DEAD)), 1.15)


func tilt_vec() -> Vector2:
	var p := _pose()
	if not p.is_finite():
		return Vector2.ZERO
	return Vector2(_curve(wrapf(p.x - _zero.x, -180, 180)), _curve(wrapf(p.y - _zero.y, -180, 180)))


func _input_tilt() -> Vector2:
	var v := _pull
	v.x += _key(KEY_RIGHT, KEY_D) - _key(KEY_LEFT, KEY_A)
	v.y += _key(KEY_DOWN, KEY_S) - _key(KEY_UP, KEY_W)
	if tilt_on:
		v += tilt_vec()
	return v.clamp(-Vector2.ONE, Vector2.ONE)


func _key(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
