extends SceneTree
## Spielt aufgezeichnete Vergleichsläufe nach und vergleicht jeden Zwischenstand.
## Aufruf: godot --headless --path . --script res://test/parity.gd

const NEAR := 1e-4

func _init() -> void:
	var levels: Array = _read("res://data/levels.json")
	var bad := 0
	var worst := 0.0
	var steps := 0
	var spent := 0
	for run in _read("res://data/traces.json"):
		var g := Rules.new(levels[int(run.level)].rows)
		if run.has("place"):
			g.x = run.place[0]
			g.y = run.place[1]
		var seen := {}
		var n := 0
		var fault := ""
		var begun := Time.get_ticks_usec()
		for part in run.input:
			for i in int(part[0]):
				g.step(Rules.DT, part[1], part[2])
				n += 1
				if n % 60 == 0 and fault == "":
					var mark: Array = run.marks[n / 60 - 1]
					var now := _state(g)
					for k in now.size():
						if now[k] is String:
							if now[k] != mark[k]:
								fault = "Schritt %d, Wert %d: %s statt %s" % [n, k, now[k], mark[k]]
						else:
							var off := absf(now[k] - mark[k])
							worst = maxf(worst, off)
							if off > NEAR:
								fault = "Schritt %d, Wert %d: %s statt %s" % [n, k, now[k], mark[k]]
			for e in g.events:
				seen[e.type] = seen.get(e.type, 0) + 1
			g.events.clear()
		spent += Time.get_ticks_usec() - begun
		steps += n
		if fault == "":
			for type in run.events:
				if seen.get(type, 0) != int(run.events[type]):
					fault = "%s: %d statt %d mal" % [type, seen.get(type, 0), run.events[type]]
		if fault != "":
			bad += 1
		print("%s  %s, %s  %s" % ["FEHLER" if fault != "" else "gleich", levels[int(run.level)].name, run.how, fault])
	print("%d Schritte, größte Abweichung %s, %.1f µs je Schritt, %d Läufe mit Fehler" % [steps, worst, float(spent) / steps, bad])
	quit(1 if bad else 0)


func _state(g: Rules) -> Array:
	return [g.x, g.y, g.h, g.vx, g.vy, g.vh, g.charge, g.state, float(g.lives), float(g.got), g.check_y]


func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
