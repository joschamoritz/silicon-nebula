extends Node
## Verbindet Eingabe, Regeln, Bild und Menü. Finger, Neigung oder Pfeiltasten/WASD.

const STICK := 55.0            ## Weg des Fingers bis zur vollen Neigung
const FULL := 17.5             ## Grad: volle Neigung
const DEAD := 0.8              ## Grad: Ruhezone

const HOLD := 0.7              ## s, so lange steht das Spiel nach „Weiter“ noch still; das Menü ist nach 0,35 s weg

signal buzzed(ms: int, power: float)

var level := 0
var g: Rules
var view: LevelView
var menu: Menu
var hud: Hud
var progress: Progress
var run: Endless               ## laufende Endlosrunde, sonst null
var sound: Sound
var slabs := Slabs.new()
var _parts := []               ## Bilder und Shader der Bauteile: erst Pfade, ab dem ersten Start die Dateien selbst
var flow := 0.0                ## Tempo der Scheibe, geglättet: steuert die Musik
var playing := false:
	set(on):
		playing = on
		DisplayServer.screen_set_keep_on(on)       # beim Neigen berührt niemand den Bildschirm, im Menü darf er ausgehen
var tale := false              ## der Anfang der Geschichte läuft
var tilt_on := false
var edges := Vector2.INF       ## test/menu.gd gibt hier die sicheren Ränder vor
var bot := Callable()          ## test/shots.gd steuert hierüber, sonst leer; dann startet das Level ohne Menü
var language := ""             ## test/menu.gd gibt hier die Sprache vor
var _levels: Array
var _stage: Stage              ## Platine der nächsten Etappe
var _sum := {}                 ## Ergebnis der letzten Etappe
var _last := -1                ## Level des vorigen Laufs
var _owed := 0.0
var _finger := -1
var _from := Vector2.ZERO
var _pull := Vector2.ZERO
var _ended := 0.0
var _zero := Vector2.ZERO
var _stick: Node2D
var _feel := Feel.new()
var motor := false             ## das Gerät kann vibrieren; test/menu.gd gibt es hier vor
var _hold := 0.0               ## s, bis es nach der Pause weitergeht
var _far := false              ## mindestens ein Kontrollpunkt ist erreicht
var _theme := ""
var _haptics: Object           ## Vibrationsmotor des iPhones; iPads haben keinen


## Musik je Level: Kartenrand, Signalwege, schnelle Strecke, Speicher, Kühlung und Strom, Kern
const THEMES := ["", "", "", "signalwege", "signalwege", "signalwege", "schnell", "speicher", "speicher", "kuehlung", "kuehlung", "kuehlung", "kuehlung", "schnell", "kern", "kern"]


func _ready() -> void:
	playing = false
	_read_calm()
	Words.english = (language if language else OS.get_locale_language()) != "de"
	Slabs.english = Words.english
	RenderingServer.set_default_clear_color(Color("08090b"))
	_levels = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	if OS.has_feature("mobile"):
		get_window().content_scale_factor = DisplayServer.screen_get_scale()
	if Engine.has_singleton("AppleEmbedded") and Engine.get_singleton("AppleEmbedded").supports_haptic_engine():
		_haptics = Engine.get_singleton("AppleEmbedded")
	motor = motor or _haptics != null or OS.has_feature("android")
	progress = progress if progress else Progress.new()
	_feel.pulse.connect(_buzz)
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
	menu.ticked.connect(_buzz)
	hud.paused.connect(menu.pause)


## Godot 4.8 kennt die Einstellung auf dem iPhone nicht, dort reicht sie app/calm.cpp als Umgebungsvariable herein
func _read_calm() -> void:
	Kit.calm = DisplayServer.accessibility_should_reduce_animation() == 1 or OS.get_environment("REDUCE_MOTION") == "1"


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
		if key != "buzz":
			sound.set_option(key, on)


## Schwierigkeit, siehe Rules.grade. Im angehaltenen Level gilt sie ab der nächsten Scheibe
func set_grade(nr: int) -> void:
	progress.set_grade(nr)
	if g and not run:
		g.grade = nr


func play(nr: int, fresh: bool) -> void:
	if fresh:
		run = null
		level = nr
		begin()
	else:
		_hold = HOLD
		view.ready_up(HOLD)
		_resume()


## Ein Neubeginn würde einen Fortschritt verwerfen, das Menü fragt dann einmal nach
func at_stake() -> bool:
	return _far


## Bestwerte und die wartende Runde. Eine Runde zählt erst als offen, wenn darin etwas geschehen ist
func round_info() -> Dictionary:
	var open := progress.get_round()
	var begun: bool = open and Endless.restore(open) != null and (open.stage > 0 or open.lives < Rules.LIVES)
	return {"best": progress.best().points, "far": progress.best().done, "open": {"stage": int(open.stage) + 1, "points": int(open.points), "lives": int(open.lives)} if begun else {}}


func has_progress() -> bool:
	return progress.any()


