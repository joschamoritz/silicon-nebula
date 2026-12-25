extends SceneTree
## Bedient das Menü mit echten Berührungen, prüft jeden Schritt und speichert Bilder.
## Aufruf: godot --path . --script res://test/menu.gd -- <Zielordner> [Breite Höhe Faktor [Rand oben, Rand unten in Punkten [Sprache]]]

const FILE := "user://test-progress.json"

var _dir := ""
var _main: Node
var _menu: Menu
var _scale := 1.0
var _nr := 0
var _bad := 0
var _start := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	var size := Vector2i(390, 844)
	if args.size() > 3:
		size = Vector2i(int(args[1]), int(args[2]))
		_scale = float(args[3])
	for end in ["", ".new", ".old"]:
		DirAccess.remove_absolute(FILE + end)
	_run.call_deferred(size)


func _run(size: Vector2i) -> void:
	# Eigenes Fenster in Zielgröße: Der Bildschirm ist kleiner als ein iPhone in Gerätepixeln
	root.size = size
	root.content_scale_factor = _scale
	await process_frame
	_main = load("res://main.tscn").instantiate()
	var args := OS.get_cmdline_user_args()
	if args.size() > 5:
		_main.edges = Vector2(float(args[4]), float(args[5]))
	_main.language = args[6] if args.size() > 6 else "de"
	print("Fenster %s, Fläche %s" % [root.size, root.get_visible_rect().size])
	_main.progress = Progress.new(FILE)
	var levels: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	for i in 6:
		_main.progress.record(levels[i].id, true, 99 if i < 3 else 1, 20, i % 2)
	root.add_child(_main)
	_menu = _main.menu
	await process_frame
	await _shot("start")
	if not Kit.calm:
		await _wait(0.5)
		_check(_menu._intro > 0 and _menu._intro < Menu.T.end, "Start läuft (%.2f)" % _menu._intro)
		await _shot("entsteht")
		await _tap(Vector2(_menu.stage.size.x / 2, _menu._card.position.y + 100))
		await _wait(0.8)
		_check(_menu._intro < 0 and _menu.mode == "start" and not _menu.busy, "Tipp kürzt den Start ab und steckt die Karte nicht ein")
		await _wait(1.0)
		_check(_menu._live > 0.05 and _menu._dip > 1, "Karte senkt sich zum Steckplatz (%.1f)" % _menu._dip)
		await _wait(1.2)
	else:
		await _wait(0.6)
	await _shot("karte")
	_check(_menu._card_rec.size() > 0, "Bahnen für Signale auf der Karte")
	await _tap(Vector2(_menu.stage.size.x / 2, _menu._card.position.y + 100))
	await _wait(1.0)
	await _shot("fahrt")
	await _wait(1.2)
	await _expect("setup")
	_start = _menu._col + 1
	await _press("tilt")
	await _expect("none")
	await _press("finger")
	await _expect("levels")
	await _press("L9")
	await _shot("gesperrt")
	await _press("round")
	_check(_menu.mode == "levels", "Endlosrunde ist vor dem letzten Level zu")
	await _press("L4")
	_check(_menu.pages.sel == 4, "Level 4 gewählt")
	await _shot("signalwege")
	for n in [1, 7]:
		await _press("L%d" % n)
		await _shot("zone")
	_check(_menu.pages.up_next() == 7 and _menu.pages.fresh() == 0, "Level 7 ist als Nächstes dran")
	_main.progress.record(levels[6].id, true, 1, 20, 0)
	_menu.pages.level = 7
	_menu.pages.result = {"won": true}
	await _tap(_spot("set"))
	await _wait(1.8)
	_menu._act("levels")
	_check(_menu.pages.sel == 8, "neu geöffnetes Level 8 ist gewählt")
	for t in [0.3, 0.6, 0.5]:
		await _wait(t)
		await _shot("zuendet")
	await _wait(1.0)
	await _press("L4")
	await _press("set")
	await _expect("settings")
	await _press("music")
	_check(not _main.progress.get_option("music"), "Musik aus")
	_check(not _menu._page.d.items.any(func(o): return o.id == "buzz"), "ohne Vibrationsmotor kein Schalter")
	_main.motor = true
	_menu.show_page("settings", true)
	await _wait(0.5)
	_menu.press("buzz")
	_check(not Progress.new(FILE).get_option("buzz"), "Vibration aus")
	_menu.press("buzz")
	await _wait(0.8)
	_check(Progress.new(FILE).get_option("buzz"), "Vibration an")
	await _shot("vibration")
	_main.motor = false
	_menu.show_page("settings", true)
	await _wait(0.5)
	await _wait(0.4)
	await _shot("musik-aus")
	await _press("info")
	await _expect("info")
	await _press("support")
	_check(_menu.mode == "info", "Link ohne Adresse öffnet nichts")
	await _press("parts")
	await _expect("parts")
	var read: Reader = _menu._page.read
	var mid := read.rect.get_center()
	_check(Licenses.parts().size() == 104, "104 Komponenten")
	await _swipe(mid + Vector2(0, 150), mid - Vector2(0, 150))
	await _wait(4.0)
	_check(_menu.mode == "parts" and read.at > 250, "Wischen rollt und löst nichts aus (%d)" % read.at)
	var kept := read.at
	var nr := read.row(mid)
	await _tap(mid)
	await _wait(1.8)
	_check(_menu.pages.text == str(nr), "Zeile %d geöffnet: %s" % [nr, Licenses.parts()[nr].n])
	await _expect("text")
	await _back("parts")
	_check(absf(_menu._page.read.at - kept) < 1, "Liste steht an derselben Stelle")
	read = _menu._page.read
	await _swipe(read.ball(), Vector2(read.rail.x, read.rail.z + 40))
	_check(read.at == read.most, "Kugel ans Ende gezogen")
	await _wait(0.2)
	await _shot("listenende")
	await _back("info")
	await _press("godot")
	await _expect("text")
	await _back("info")
	await _press("sora")
	await _expect("text")
	await _back("info")
	await _back("settings")
	await _back("levels")
	_check(_menu._col == 1 + _start, "Rückweg endet am Ausgang")
	_ports()
	# Leitung vom Lüfter zu Level 2 ziehen
	var a: Vector2 = _menu._disc.position
	var b := _spot("L2")
	_touch(a, true)
	for i in 12:
		_drag(a.lerp(b, (i + 1) / 12.0))
		await process_frame
	await _shot("ziehen")
	_touch(b, false)
	await _wait(1.6)
	_check(_menu.mode == "game" and _main.level == 1 and _main.playing, "Level 2 läuft")
	await _shot("spiel")
	var t: float = _main.g.time
	_touch(Vector2(root.get_visible_rect().size.x - 30, _main.hud.top + 26) - _menu.stage.position, true)
	await _wait(0.08)
	await _shot("taste")
	_touch(Vector2(root.get_visible_rect().size.x - 30, _main.hud.top + 26) - _menu.stage.position, false)
	await _wait(1.6)
	await _expect("pause")
	var held: float = _main.g.time
	await _wait(0.3)
	_check(held > t and _main.g.time == held, "Pause hält die Zeit an")
	await _press("play")
	_check(_main.playing and _main.g.time > held, "Weiter läuft weiter (%s, %.3f nach %.3f, Seite %s)" % [_main.playing, _main.g.time, held, _menu.mode])
	await _leave()
	_check(_menu.mode == "pause" and not _main.playing, "App-Wechsel hält das Spiel an")
	await _leave()
	_check(_menu.mode == "pause", "App-Wechsel im Menü ändert nichts")
	await _center_in("pause")
	_check(not _main.at_stake(), "vor dem ersten Kontrollpunkt fragt die Pause nicht nach")
	_main._far = true
	for id in ["again", "levels"]:
		_menu.press(id)
		await _wait(0.3)
		_check(_menu.mode == "pause" and _menu._sure == id, "erst nachfragen: " + id)
	await _shot("wirklich")
	_main._far = false
	held = _main.g.time
	_menu.press("play")
	while _menu.mode != "game":
		await process_frame
	await _wait(0.3)
	_check(_main.playing and _main.g.time == held, "nach „Weiter“ steht das Spiel kurz")
	await _wait(1.0)
	_check(_main.g.time > held, "und läuft dann weiter")
	await _leave()
	await _wait(1.0)
	var rim: Vector2 = _main.edges
	_main.edges = Vector2(47, 20)
	await _press("play")
	_check(_main.playing and _main.hud.top == 47, "Anzeige folgt dem sicheren Rand")
	_main.edges = rim
	_main.hud.resized.emit()
	_check(_main.hud.top == _main.safe_edges().x, "auch bei Größenänderung")
	_touch(_main.hud.key_area().get_center() - _menu.stage.position, true)
	await _wait(0.1)
	_main.g.state = "won"
	_main.g.got = 12
	await _wait(0.1)
	_check(Progress.new(FILE).stars(_main._levels[1].id)[0], "der Sieg ist sofort gesichert")
	await _wait(3.2)
	await _expect("end")
	_touch(_main.hud.key_area().get_center() - _menu.stage.position, false)
	_check(_main.hud._finger == -1, "die Pausentaste hält keinen Finger fest")
	await _press("next")
	_check(_main.playing and _main.level == 2, "Level 3 läuft")
	for tilt in [true, false]:
		_main.tilt_on = tilt
		if tilt:
			_main.play(0, true)
		else:
			_main.pause_game()
			_main.play(0, false)                 # in der Pause umgeschaltet
		await _wait(1.5)
		_check(_main.slabs._slabs.keys().any(func(p): return p.contains("tilt")) == tilt, "Aufdruck nennt " + ("Neigen" if tilt else "Finger"))
		await _shot("aufdruck")
	_main.play(2, true)
	await _wait(0.2)
	_main.g.lives = 0
	_main.g.state = "over"
	await _wait(2.6)
	await _expect("end")
	_menu.pages.level = 16
	_main.level = 14
	_menu.end({"won": true, "cells": 27, "lost": 1, "now": [true, true, false]})
	await _wait(1.4)
	await _shot("aus")
	_main.run = null
	_menu.pages.run = {"stage": 3, "lives": 2}
	await _center_in("hold")
	# Erster Start: Der Lüfter setzt erst, ein schneller zweiter Tipp verlässt die Seite nicht
	Input.set_gravity(Vector3(3, -5, -6))
	_menu.show_page("setup")
	await _wait(1.0)
	_menu.press("tilt")
	await _wait(2.0)
	await _expect("zero")
	_menu.press(_menu._page.d.main)
	await _wait(0.1)
	_menu.press(_menu._page.d.main)
	await _shot("rollt")
	_check(_menu.mode == "zero" and _main.tilt_vec() == Vector2.ZERO, "Setzen bleibt auf der Seite")
	await _wait(0.5)
	await _shot("gesetzt")
	Input.set_gravity(Vector3(-3, -4, -7))
	await _wait(1.6)
	_check(_main.tilt_vec().length() > 0.3, "die Kugel folgt der Neigung")
	await _shot("neu-setzen")
	await _tap(_spot("zero"))
	await _wait(0.6)
	_check(_menu.mode == "zero" and _main.tilt_vec() == Vector2.ZERO, "Setzen geht noch einmal")
	_menu.press(_menu._page.d.main)
	await _wait(1.8)
	await _expect("levels")
	_menu.press("set")
	await _wait(1.8)
	await _press("rezero")
	await _expect("zero")
	_check(_menu._page.d.main == "done", "aus den Einstellungen führt der Lüfter zurück")
	_menu.press("done")
	await _wait(1.8)
	await _expect("settings")
	_main.tilt_on = false
	_menu.show_page("levels")
	await _wait(1.4)
	# Speicher und das letzte Level werden fertig: jeder Ablauf läuft genau einmal
	_menu.show_page("levels")
	_check(_menu._page.d.tones.is_empty(), "nichts Neues, kein Ablauf")
	_main.progress.keep_open(levels.map(func(l): return l.id))
	for i in range(6, 9):
		_main.progress.record(levels[i].id, true, 99, 20, 0)
	_menu.show_page("levels")
	_check(_menu._page.d.tones.size() == 2 and _menu.pages.closed.rows == [0, 1, 2], "volle Lötstellen und Speicher sind neu %s" % [_menu._page.d.tones])
	for step in [0.75, 0.6, 0.5, 1.6]:
		await _wait(step)
		await _shot("reihe")
	for i in range(9, 16):
		_main.progress.record(levels[i].id, true, 1, 20, 1)
	_menu.show_page("levels")
	_check(_menu._page.d.tones.size() == 2 and _menu.pages.closed.loop and _menu.pages.closed.rows.size() == 5, "Endlosrunde und die letzten Zonen sind neu %s" % [_menu._page.d.tones])
	for step in [0.5, 0.6, 0.9, 1.5]:
		await _wait(step)
		await _shot("rundum")
	await _press("L2")
	_check(_menu._page.d.tones.is_empty(), "danach steht alles still")
	await _shot("fertig")
	await _grade()
	await _reset()
	var open := Words.missing.filter(func(q): return not q.contains("github.io") and not q.ends_with(" entries"))
	_check(open.is_empty(), "alle Texte übersetzt %s" % [open])
	print("%d Prüfungen fehlgeschlagen" % _bad if _bad else "Menü in Ordnung")
	quit(_bad)


