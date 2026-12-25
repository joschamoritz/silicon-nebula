class_name Progress
extends RefCounted
## Merkt Sterne, geöffnete Level, den gesehenen Anfang, die Endlosrunde und Einstellungen auf dem Gerät. Fehlt die Datei oder ist sie beschädigt, gilt die Reserve;
## ist auch die unlesbar, beginnt das Spiel von vorn.

## Reihenfolge der ersten zehn Level. Spielstände von damals nennen die offenen Level nicht, sie ergeben sich hieraus.
const FIRST := ["first-trace", "open-circuit", "logic-gate", "jumper", "crosstalk", "data-bus", "push-pull", "induction", "cold-joint", "silicon-core"]

var _file: String
var _data := {"version": 1, "stars": {}, "open": [], "sound": true, "music": true, "buzz": true, "grade": Rules.NORMAL, "story": false, "round": {}, "best": {"points": 0, "done": 0}}


func _init(file := "user://progress.json") -> void:
	_file = file
	for name in [file, file + ".new", file + ".old"]:
		var old := _read(name)
		if old:
			_take(old)
			return


## Leer, wenn die Datei fehlt oder kein vollständiger Spielstand ist
static func _read(name: String) -> Dictionary:
	if not FileAccess.file_exists(name):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(name)) != OK or not json.data is Dictionary or not json.data.get("stars") is Dictionary:
		return {}
	return json.data


func _take(old: Dictionary) -> void:
	for id in old.stars:
		if old.stars[id] is Array and old.stars[id].size() == 3:
			_data.stars[id] = old.stars[id].map(func(q): return q is bool and q)
	if old.get("open") is Array:
		_data.open = old.open.filter(func(q): return q is String)
	else:
		for i in range(1, FIRST.size()):
			if stars(FIRST[i - 1])[0]:
				_data.open.append(FIRST[i])
	if old.get("round") is Dictionary:       # ob sie noch passt, prüft Endless.restore
		_data.round = old.round
	if old.get("best") is Dictionary:
		for key in _data.best:
			if old.best.get(key) is float:
				_data.best[key] = maxi(0, int(old.best[key]))
	if old.get("grade") is float and old.grade in [0.0, 1.0, 2.0]:
		_data.grade = int(old.grade)
	for key in ["sound", "music", "buzz", "story"]:
		if old.get(key) is bool:
			_data[key] = old[key]


## Ziel erreicht, alle Zellen, keine Scheibe verloren
func stars(id: String) -> Array:
	return _data.stars.get(id, [false, false, false]).duplicate()


## Einmal geöffnete Level bleiben offen, auch wenn später ein neues davor eingefügt wird
func is_open(id: String) -> bool:
	return _data.open.has(id)


func keep_open(ids: Array) -> void:
	var fresh := ids.filter(func(id): return not _data.open.has(id))
	if fresh:
		_data.open.append_array(fresh)
		_save()


## Offene Endlosrunde, leer: keine
func get_round() -> Dictionary:
	return _data.round


func set_round(state: Dictionary) -> void:
	_data.round = state
	_save()


## Beste Punkte und die meisten geschafften Abschnitte
func best() -> Dictionary:
	return _data.best


## Eine Runde ist zu Ende. Wahr, wenn ihre Punkte ein neuer Bestwert sind
func close_round(points: int, done: int) -> bool:
	var more: bool = points > _data.best.points
	_data.best = {"points": maxi(points, _data.best.points), "done": maxi(done, _data.best.done)}
	_data.round = {}
	_save()
	return more


func get_option(key: String) -> bool:
	return _data[key]


func set_option(key: String, on: bool) -> void:
	_data[key] = on
	_save()


func get_grade() -> int:
	return _data.grade


func set_grade(nr: int) -> void:
	_data.grade = nr
	_save()


## Gibt zurück, was dieser Durchlauf erreicht hat. Einmal geholte Sterne bleiben.
func record(id: String, won: bool, cells: int, total: int, lost: int) -> Array:
	var now := [won, won and cells >= total, won and lost == 0]
	var had := stars(id)
	_data.stars[id] = range(3).map(func(i): return had[i] or now[i])
	_save()
	return now


## Gibt es etwas zum Zurücksetzen? Eine eben begonnene Runde ohne Ergebnis zählt nicht
func any() -> bool:
	return _data.stars.values().any(func(s): return s.has(true)) or _data.best.points > 0 or _data.best.done > 0 or int(_data.round.get("stage", 0)) > 0 or int(_data.round.get("lives", Rules.LIVES)) < Rules.LIVES


## Von vorn: Sterne, offene Level, Anfang, Endlosrunde und Bestwerte weg, die Einstellungen bleiben.
## Zweimal gesichert, sonst läge der alte Stand noch als Reserve daneben und käme nach einem Schaden zurück
func reset() -> void:
	_data.merge({"stars": {}, "open": [], "story": false, "round": {}, "best": {"points": 0, "done": 0}}, true)
	_save()
	_save()


## Erst vollständig daneben schreiben, dann tauschen; der vorige Stand bleibt als Reserve liegen.
## Bricht die App dazwischen ab, ist immer mindestens eine der drei Dateien ganz.
func _save() -> void:
	var f := FileAccess.open(_file + ".new", FileAccess.WRITE)
	if not f:
		return
	var whole := f.store_string(JSON.stringify(_data))
	f.close()
	if not whole or not _read(_file + ".new"):
		return
	if _read(_file):                       # eine beschädigte Datei wird nicht zur Reserve
		DirAccess.rename_absolute(_file, _file + ".old")
	DirAccess.rename_absolute(_file + ".new", _file)
