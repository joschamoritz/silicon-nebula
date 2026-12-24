class_name Endless
extends RefCounted
## Eine Endlosrunde: mischt Etappen aus Abschnitten, zählt Punkte und Scheiben. Kennt weder Grafik noch Ton.
## Dieselbe Startzahl ergibt überall dieselbe Runde, darum ein eigener kleiner Zufall. Punkte zählen erst am nächsten Kontrollpunkt.

const TOP := ["###########", "####.E.####"]
const END := ["###.....###", "##...S...##", "###########"]
const REST := 24                       ## so viele zuletzt gespielte Abschnitte kommen noch nicht wieder

static var _book := {}

var first := 0                         ## Startzahl
var stage := -1
var lives := 3
var points := 0
var done := 0                          ## geschaffte Abschnitte
var cells := 0
var streak := 0
var over := false
var list: Array[Dictionary] = []       ## Abschnitte dieser Etappe, der erste liegt unten
var rows: Array = []
var _seed := 0
var _recent: Array[String] = []
var _got := 0
var _clean := true
var _sum := {}
var _begun := {}


## Regeln und Abschnitte
static func book() -> Dictionary:
	if not _book:
		_book = JSON.parse_string(FileAccess.get_file_as_string("res://data/endless.json"))
	return _book


func _init(number: int) -> void:
	first = number
	_seed = number & 0xffffffff
	lives = int(book().rules.lives)


static func _mul(a: int, b: int) -> int:
	return (a * b) & 0xffffffff


func _random() -> float:
	_seed = (_seed + 0x6d2b79f5) & 0xffffffff
	var a := _seed
	a = _mul(a ^ (a >> 15), a | 1)
	a ^= (a + _mul(a ^ (a >> 7), a | 61)) & 0xffffffff
	return (a ^ (a >> 14)) / 4294967296.0


static func _long(s: Dictionary) -> bool:
	return s.rows.size() >= book().rules["long"]


func _pick() -> void:
	list = []
	var curve: Array = book().curve
	for want: float in curve[mini(stage, curve.size() - 1)]:
		var free: Array = book().pool.filter(func(s): return not _recent.has(s.id) and not list.any(func(o): return o.level == s.level) and not (_long(s) and (not list or list.any(_long))))
		var pool := []
		# passt nichts, erst die Art freigeben, dann leichtere und zuletzt schwerere Abschnitte zulassen
		for d: int in [0, -1, 1, -2, 2, -3, 3, -4, 4]:
			for fresh in [true, false]:
				if not pool:
					pool = free.filter(func(s): return s.hard == want + d and not (list.any(func(o): return o.kind == s.kind) and (fresh or s.kind == 0)))
		# eigene Bausteine und Stellen aus den Leveln halten sich die Waage
		var own := pool.filter(func(s): return s.own)
		var rest := pool.filter(func(s): return not s.own)
		if own and rest:
			pool = own if _random() < 0.5 else rest
		list.append(pool[int(_random() * pool.size())])


## Mischt die nächste Etappe
func next() -> void:
	stage += 1
	_pick()
	for s in list:
		_recent.append(s.id)
	_recent = _recent.slice(-REST)
	rows = []
	for i in range(list.size() - 1, -1, -1):
		rows.append_array(list[i].rows)
	rows = TOP + rows.slice(1) + END          # beim letzten Abschnitt tritt das Ziel an die Stelle des Kontrollpunkts
	_got = 0
	_clean = true
	_sum = {"parts": 0, "cells": 0, "points": 0}
	_begun = {"points": points, "done": done, "cells": cells, "streak": streak, "spoilt": false}


## Kontrollpunkt am Ende eines Abschnitts. total: Zellen dieser Etappe bisher
func check(total: int) -> void:
	var r: Dictionary = book().rules
	streak += 1                               # nach einem Verlust zählt der Abschnitt wieder einfach
	var n := total - _got
	var won := floori((r.base + r.cell * n) * factor(streak - 1) + 0.5)
	_got = total
	done += 1
	cells += n
	points += won
	_sum.parts += 1
	_sum.cells += n
	_sum.points += won


## So viel zählt ein Abschnitt, vor dem schon so viele ohne Verlust liegen
static func factor(before: int) -> float:
	var r: Dictionary = book().rules
	return minf(r.most, 1 + r.streak * before)


func lose() -> void:
	lives -= 1
	streak = 0
	_clean = false
	_begun.streak = 0
	_begun.spoilt = true
	over = lives <= 0


## Etappenziel: Ohne Verlust kommt eine Scheibe zurück
func finish(total: int) -> Dictionary:
	while _sum.parts < int(book().rules.perStage):
		check(total)
	var back := _clean and lives < int(book().rules.lives)
	if back:
		lives += 1
	return _sum.merged({"back": back, "clean": _clean})


## Zum Merken: der Stand am Anfang der Etappe. Nur Scheiben zählen sofort, damit ein Neustart keinen Verlust rettet
func state() -> Dictionary:
	return {"version": int(book().version), "seed": first, "stage": stage, "lives": lives}.merged(_begun)


## Mischt bis zur gemerkten Etappe nach. Null, wenn der Stand nicht passt
static func restore(old: Dictionary) -> Endless:
	for key in ["version", "seed", "stage", "lives", "points", "done", "cells", "streak"]:
		if not (old.get(key) is float or old.get(key) is int):
			return null
	if old.version != book().version or old.stage < 0 or old.stage >= 1000 or old.lives < 1 or old.lives > book().rules.lives:
		return null
	var run := Endless.new(int(old.seed))
	while run.stage < old.stage:
		run.next()
	for key in ["lives", "points", "done", "cells", "streak"]:
		run.set(key, int(old[key]))
	run._begun = {"points": run.points, "done": run.done, "cells": run.cells, "streak": run.streak, "spoilt": old.get("spoilt") == true}
	run._clean = not run._begun.spoilt
	return run