## Schwierigkeit: gilt beim nächsten Start, im angehaltenen Level ab der nächsten Scheibe, nie in der Endlosrunde
func _grade() -> void:
	_main.progress.set_option("story", true)
	_menu.show_page("levels", true)
	await _wait(1.0)
	await _press("set")
	await _press("grade")
	await _expect("grade")
	_check(_menu.pages.grade == Rules.NORMAL, "Vorgabe ist normal")
	await _press("g0")
	await _shot("entspannt")
	_check(Progress.new(FILE).get_grade() == Rules.RELAXED, "Entspannt ist gespeichert")
	await _back("settings")
	await _back("levels")
	_menu.press("start")
	await _wait(2.5)
	_check(_menu.mode == "game" and _main.g.grade == Rules.RELAXED and _main.g.pause > 1.2, "Level läuft mit voller Hilfe")
	_menu.pause()
	await _wait(1.5)
	await _press("set")
	await _press("grade")
	await _press("g2")
	await _shot("anspruchsvoll")
	_check(_main.g.grade == Rules.HARD and _main.g.pause > 1.2, "im Lauf erst ab der nächsten Scheibe")
	await _back("settings")
	await _back("pause")
	_main.run = Endless.new(7)
	_main.set_grade(Rules.RELAXED)
	_check(_main.g.grade == Rules.HARD, "eine Endlosrunde bleibt unberührt")
	_main.run = null
	_main.set_grade(Rules.HARD)


