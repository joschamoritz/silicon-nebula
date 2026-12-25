extends SceneTree
## Bedienungshilfen: Jede Taste jeder Seite ist mindestens 44 x 44 Punkte groß, hat für Bildschirmleser Namen, Rolle und Zustand
## und lässt sich darüber auslösen. „Bewegung reduzieren“ wirkt auch, wenn es erst im Betrieb eingeschaltet wird.
## Aufruf: godot --audio-driver Dummy --path . --script res://test/voice.gd [-- offen: Fenster bleibt für einen echten Bildschirmleser stehen]

const FILE := "user://test-voice.json"
## Breite, Höhe, sichere Ränder: iPhone SE 1 bis Pro Max, dazu ein iPad
const SIZES := [[320, 568, 20, 0], [375, 667, 20, 0], [375, 812, 50, 34], [402, 874, 62, 34], [440, 956, 62, 34], [820, 1180, 24, 20]]

var _bad := 0
var _main: Node
var _menu: Menu
var _voice: Voice


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.set_environment("REDUCE_MOTION", "")
	for end in ["", ".new", ".old"]:
		DirAccess.remove_absolute(FILE + end)
	_main = load("res://main.tscn").instantiate()
	_main.progress = Progress.new(FILE)
	_main.language = "en"
	_main.edges = Vector2(20, 0)
	var levels: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	for i in 3:
		_main.progress.record(levels[i].id, true, 99 if i == 0 else 1, 20, 1)
	root.size = Vector2i(320, 568)
	root.add_child(_main)
	_menu = _main.menu
	_voice = _menu.get_children().filter(func(n): return n is Voice)[0]
	await _wait(0.3)
	_check(_menu.get_child(0) == _voice, "Beschreibung liegt vor allem Gezeichneten, sonst findet der Bildschirmleser sie nicht")
	_check(_names() == ["Silicon Nebula"], "Karte ist eine Taste %s" % [_names()])
	if OS.get_cmdline_user_args().has("offen"):
		_menu._intro_end()
		return
	_calm(true)
	await _wait(0.1)
	_check(Kit.calm, "ruhige Bewegung im laufenden Menü eingeschaltet")
	_menu._intro_end()
	_part("card").act.call()
	await _wait(1.0)
	_check(_menu.mode == "setup", "Karte per Bildschirmleser eingesteckt")
	for s in SIZES:
		root.size = Vector2i(s[0], s[1])
		_main.edges = Vector2(s[2], s[3])
		await _wait(0.15)
		_pages(s)
	root.size = Vector2i(320, 568)
	_main.edges = Vector2(20, 0)
	await _wait(0.1)
	await _use()
	var open := Words.missing.filter(func(q): return not q.contains("github.io") and not q.ends_with(" entries") and not q.ends_with(" cleared") and not [" sections", " cells"].any(func(w): return q.ends_with(w)) and not q.begins_with("Streak") and q != "Idle Loop")
	_check(open.is_empty(), "alle Texte übersetzt %s" % [open])
	print("%d Prüfungen fehlgeschlagen" % _bad if _bad else "Bedienungshilfen in Ordnung")
	quit(_bad)


func _pages(s: Array) -> void:
	var pages := _menu.pages
	var small := []
	var mute := []
	var lost := []
	for tilt in [false, true]:
		_main.tilt_on = tilt
		for m in ["setup", "none", "zero", "levels", "settings", "grade", "reset", "pause", "end", "round", "hold", "clear", "over", "info", "parts", "text"]:
			pages.level = 1
			pages.text = "0"
			pages.text_from = "parts"
			pages.result = {"won": true, "cells": 9, "lost": 1, "now": [true, false, false]}
			pages.run = {"stage": 2, "lives": 2, "won": 300, "parts": 2, "points": 1300, "cells": 4, "back": false, "next": 1.4, "done": 7, "record": true, "best": 1300}
			_menu.show_page(m, true)
			var parts := _voice.parts()
			for o in _menu._page.d.items:
				if minf(o.r.size.x, o.r.size.y) < 44:
					small.append([m, o.id, o.r.size])
				if not parts.any(func(q): return q.id == m + "/" + ("disc" if o.id == _menu._page.d.main and not o.texts and o.id != "start" else o.id) and q.has("act")):
					lost.append([m, o.id])
			for q in parts:
				if q.name.strip_edges() == "" or not q.r.has_area():
					mute.append([m, q.id])
			if parts.any(func(a): return parts.filter(func(b): return a.id == b.id).size() > 1) or not parts[0].has("live"):
				lost.append([m, "Kennung doppelt oder Name der Seite fehlt"])
	_check(small.is_empty(), "%d x %d: Tasten mindestens 44 x 44 %s" % [s[0], s[1], small])
	_check(mute.is_empty() and lost.is_empty(), "%d x %d: jede Taste ist benannt und auslösbar %s %s" % [s[0], s[1], mute, lost])
	_check(minf(_main.hud.key_area().size.x, _main.hud.key_area().size.y) >= 44, "Pausentaste")
	_main.tilt_on = false


