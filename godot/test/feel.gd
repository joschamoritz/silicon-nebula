extends SceneTree
## Prüft die Vibration: Stärke der Stöße, Vorrang, und dass sie in den aufgezeichneten Läufen nicht zur Dauerberieselung wird.
## Aufruf: godot --headless --path . --script res://test/feel.gd

var _bad := 0
var _got := []


func _init() -> void:
	var f := _new()
	f.event({"type": "bump", "force": 2.1})
	f.step(1.0, 0.0)
	f.event({"type": "bump", "force": 9.0})
	_check(_got.size() == 2 and _got[0][1] < 0.4 and _got[1] == [30, 1.0], "harter Stoß ist stärker als leichter")
	f.event({"type": "nudge"})
	_check(_got.size() == 2, "Schwächeres geht im Stärkeren unter")
	f = _new()
	f.event({"type": "crack"})
	f.event({"type": "shotdown"})
	_check(_got.size() == 2, "Stärkeres kommt durch")
	f = _new()
	f.event({"type": "charge"})
	_check(_got.size() == 1, "Ladung: erster Schlag")
	for i in 12:
		f.step(1 / 60.0, 0.0)
	_check(_got.size() == 2, "Ladung: zweiter Schlag")
	f = _new()
	f.event({"type": "unlock"})
	_check(_got.is_empty(), "Riegel: erst still")
	f.step(Rules.B_UNLOCK + 0.01, 0.0)
	_check(_got == [[60, 1.0]], "Riegel: Schlag, wenn er offen ist")
	f = _new()
	f.event({"type": "charge"})
	f.clear()
	f.step(1.0, 0.0)
	_check(_got.size() == 1, "nach einem Neustart kommt nichts nach")
	_runs()
	print("Vibration in Ordnung" if _bad == 0 else "%d FEHLER" % _bad)
	quit(_bad)


func _runs() -> void:
	var levels: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	var time := 0.0
	var on := 0.0
	var most := 0
	var all := 0
	for run in JSON.parse_string(FileAccess.get_file_as_string("res://data/traces.json")):
		var g := Rules.new(levels[int(run.level)].rows, 0, levels[int(run.level)].praise)
		g.lives = int(run.get("lives", g.lives))
		if run.has("place"):
			g.x = run.place[0]
			g.y = run.place[1]
		var f := _new()
		var secs := {}
		for part in run.input:
			for i in int(part[0]):
				g.step(Rules.DT, part[1], part[2])
				time += Rules.DT
				var had := _got.size()
				for e in g.events:
					f.event(e)
				g.events.clear()
				f.step(Rules.DT, 0.0)
				if _got.size() > had:
					secs[int(time)] = secs.get(int(time), 0) + _got.size() - had
		for p in _got:
			on += p[0] / 1000.0
		all += _got.size()
		most = maxi(most, secs.values().max() if secs else 0)
	print("ohne Kante: %.0f Schläge je Minute, %.1f %% der Zeit, höchstens %d in einer Sekunde" % [all / time * 60, on / time * 100, most])
	_check(on / time < 0.05 and most <= 10, "bleibt sparsam")


func _new() -> Feel:
	_got = []
	var f := Feel.new()
	f.pulse.connect(func(ms, power): _got.append([ms, power]))
	return f


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["gut   " if ok else "FEHLER", what])
	if not ok:
		_bad += 1