## Alles von vorn: aus der Pause nicht, ein Doppeltipp löscht nichts, erst der bestätigte Tipp
func _reset() -> void:
	_main.progress.close_round(2079, 7)
	_main.progress.set_option("music", false)
	_menu._back_to = "pause"
	_menu.show_page("settings", true)
	_check(not _menu._page.d.items.any(func(o): return o.id == "reset"), "aus der Pause kein Zurücksetzen")
	_menu.show_page("levels", true)
	await _wait(1.0)
	await _press("set")
	await _press("reset")
	await _expect("reset")
	await _tap(_spot("wipe"))
	await _wait(0.1)
	await _tap(_spot("wipe"))
	await _wait(0.4)
	_check(_main.has_progress() and _menu._sure == "wipe", "Doppeltipp fragt nur nach")
	await _shot("nachfrage")
	await _back("settings")
	_check(_main.has_progress(), "Zurück löscht nichts")
	await _press("reset")
	await _tap(_spot("wipe"))
	await _wait(0.9)
	await _tap(_spot("wipe"))
	await _wait(0.9)
	await _shot("loeschen")
	await _wait(2.0)
	await _shot("geloescht")
	var disk := Progress.new(FILE)
	_check(_menu.mode == "reset" and not _main.has_progress() and not disk.any() and not disk.get_option("story"), "gelöscht, auch auf dem Gerät")
	_check(not disk.get_option("music") and disk.get_option("sound") and disk.get_grade() == Rules.HARD, "Einstellungen bleiben")
	await _back("settings")
	_check(not _menu._page.d.items.any(func(o): return o.id == "reset"), "danach fehlt die Taste")
	await _back("levels")
	_check(_menu.pages.levels.filter(func(l): return l.open).size() == 1 and _menu.pages.sel == 1 and _menu.pages.up_next() == 1 and not _menu.pages.loop_open(), "nur Level 1 ist offen")
	_check(_main._tale_due(), "der Anfang läuft wieder")
	await _shot("von-vorn")