func _use() -> void:
	_menu.show_page("levels", true)
	_check(_part("L1").name.ends_with(", Goal reached, All cells") and _part("L1").role == AccessibilityServer.ROLE_RADIO_BUTTON, "Level nennt die erreichten Ziele: " + _part("L1").name)
	_check(_part("L9").off and _part("L9").more == "Unlocks after level 8" and not _part("L4").has("off"), "gesperrte Level sind als gesperrt gemeldet")
	_check(_part("round").off, "Endlosrunde auch")
	_part("L2").act.call()
	await _wait(0.2)
	_check(_menu.pages.sel == 2 and _part("L2").on and not _part("L1").on, "Auswahl wird gemeldet")
	_part("L9").act.call()
	_check(_part("answer").name == "Unlocks after level 8" and _part("answer").live == AccessibilityServer.LIVE_ASSERTIVE, "Antwort wird vorgelesen")
	_menu.show_page("settings", true)
	var was: bool = _part("music").on
	_part("music").act.call()
	_check(_part("music").on != was and _part("music").role == AccessibilityServer.ROLE_CHECK_BUTTON, "Schalter meldet seinen Zustand")
	_part("music").act.call()
	_menu.show_page("end", true)
	_check(_names().has("Goal reached") and not _names().has("No disc lost") and _names().has("1 disc lost"), "Ergebnis wird gelesen %s" % [_names()])
	_menu.show_page("parts", true)
	var rows := _voice.parts().filter(func(o): return o.has("see"))
	_check(rows.size() == Licenses.parts().size() and rows[5].name.contains(", "), "Lizenzliste: %s" % rows[5].name)
	rows[40].see.call()
	_check(_menu._page.read.at > 0, "Liste rollt zur vorgelesenen Zeile")
	# Spiel: Zellen und Pause. Eine Änderung in der Pause gilt nach dem Fortsetzen
	_main.progress.set_option("story", true)
	_calm(false)
	await _wait(0.2)
	_check(not Kit.calm, "ruhige Bewegung wieder aus")
	_menu.pages.level = 1 + range(_main._levels.size()).filter(func(i): return Rules.new(_main._levels[i].rows).fans.size() > 0)[0]
	_menu._play(true)
	await _wait(1.2)
	_check(_part("cells").name.begins_with("Cells 0/"), "im Spiel: %s" % [_names()])
	_calm(true)
	await _wait(0.2)
	_check(not Kit.calm, "im Lauf ändert sich nichts")
	_part("pause").act.call()
	await _wait(1.0)
	_check(_menu.mode == "pause" and Kit.calm, "Pause per Bildschirmleser, danach gilt ruhige Bewegung")
	_part("disc").act.call()
	await _wait(0.6)
	var fans: Array = _main.view._air._fans if _main.view._air else []
	_check(_main.playing and fans.size() > 0 and fans.all(func(r): return r.air.shader.get_shader_parameter("still") == 1.0), "auch für den Wind im laufenden Level (%d Lüfter)" % fans.size())


func _calm(on: bool) -> void:
	OS.set_environment("REDUCE_MOTION", "1" if on else "0")


func _part(id: String) -> Dictionary:
	for o in _voice.parts():
		if o.id == _menu.mode + "/" + id:
			return o
	_check(false, "%s fehlt auf %s" % [id, _menu.mode])
	return {}


func _names() -> Array:
	return _voice.parts().map(func(o): return o.name)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _check(ok: bool, what: String) -> void:
	print(("gut     " if ok else "FEHLER  ") + what)
	_bad += 0 if ok else 1