## Alles von vorn, nur die Einstellungen bleiben. Das Menü vergisst auch, was es schon als fertig gezeigt hat
func reset_progress() -> void:
	progress.reset()
	run = null
	level = 0
	_last = -1
	_sum = {}
	menu.pages.sel = 1
	menu.pages.level = 1
	menu.pages.was = 0
	menu.pages.seen = 0
	menu.pages.closed = {}
	menu.pages.result = {}
	menu._refresh()


func run_info() -> Dictionary:
	return {"stage": run.stage + 1, "lives": run.lives}


## Neue Runde oder die gemerkte vom Anfang ihrer Etappe
func play_round(fresh: bool) -> void:
	var open := progress.get_round()
	var old := Endless.restore(open) if open else null
	if open and (fresh or not old):      # auch abgebrochen zählt, was gesichert ist
		progress.close_round(int(open.get("points", 0)), int(open.get("done", 0)))
		old = null
	if old:
		run = old
	else:
		run = Endless.new(randi())
		run.next()
	_stage = Stage.new(run)
	progress.set_round(run.state())
	begin()


func pause_game() -> bool:
	if not playing or tale or g.state in ["won", "over"]:      # auch während eine Scheibe verloren geht
		return false
	_stop()
	return true


# ---------------------------------------------------------------- Spiel
func begin() -> void:
	if _parts and _parts[0] is String:
		_parts = _parts.map(ResourceLoader.load_threaded_get)
	if view:
		view.queue_free()
	_hold = 0.0
	_far = false
	_feel.clear()
	sound.wake()
	if run:
		_open_stage()
		return
	if _tale_due():
		_open_tale()
		return
	# Wer alle Scheiben verloren hat, beginnt dasselbe Level mit der erreichten Hilfestufe
	var help := g.help if g and g.state == "over" and _last == level else 0
	_last = level
	g = Rules.new(_levels[level].rows, help, _levels[level].get("praise", []), progress.get_grade())
	view = LevelView.new()
	add_child(view)
	view.setup(g, level, level == _levels.size() - 1, slabs)
	_owed = 0.0
	_ended = 0.0
	flow = 0.0
	hud.lives(g.lives, true)
	_resume()


func _open_stage() -> void:
	g = Rules.new(run.rows)
	g.fair = true
	g.lives = run.lives
	view = LevelView.new()
	add_child(view)
	view.setup(g, 0, false, slabs, _stage)
	_last = -1
	_owed = 0.0
	_ended = 0.0
	flow = 0.0
	hud.lives(g.lives, true)
	_resume()


## Die Regeln der Runde hören bei jedem Ereignis mit. Verluste werden sofort gemerkt, damit ein Neustart sie nicht rettet
func _count(e: Dictionary) -> void:
	match e.type:
		"check": run.check(g.got)
		"fall", "shotdown", "crush":
			run.lose()
			if run.over:
				_sum = {"points": run.points, "done": run.done, "cells": run.cells, "record": progress.close_round(run.points, run.done), "best": progress.best().points}
			else:
				progress.set_round(run.state())
		"won":
			var s := run.finish(g.got)
			_sum = {"stage": run.stage + 1, "won": s.points, "parts": s.parts, "points": run.points, "cells": s.cells, "lives": run.lives, "back": s.back, "next": Endless.factor(run.streak)}
			run.next()
			_stage = Stage.new(run)
			progress.set_round(run.state())


## Der Anfang kommt einmal, vor dem ersten Lauf, und nur wenn das erste Level noch nicht geschafft ist
func _tale_due() -> bool:
	return level == 0 and not bot.is_valid() and not progress.get_option("story") and not progress.stars(_levels[0].id)[0]


## Ein Signal läuft vom Ziel des letzten Levels durch Stellen anderer Level bis zum Start des ersten
func _open_tale() -> void:
	var way := Stage.tale(_levels, tilt_on)
	g = Rules.new(way.rows)
	view = LevelView.new()
	add_child(view)
	view.setup(g, LevelView.TALE, true, slabs, way)
	_owed = 0.0
	flow = 0.0
	tale = true
	playing = true


func _run_tale(dt: float) -> void:
	_owed += dt
	while _owed >= Rules.DT:           # Bänder und Geschütze arbeiten, die Scheibe liegt still
		_owed -= Rules.DT
		g.step(Rules.DT, 0, 0)
	g.events.clear()
	view.draw_frame(dt)
	for e in view.cues:
		sound.play(e)
	view.cues.clear()
	if view.tale_t >= (LevelView.TALE_CUT if Kit.calm else LevelView.TALE_END):
		_end_tale(0.6 if Kit.calm else 0.45)


## Das letzte Bild blendet über dem Level aus
func _end_tale(secs: float) -> void:
	tale = false
	progress.set_option("story", true)
	var still := TextureRect.new()
	still.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_sibling(still)
	var fade := create_tween()
	fade.tween_property(still, "modulate:a", 0.0, secs)
	fade.tween_callback(still.queue_free)
	begin()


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
	if g.state == "won":
		sound.wake()
	if run:
		menu.end_stage("clear" if g.state == "won" else "over", _sum)
		return
	menu.end(_sum)