## Stockt der Rechner, zählt das Bild nur ein Zehntel: Sonst wäre die Zeit um, bevor eine Berührung verarbeitet ist
func _wait(sec: float) -> void:
	while sec > 0:
		await process_frame
		sec -= minf(root.get_process_delta_time(), 0.1)


func _check(ok: bool, what: String) -> void:
	print(("gut     " if ok else "FEHLER  ") + what)
	_bad += 0 if ok else 1


## Nullpunkt in der Pause: ein Tipp setzt ihn, die Seite bleibt offen
func _center_in(m: String) -> void:
	_menu.show_page(m)
	_check(not _menu._page.d.items.any(func(o): return o.id == "zero"), "ohne Neigen keine Taste „Nullpunkt“")
	Input.set_gravity(Vector3(3, -4, -7))
	_main._zero = Vector2.ZERO
	_main.tilt_on = true
	_menu.show_page(m)
	await _wait(1.5)
	_check(_main.tilt_vec().length() > 0.3, "die Lage ist verschoben %s" % _main.tilt_vec())
	await _shot(m + "-schief")
	await _tap(_spot("zero"))
	await _wait(0.6)
	_check(_menu.mode == m and _main.tilt_vec() == Vector2.ZERO, "Nullpunkt sitzt, die Seite bleibt offen: " + m)
	await _shot(m + "-gesetzt")
	Input.set_gravity(Vector3.ZERO)
	_main.tilt_on = false
	_menu.show_page(m)
	await _wait(1.0)


