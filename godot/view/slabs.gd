class_name Slabs
extends RefCounted
## Lädt die Platine in Abschnitten von 16 Reihen im Hintergrund und gibt sie wieder frei.
## Ein Abschnitt belegt über 20 MB, ein langes Level passt darum nicht als Ganzes in den Speicher.
## Die Bilder sind WebP und kommen ohne den Import von Godot aus, tools/relief.gd packt sie.
## Englisch und „Gerät kippen“ liegen nur als Streifen mit dem geänderten Aufdruck vor und kommen beim Laden auf das Grundbild.

const ROWS := 16

static var english := false     ## Sprache des Aufdrucks

static var _strips: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/strips.json"))   ## "level4en/8" -> erste Bildzeile

var _slabs := {}               ## Pfad mit %s für die Art -> {task, images} oder {color, normal}
var _holds := {}               ## wer -> gebrauchte Pfade


## Abschnitte mit Aufdruck liegen auch auf Englisch vor, der Start von Level 1 außerdem je Steuerung
static func path(level: int, i: int, tilt: bool) -> String:
	for kind in ["tilten" if tilt and english else "", "tilt" if tilt else "", "en" if english else ""]:
		var own := "res://art/level%d%s/%%s%d.webp" % [level + 1, kind, i]
		if kind and FileAccess.file_exists(own % "color"):
			return own
	return "res://art/level%d/%%s%d.webp" % [level + 1, i]


## Abschnitte, die die Reihen von a bis b berühren
static func span(a: float, b: float, rows: int) -> Array:
	return range(maxi(0, floori((a + 0.5) / ROWS)), mini(ceili(rows / float(ROWS)), floori((b + 0.5) / ROWS) + 1))


## who braucht ab jetzt genau diese Abschnitte. Was niemand mehr braucht, wird frei.
func hold(who: String, paths: Array) -> void:
	_holds[who] = paths
	for p in paths:
		if not _slabs.has(p):
			var images := [Image.new(), Image.new()]
			_slabs[p] = {"images": images, "task": WorkerThreadPool.add_group_task(func(k): _read(images[k], p, ["color", "normal"][k]), 2)}
	for p in _slabs.keys():
		if not _holds.values().any(func(h): return h.has(p)) and _done(p):
			_finish(p)
			_slabs.erase(p)


static func _read(to: Image, p: String, kind: String) -> void:
	var dir := p.get_base_dir().get_file()
	var key := dir + "/" + p.get_file().trim_prefix("%s").get_basename()
	if not _strips.has(key):
		to.load_webp_from_buffer(FileAccess.get_file_as_bytes(p % kind))
		return
	to.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://art/level%d/%s" % [int(dir), p.get_file() % kind]))
	var strip := Image.new()
	strip.load_webp_from_buffer(FileAccess.get_file_as_bytes(p % kind))
	strip.convert(to.get_format())
	to.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, int(_strips[key])))


## Fertiger Abschnitt oder {}. Mit wait wird notfalls gewartet.
func take(p: String, wait: bool) -> Dictionary:
	if not wait and not _done(p):
		return {}
	_finish(p)
	return _slabs[p]


func _done(p: String) -> bool:
	return _slabs[p].has("color") or (WorkerThreadPool.is_group_task_completed(_slabs[p].task))


func _finish(p: String) -> void:
	var s: Dictionary = _slabs[p]
	if s.has("color"):
		return
	WorkerThreadPool.wait_for_group_task_completion(s.task)
	s.color = ImageTexture.create_from_image(s.images[0])
	s.normal = ImageTexture.create_from_image(s.images[1])
	s.erase("images")


func clear() -> void:
	for p in _slabs:
		_finish(p)
	_slabs.clear()
	_holds.clear()
