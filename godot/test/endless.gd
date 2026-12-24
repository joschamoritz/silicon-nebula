extends SceneTree
## Vergleicht gemischte Runden, Punkte und Spielstände mit data/endless-proof.json. Aufruf: godot --headless --path . --script res://test/endless.gd

func _init() -> void:
	var bad := 0
	var n := 0
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://data/endless-proof.json")):
		var run := Endless.new(int(q.seed))
		for i in q.stages.size():
			var want: Dictionary = q.stages[i]
			run.next()
			var got := 0
			for k in 3:
				got += (int(q.seed) + i + k) % 9
				run.check(got)
				if k == 1 and (int(q.seed) + i * 7) % 5 == 2:
					run.lose()
			var state := run.state()
			var twin := Endless.restore(JSON.parse_string(JSON.stringify(state)))
			var sum := run.finish(got + 4)
			var is_ := {"ids": run.list.map(func(s): return s.id), "high": run.rows.size(), "state": state, "sum": sum, "points": run.points, "lives": run.lives}
			n += 1
			if JSON.stringify(JSON.parse_string(JSON.stringify(is_)), "", true) != JSON.stringify(want, "", true):
				bad += 1
				print("FEHLER  Runde %d, Etappe %d\n  ist  %s\n  soll %s" % [q.seed, i + 1, is_, want])
			if (run.over and state.lives > 0) or (state.lives > 0 and (not twin or twin.rows != run.rows or twin.points != state.points)):
				bad += 1
				print("FEHLER  Runde %d, Etappe %d lässt sich nicht fortsetzen" % [q.seed, i + 1])
	for broken in [{}, {"version": 0, "seed": 1, "stage": 1, "lives": 3, "points": 0, "done": 0, "cells": 0, "streak": 0}, {"version": "x"}]:
		if Endless.restore(broken):
			bad += 1
			print("FEHLER  unbrauchbarer Stand angenommen: ", broken)
	print("%d Etappen, %d Fehler" % [n, bad])
	quit(bad)
