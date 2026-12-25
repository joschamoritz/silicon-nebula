extends SceneTree
## Prüft den Spielstand: alte Fassung, Abbruch beim Schreiben, beschädigte Dateien.
## Aufruf: godot --headless --path . --script res://test/progress.gd

const FILE := "user://test-save.json"

var _bad := 0


func _init() -> void:
	_put({"": JSON.stringify({"stars": {"first-trace": [true, true, false], "open-circuit": [true, false, false], "logic-gate": [true, false, false], "jumper": [true, false, false], "crosstalk": [true, false, true]}, "sound": false, "music": true})})
	var p := Progress.new(FILE)
	_check(p.stars("crosstalk") == [true, false, true] and not p.get_option("sound"), "alter Spielstand: Sterne und Ton bleiben")
	_check(p.is_open("data-bus") and not p.is_open("push-pull"), "alter Spielstand: Data Bus bleibt offen, Push-Pull nicht")
	p.keep_open(["pick-and-place"])
	p.record("data-bus", true, 3, 9, 1)
	p = Progress.new(FILE)
	_check(p.is_open("data-bus") and p.is_open("pick-and-place") and p.stars("data-bus") == [true, false, false], "neuer Spielstand wird gelesen")
	var whole := FileAccess.get_file_as_string(FILE)
	_put({"": whole, ".new": whole.left(40)})
	_check(Progress.new(FILE).is_open("data-bus"), "Abbruch beim Schreiben")
	_put({".new": whole, ".old": "{}"})
	_check(Progress.new(FILE).is_open("data-bus"), "Abbruch vor dem Tausch")
	for bad in ["", whole.left(whole.length() - 9), "\u0000\u0000\u0000", "[1]", "{}"]:
		_put({"": bad, ".old": whole})
		p = Progress.new(FILE)
		_check(p.is_open("data-bus"), "Reserve statt beschädigter Datei (%d Zeichen)" % bad.length())
		p.set_option("music", false)
		_check(JSON.parse_string(FileAccess.get_file_as_string(FILE + ".old")) != null, "die Reserve bleibt ganz")
		_check(not Progress.new(FILE).get_option("music"), "und es wird weiter gespeichert")
	_put({})
	_check(Progress.new(FILE).stars("first-trace") == [false, false, false], "ohne Datei von vorn")
	p = Progress.new(FILE)
	_check(not p.any(), "ohne Fortschritt nichts zum Zurücksetzen")
	p.set_option("music", false)
	p.set_option("story", true)
	p.record("first-trace", true, 3, 9, 1)
	p.keep_open(["open-circuit"])
	p.close_round(500, 3)
	p.set_round({"stage": 2})
	_check(p.any(), "Fortschritt wird erkannt")
	_check(p.get_grade() == Rules.NORMAL, "Schwierigkeit: normal, solange nichts gewählt ist")
	p.set_grade(Rules.HARD)
	p.reset()
	for end in ["", ".old"]:
		p = Progress.new(FILE + end)
		_check(not p.any() and p.stars("first-trace") == [false, false, false] and not p.is_open("open-circuit") and p.get_round() == {} and p.best() == {"points": 0, "done": 0} and not p.get_option("story"), "zurückgesetzt" + end)
		_check(not p.get_option("music") and p.get_option("sound") and p.get_grade() == Rules.HARD, "Einstellungen bleiben" + end)
	_grades()
	_put({})
	print("%d Prüfungen fehlgeschlagen" % _bad if _bad else "Spielstand in Ordnung")
	quit(_bad)


## Hilfe beim ersten Einsetzen und nach zwei Verlusten: entspannt immer voll, anspruchsvoll nie, normal steigend
func _grades() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))[8].rows
	for q in [[Rules.RELAXED, 3, 3], [Rules.NORMAL, 0, 2], [Rules.HARD, 0, 0]]:
		var got := []
		for help in [0, 2]:
			var g := Rules.new(rows, help, [], q[0])
			got.append(roundi((g.pause - 1) / Rules.H_PAUSE))
		_check(got == [q[1], q[2]], "Schwierigkeit %d: Hilfe %s" % [q[0], got])
	var old := Rules.new(rows, 2, [], Rules.RELAXED)
	old.grade = Rules.HARD
	_check(old.pause > 1, "mitten im Lauf ändert sich nichts")
	old._ease()
	_check(old.pause == 1, "ab der nächsten Scheibe gilt die neue Wahl")


func _put(files: Dictionary) -> void:
	for end in ["", ".new", ".old"]:
		DirAccess.remove_absolute(FILE + end)
		if files.has(end):
			var f := FileAccess.open(FILE + end, FileAccess.WRITE)
			f.store_string(files[end])


func _check(ok: bool, what: String) -> void:
	print(("gut     " if ok else "FEHLER  ") + what)
	_bad += 0 if ok else 1
