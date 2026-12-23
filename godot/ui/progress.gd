class_name Progress
extends RefCounted
## Merkt Sterne und Einstellungen auf dem Gerät. Fehlt die Datei oder ist sie beschädigt, beginnt das Spiel von vorn.

var _file: String
var _data := {"stars": {}, "sound": true, "music": true}


func _init(file := "user://progress.json") -> void:
	_file = file
	if not FileAccess.file_exists(file):
		return
	var old = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not old is Dictionary:
		return
	if old.get("stars") is Dictionary:
		for id in old.stars:
			if old.stars[id] is Array and old.stars[id].size() == 3:
				_data.stars[id] = old.stars[id].map(func(q): return q is bool and q)
	for key in ["sound", "music"]:
		if old.get(key) is bool:
			_data[key] = old[key]


## Ziel erreicht, alle Zellen, keine Scheibe verloren
func stars(id: String) -> Array:
	return _data.stars.get(id, [false, false, false]).duplicate()


func get_option(key: String) -> bool:
	return _data[key]


func set_option(key: String, on: bool) -> void:
	_data[key] = on
	_save()


## Gibt zurück, was dieser Durchlauf erreicht hat. Einmal geholte Sterne bleiben.
func record(id: String, won: bool, cells: int, total: int, lost: int) -> Array:
	var now := [won, won and cells >= total, won and lost == 0]
	var had := stars(id)
	_data.stars[id] = range(3).map(func(i): return had[i] or now[i])
	_save()
	return now


func _save() -> void:
	var f := FileAccess.open(_file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_data))
