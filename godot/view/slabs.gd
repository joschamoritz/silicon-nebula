class_name Slabs
extends RefCounted
## Lädt die Platine in Abschnitten von 16 Reihen im Hintergrund und gibt sie wieder frei.
## Ein Abschnitt belegt über 20 MB, ein langes Level passt darum nicht als Ganzes in den Speicher.

const ROWS := 16

var _slabs := {}               ## Pfad mit %s für Art und Nummer -> {task, image, color, normal}
var _holds := {}               ## wer -> gebrauchte Pfade


## Der Aufdruck am Start von Level 1 nennt die gewählte Steuerung, der Abschnitt liegt dafür in zwei Fassungen vor
static func path(level: int, i: int, tilt: bool) -> String:
	var own := "res://art/level%dtilt/%%s%d" % [level + 1, i]
	return own if tilt and ResourceLoader.exists(own % "color" + ".png") else "res://art/level%d/%%s%d" % [level + 1, i]


## Abschnitte, die die Reihen von a bis b berühren
static func span(a: float, b: float, rows: int) -> Array:
	return range(maxi(0, floori((a + 0.5) / ROWS)), mini(ceili(rows / float(ROWS)), floori((b + 0.5) / ROWS) + 1))


## who braucht ab jetzt genau diese Abschnitte. Was niemand mehr braucht, wird frei.
func hold(who: String, paths: Array) -> void:
	_holds[who] = paths
	for p in paths:
		if not _slabs.has(p):
			var s := {"image": Image.new()}
			s.task = WorkerThreadPool.add_task(func(): s.image.load_webp_from_buffer(FileAccess.get_file_as_bytes(p % "normal" + ".webp")))
			ResourceLoader.load_threaded_request(p % "color" + ".png")
			_slabs[p] = s
	for p in _slabs.keys():
		if not _holds.values().any(func(h): return h.has(p)) and _done(p):
			_finish(p)
			_slabs.erase(p)


## Fertiger Abschnitt oder {}. Mit wait wird notfalls gewartet.
func take(p: String, wait: bool) -> Dictionary:
	if not wait and not _done(p):
		return {}
	_finish(p)
	return _slabs[p]


func _done(p: String) -> bool:
	return _slabs[p].has("color") or (WorkerThreadPool.is_task_completed(_slabs[p].task) and ResourceLoader.load_threaded_get_status(p % "color" + ".png") != ResourceLoader.THREAD_LOAD_IN_PROGRESS)


func _finish(p: String) -> void:
	var s: Dictionary = _slabs[p]
	if s.has("color"):
		return
	WorkerThreadPool.wait_for_task_completion(s.task)
	s.color = ResourceLoader.load_threaded_get(p % "color" + ".png")
	s.normal = ImageTexture.create_from_image(s.image)
	s.erase("image")


func clear() -> void:
	for p in _slabs:
		_finish(p)
	_slabs.clear()
	_holds.clear()