## Ergebnis eines Levels, sofort gesichert
func _score() -> Dictionary:
	var l: Dictionary = menu.pages.levels[level]
	var lost: int = Rules.LIVES + g.got / Rules.CAPSULES_PER_BALL - g.lives
	return {"won": g.state == "won", "cells": g.got, "lost": lost, "now": progress.record(_levels[level].id, g.state == "won", g.got, l.cells, lost)}


## Musik des Bereichs. In der Pause, auf ihren Seiten und auf der Tafel danach läuft sie weiter, im Menü die vom Kartenrand
func _music() -> String:
	if playing and not tale:
		_theme = "idle" if run else THEMES[mini(level, THEMES.size() - 1)]
	elif tale or (menu and menu.mode in ["start", "levels", "round"]):
		_theme = ""
	return _theme


func _process(delta: float) -> void:
	if view:
		view.visible = playing or not menu or not menu.covers()
	var dt := minf(0.05, delta)
	var want := minf(Sound.TOP, Vector2(g.vx, g.vy).length() / 7) if playing and g.state == "play" and _hold <= 0 else 0.0
	flow += (want - flow) * (1 - exp(-dt * (3.2 if want > flow else 1.5)))
	sound.theme(_music())
	sound.plate(g.plate_age() if playing and not tale and _hold <= 0 else -1.0)
	sound.update(delta, flow, playing)
	if not playing:
		_read_calm()             # im Lauf bleibt es, wie es war: Wer die Einstellung ändert, kommt aus der Pause zurück
		_load_ahead()
		return
	if tale:
		_run_tale(dt)
		return
	if _hold > 0:                 # nach der Pause: Alles steht, nur die Scheibe läuft an
		_hold -= dt
		view.draw_frame(0.0, dt)
		for e in view.cues:
			sound.play(e)
		view.cues.clear()
		return
	var tilt := _input_tilt()
	_owed += dt
	while _owed >= Rules.DT:
		_owed -= Rules.DT
		if bot.is_valid():
			tilt = bot.call()
		g.step(Rules.DT, tilt.x, tilt.y)
	for e in g.events:
		if run:
			_count(e)
		_far = _far or e.type == "check"
		view.event(e)
		if e.type == "drop":
			e.near = Vector2(e.x - g.x, e.y - g.y).length() < 0.8
		var off: bool = e.type == "won" and view.last
		sound.play({"type": "poweroff"} if off else {"type": "heiss"} if e.type == "charge" and e.color == "hot" else e)
		_feel.event(e)
		if e.type == "won":                   # Dem Computer geht der Strom aus, die Anzeige geht mit aus
			create_tween().tween_property(hud, "modulate:a", 0.0, 0.6).set_delay(0.95 if off else 0.45)
	g.events.clear()
	_feel.step(dt, minf(1, g.over / g.tip) if g.state == "play" else 0.0)
	view.draw_frame(dt)
	for e in view.cues:
		sound.play(e)
		_feel.event(e)
	view.cues.clear()
	hud.cells(g.got, g.capsules.size())
	hud.rate(Endless.factor(run.streak) if run else 0.0)
	hud.lives(g.lives)
	if g.state == "won" or g.state == "over":
		var before := _ended
		if before == 0 and not run and not bot.is_valid():      # schon jetzt, nicht erst mit der Tafel: Wer die App gleich beendet, behält den Sieg
			_sum = _score()
		_ended += dt
		var wait := 0.7 if g.state == "over" else 3.6 if view.last else 2.0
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
			if nr == 0 and not progress.get_option("story"):
				for p in Stage.tale(_levels, tilt_on).pieces:
					if p.cut.position.y < 24:
						paths.append(p.path)
	if run and menu and menu.mode == "clear":
		for p in _stage.pieces:
			if p.cut.end.y > run.rows.size() - 24:
				paths.append(p.path)
	slabs.hold("ahead", paths)
	if not _parts and menu and menu.mode != "start":
		for dir in ["res://art/parts/", "res://art/extra/", "res://view/shader/"]:
			for file in ResourceLoader.list_directory(dir):
				_parts.append(dir + file)
		_parts = _parts.filter(func(p): return ResourceLoader.load_threaded_request(p) == OK)


func _exit_tree() -> void:
	slabs.clear()


func _buzz(ms: int, power: float) -> void:
	buzzed.emit(ms, power)
	if (_haptics or OS.has_feature("android")) and progress.get_option("buzz"):
		Input.vibrate_handheld(ms, power)


# ---------------------------------------------------------------- Eingabe
func _unhandled_input(e: InputEvent) -> void:
	if tale and view.tale_t > 0.3 and (e is InputEventScreenTouch or e is InputEventKey or e is InputEventMouseButton) and e.pressed:
		_end_tale(0.45)
		return
	if not playing or tale or tilt_on:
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
