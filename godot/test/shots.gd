extends SceneTree
## Spielt einen Vergleichslauf in der echten Szene durch, prüft den Endstand und speichert alle paar Sekunden ein Bild.
## Aufruf: godot --path . --fixed-fps 60 --disable-vsync --script res://test/shots.gd -- <Zielordner> <Level 1-15> [Name des Laufs, sonst der letzte Testspieler] [Sekunden je Bild]

var _run: Dictionary
var _main: Node
var _part := 0
var _left := 0
var _every := 5.0
var _next_shot := 1.0
var _dir := ""
var _nr := 1
var _begun := Time.get_ticks_msec()
var _frames := 0
var _hits := 0                 ## Vibrationsstöße bei Ereignissen
var _ticks := 0                ## Ticken an der Kante
var _mem := 0                  ## größter Bildspeicher in MB
var _slow := 0                 ## längstes Bild nach dem Start in ms
var _tick := 0
var _over := 0                 ## Bilder mit Überhang


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	_nr = int(args[1])
	var how := args[2] if args.size() > 2 else ""
	_every = float(args[3]) if args.size() > 3 else 5.0
	for run in JSON.parse_string(FileAccess.get_file_as_string("res://data/traces.json")):
		if int(run.level) == _nr - 1 and (run.how == how or (how == "" and not run.how.begins_with("wild"))):
			_run = run
	_left = int(_run.input[0][0])
	_main = load("res://main.tscn").instantiate()
	_main.level = _nr - 1
	_main.bot = _next
	_main.buzzed.connect(func(ms: int, power: float):
		if ms < 15 or not [0.5, 0.6, 0.7, 1.0].has(power):
			_ticks += 1
		else:
			_hits += 1)
	root.add_child(_main)
	if _run.has("place"):
		_place.call_deferred()


func _place() -> void:
	_main.g.x = _run.place[0]
	_main.g.y = _run.place[1]


## Genau eine Eingabe je Rechenschritt, wie bei der Aufnahme
func _next() -> Vector2:
	while _part < _run.input.size() and _left == 0:
		_part += 1
		_left = int(_run.input[_part][0]) if _part < _run.input.size() else 0
	if _part >= _run.input.size():
		return Vector2.ZERO
	_left -= 1
	return Vector2(_run.input[_part][1], _run.input[_part][2])


func _process(_delta: float) -> bool:
	var g: Rules = _main.g
	if not g:
		return false
	_frames += 1
	_mem = maxi(_mem, int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576))
	var t := Time.get_ticks_msec()
	if g.time > 1:
		_slow = maxi(_slow, t - _tick)
	_tick = t
	_over += int(g.state == "play" and g.over > 0)
	var now: float = g.time + _main._ended
	if now >= _next_shot:
		_next_shot += _every if _main._ended == 0.0 else 0.6
		_save("%02d-%05.1f" % [_nr, now])
	if (_part >= _run.input.size() and g.state != "won") or _main._ended > 3.9:
		var end: Array = _run.end
		var same: bool = g.state == end[7] and g.lives == int(end[8]) and g.got == int(end[9])
		print("%s Level %d: %s, %d Zellen, %d Scheiben, %.1f s, %.2f ms je Bild, längstes %d ms, Bildspeicher %d MB, Vibration: %d Stöße, %d Ticks bei %d Bildern über der Kante" % ["gleich" if same else "FEHLER", _nr, g.state, g.got, g.lives, g.time, float(Time.get_ticks_msec() - _begun) / _frames, _slow, _mem, _hits, _ticks, _over])
		return true
	return false


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_dir.path_join(name + ".jpg"), 0.9)
