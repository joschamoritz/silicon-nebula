extends SceneTree
## Prüft den Ablauf der Endlosrunde in der echten Szene: Verlust, Sicherung, Etappenziel, Neustart der App, Ende und Bestwert.
## Aufruf: godot --audio-driver Dummy --path . --script res://test/round.gd -- [Zielordner für Bilder]

const FILE := "user://test-round.json"

var _bad := 0
var _main: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for end in ["", ".new", ".old"]:
		DirAccess.remove_absolute(FILE + end)
	var first := Progress.new(FILE)
	for l in JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json")):
		first.record(l.id, true, 1, 20, 1)
	await _open()
	_main.play_round(true)
	_main.menu.mode = "game"
	_main.menu._board(false)
	await _wait(1.5)
	await _shot("etappe")
	var g: Rules = _main.g
	_check(_main.run != null and g.fair and g.lives == 3 and _main.playing, "Runde läuft mit drei Scheiben")
	_check(_main.round_info().open.is_empty(), "unberührte Runde gilt nicht als wartend")
	# Zelle holen, sichern, noch eine holen und verlieren
	_take(g, 0)
	await _checkpoint(g)
	_check(_main.run.lives == 3 and _main.run.points > 0, "Kontrollpunkt zählt (%d Punkte)" % _main.run.points)
	_take(g, 1)
	var had := g.got
	await _fall(g)
	_check(had == 2 and g.got == 1 and g.capsules[0].taken and not g.capsules[1].taken, "ungesicherte Zelle kommt zurück, gesicherte bleibt")
	_check(g.lives == 2 and _main.run.lives == 2 and g.help == 0, "eine Scheibe weniger, keine Hilfe")
	_check(_main.round_info().open.get("lives") == 2, "Verlust ist sofort gespeichert")
	# App beendet und neu geöffnet
	_main.queue_free()
	await _wait(0.3)
	await _open()
	var open: Dictionary = _main.round_info().open
	_check(open.get("stage") == 1 and open.get("lives") == 2, "nach Neustart wartet Etappe 1 mit zwei Scheiben")
	_main.play_round(false)
	_main.menu.mode = "game"
	await _wait(0.8)
	g = _main.g
	_check(g.lives == 2 and g.got == 0, "sie beginnt am Anfang der Etappe")
	# Ziel
	g.state = "won"
	g._emit("won")
	await _wait(2.5)
	_check(_main.menu.mode == "clear" and _main.menu.pages.run.stage == 1, "Tafel nach dem Ziel")
	await _shot("ziel")
	_check(_main.round_info().open.get("stage") == 2, "Etappe 2 wartet")
	_check(Words.EN[Menu.CAP[_main.menu._page.d.main]] == "Next", "Taste nach der Etappe heißt auf Englisch Next")
	_main.menu.press("onward")
	await _wait(1.5)
	g = _main.g
	_check(_main.playing and _main.run.stage == 1 and g.rows == _main.run.rows, "Etappe 2 läuft")
	await _shot("etappe2")
	_main.menu.pause()
	await _wait(1.2)
	_check(_main.menu.mode == "hold", "Pause zeigt die Tafel der Runde")
	_main.menu.press("resume")
	await _wait(1.2)
	_check(_main.playing, "Weiter")
	# App-Wechsel, während die Scheibe verloren geht
	g._die("fall")
	await _wait(0.1)
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var held := g.time
	await _wait(1.2)
	_check(_main.menu.mode == "hold" and not _main.playing and g.time == held and g.state != "play", "App-Wechsel im Sturz hält an")
	_main.menu.press("resume")
	await _wait(2.5)
	_check(_main.playing and g.state == "play", "danach geht es mit der nächsten Scheibe weiter")
	for i in g.lives:
		await _fall(g)
	await _wait(2.5)
	_check(_main.menu.mode == "over" and _main.round_info().open.is_empty(), "Runde zu Ende, keine wartet")
	_check(_main.progress.best().points == _main.menu.pages.run.points, "Bestwert %d" % _main.progress.best().points)
	await _shot("ende")
	_main.menu.press("anew")
	await _wait(1.5)
	_check(_main.playing and _main.run.stage == 0 and _main.g.lives == 3, "Noch einmal beginnt neu")
	await _fall(_main.g)
	_main.menu.pause()
	await _wait(1.8)
	_main.menu.press("levels")
	await _wait(1.8)
	_check(_main.menu.mode == "levels", "von der Pause zu den Leveln")
	await _shot("levels")
	_main.menu.press("round")
	await _wait(1.8)
	_check(_main.menu.mode == "round" and _main.menu.pages.round.open.lives == 2, "der Platz im Menü öffnet die wartende Runde")
	_main.menu.press("new")
	await _wait(0.3)
	_check(_main.menu.mode == "round", "Neue Runde fragt nach")
	_main.menu.press("new")
	await _wait(1.5)
	_check(_main.playing and _main.g.lives == 3, "und beginnt beim zweiten Tippen")
	_main.play(0, true)
	await _wait(0.5)
	_check(_main.run == null and not _main.g.fair, "ein Level danach ist wieder ein Level")
	print("%d Prüfungen fehlgeschlagen" % _bad if _bad else "Endlosrunde in Ordnung")
	quit(_bad)


func _open() -> void:
	_main = load("res://main.tscn").instantiate()
	_main.progress = Progress.new(FILE)
	_main.language = "de"
	root.add_child(_main)
	await _wait(0.5)
	_main.menu._intro_end()


func _take(g: Rules, nr: int) -> void:
	g.capsules[nr].taken = true
	g.got += 1


## Scheibe auf den nächsten Kontrollpunkt setzen
func _checkpoint(g: Rules) -> void:
	for y in range(g.rows.size() - 1, -1, -1):
		var x: int = g.rows[y].find("K")
		if x >= 0:
			g.x = x - 5.0
			g.y = y
			break
	await _wait(0.4)


func _fall(g: Rules) -> void:
	g._die("fall")
	await _wait(2.0)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _check(ok: bool, what: String) -> void:
	print(("gut     " if ok else "FEHLER  ") + what)
	_bad += 0 if ok else 1


func _shot(what: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], what])