## Anruf oder App-Wechsel
func _leave() -> void:
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait(1.8)


func _expect(m: String) -> void:
	_check(_menu._page == null or _menu._page.sigs.size() < 4, "höchstens drei Signale")
	for i in 30:                 # große Bildschirme sind am Rechner langsam
		if _menu.mode == m:
			break
		await _wait(0.1)
	_check(_menu.mode == m, "Seite %s%s" % [m, "" if _menu.mode == m else ", offen ist " + _menu.mode])
	await _shot(m)


func _spot(id: String) -> Vector2:
	for o in _menu._page.d.items:
		if o.id == id:
			return o.r.get_center()
	_check(false, "Taste %s fehlt" % id)
	return Vector2.ZERO


func _press(id: String) -> void:
	await _tap(_spot(id))
	await _wait(1.8)


func _back(to: String) -> void:
	_menu.press("back")
	await _wait(1.6)
	_check(_menu.mode == to, "zurück zu " + to)


func _swipe(a: Vector2, b: Vector2) -> void:
	_touch(a, true)
	for i in 12:
		await process_frame
		_drag(a.lerp(b, (i + 1) / 12.0))
	await process_frame
	_touch(b, false)


## Was auf einer Seite rechts hinausläuft, muss auf der nächsten links auf gleicher Höhe ankommen
func _ports() -> void:
	var pages := _menu.pages
	var was := [pages.text, pages.text_from]
	pages.result = {"won": true, "cells": 9, "lost": 1, "now": [true, false, false]}
	for q in [["setup", "x-tilt", "zero"], ["setup", "x-finger", "levels"], ["setup", "x-tilt", "none"], ["none", "x-finger", "levels"], ["zero", "x-ready", "levels"],
			["zero", "x-done", "settings"], ["levels", "x-set", "settings"], ["pause", "x-set", "settings"], ["end", "x-levels", "levels"], ["settings", "x-info", "info"], ["settings", "x-grade", "grade"], ["settings", "x-reset", "reset"],
			["info", "x-parts", "parts"], ["info", "x-godot", "text"], ["info", "x-sora", "text"], ["parts", "x-c", "text"]]:
		pages.text = "0" if q[0] == "parts" else "godot"
		pages.text_from = q[0]
		pages.zero_out = q[1].trim_prefix("x-")
		var ends: Array = pages.build(q[0]).wires.filter(func(w): return w.id == q[1]).map(func(w): return w.p[-1])
		var starts: Array = pages.build(q[2]).wires.filter(func(w): return w.id == "in").map(func(w): return w.p[0])
		_check(ends.size() == 1 and ends[0].x == pages.vw + 8 and starts.any(func(v): return v.x == -8 and absf(v.y - ends[0].y) < 0.01), "Naht %s > %s" % [q[0], q[2]])
	pages.text = was[0]
	pages.text_from = was[1]


func _tap(p: Vector2) -> void:
	_touch(p, true)
	await process_frame
	await process_frame
	_touch(p, false)


func _touch(p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = (p + _menu.stage.position) * _scale
	e.pressed = on
	Input.parse_input_event(e)


func _drag(p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.position = (p + _menu.stage.position) * _scale
	Input.parse_input_event(e)


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	_nr += 1
	root.get_texture().get_image().save_png("%s/%02d-%s.png" % [_dir, _nr, what])
