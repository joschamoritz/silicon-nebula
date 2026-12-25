class_name Sound
extends Node
## Musik und Klänge.
## Jeder Bereich hat eigene Musik (theme), alle Fassungen haben dieselben sieben Spuren.
## Alle Musikspuren laufen ständig gemeinsam; mit dem Tempo der Scheibe werden sie auf dem Raster auf- und zugeblendet.

const LANES := 6               ## so viele Effekte gleichzeitig
const EARLY := 0.03            ## s: Spuren so weit vor dem Raster öffnen, damit ihr erster Ton ganz zu hören ist
## Rang (Wichtiges verdrängt Unwichtiges) und Mindestabstand gleicher Klänge in s
const FX := {
	"capsule": [1, 0.04], "extra": [3, 0.2], "jump": [2, 0.1], "land": [2, 0.08], "bump": [0, 0.07], "boost": [2, 0.15],
	"belt": [0, 0.4], "magnet": [0, 0.35], "drop": [1, 0.3], "piston": [1, 0.08], "shove": [2, 0.2],
	"crush": [5, 0.3], "charge": [3, 0.2], "gate": [2, 0.12], "check": [3, 0.3], "shot": [2, 0.12], "fall": [5, 0.3],
	"deny": [1, 0.2], "shotdown": [5, 0.3], "won": [6, 1.0], "poweroff": [6, 1.0], "over": [6, 1.0],
	"cling": [1, 0.15], "strain": [0, 0.3], "tear": [1, 0.15], "praise": [2, 1.0], "ruf": [5, 1.0], "antwort": [5, 1.0],
	"nudge": [0, 0.15], "seated": [3, 0.1], "unlock": [3, 0.2], "partlost": [2, 0.1], "recall": [2, 0.2],
	"partback": [1, 0.1], "antritt": [2, 0.4], "turbo": [3, 0.4], "auslauf": [2, 0.4], "luft": [1, 0.2],
	"funken": [2, 0.15], "schild": [3, 0.2], "schildweg": [4, 0.2], "strom": [4, 0.3], "heiss": [3, 0.2],
	"melt": [3, 0.2], "anlauf": [1, 0.3],
}
## Klangbild der Musik: im Stand leise und gedämpft, mit dem Tempo laut und offen, auf der Tempostrecke noch kräftiger
const QUIET := -7.0            ## dB im Stand
const FULL := -2.0             ## dB bei vollem Tempo, lässt Luft für das Turbostück
const PUSH := 4.0              ## dB zusätzlich auf dem Turbostück
const DULL := 1100.0           ## Hz: Tiefpass im Stand
const CLEAR := 19000.0         ## Hz: Tiefpass bei vollem Tempo
const TOP := 1.4               ## höchster Wert für tempo

## Musik zurücknehmen: Zeitpunkt in s, Ziel, Zeitkonstante
const DIP := {
	"crush": [[0, 0.4, 0.015], [0.5, 1, 0.25]], "fall": [[0, 0.45, 0.015], [0.8, 1, 0.25]],
	"shotdown": [[0, 0.4, 0.015], [0.6, 1, 0.25]], "over": [[0, 0.3, 0.015], [1.9, 1, 0.25]],
	"won": [[0, 0.5, 0.05], [0.44, 0, 0.22]], "poweroff": [[0, 0.4, 0.1], [0.95, 0, 0.35]],     # danach bleibt es still bis wake()
}

var on := {"sound": true, "music": true}
var layers := {}               ## Spur -> spielt gerade
var _data: Dictionary
var _music_data: Dictionary    ## Fassungen der Bereiche und Klang der Kupferplatten
var _theme := ""               ## Fassung, die gerade läuft, leer = Kartenrand und Menü
var _wanted := ""
var _swap := 1.0               ## Blende beim Wechsel der Fassung
var _now: Dictionary           ## step, tracks und chords der laufenden Fassung
var _plate := -1.0             ## Zeit auf der Kupferplatte, 0 bis 1 = bricht, -1 = keine
var _slide := {}               ## Schleifen dafür: Name -> AudioStreamPlayer
var _slide_loud := 0.0
var _slide_warn := 0.0
var _tracks := {}              ## Spur -> AudioStreamPlayer
var _level := {}               ## Spur -> Lautstärke 0 bis 1
var _lanes: Array[Dictionary] = []
var _files := {}
var _last := {}
var _time := 0.0
var _dips: Array = []
var _dip := [1.0, 0.25]
var _duck := 1.0
var _music := 1.0
var _bright := 0.0
var _drive := 1.0              ## geglättetes Tempo für Lautstärke und Tiefpass
var _mild := AudioEffectLowPassFilter.new()
var _bus := 0
var _grid := -1
var _combo := 0
var _combo_at := -9.0


func _ready() -> void:
	_guard()
	_bus = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(_bus, "Musik")
	AudioServer.set_bus_send(_bus, "Master")
	_mild.cutoff_hz = CLEAR
	AudioServer.add_bus_effect(_bus, _mild)
	_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/sound.json"))
	_music_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/music.json"))
	_now = _data
	for k in _data.tracks:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sound/%s.ogg" % k)
		p.stream.loop = true
		p.volume_linear = 0
		p.bus = "Musik"
		add_child(p)
		_tracks[k] = p
		_level[k] = 0.0
	for k in _data.layers:
		layers[k] = false
	for k in _data.fx:
		_files[k] = load("res://sound/%s.ogg" % k)
	_files.drop = load("res://sound/drop.ogg")
	_data.fx.drop = _music_data.plates.drop
	for k in ["plateslide", "platewarn"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sound/%s.ogg" % k)
		p.stream.loop = true
		add_child(p)
		_slide[k] = p
	for i in LANES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_lanes.append({"player": p, "rank": -1, "at": 0.0})


## Begrenzer am Ausgang (test/sound.gd nimmt den fertigen Klang auf)
func _guard() -> void:
	if AudioServer.get_bus_effect_count(0):
		return
	var press := AudioEffectCompressor.new()
	press.threshold = -9
	press.ratio = 14
	press.attack_us = 2000
	press.release_ms = 180
	press.gain = 3.8
	AudioServer.add_bus_effect(0, press)
	var roof := AudioEffectHardLimiter.new()
	roof.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, roof)


## Beginnt mit der ersten Berührung, wenn die Karte steckt
func start() -> void:
	if _tracks.calm.playing:
		return
	_music = 1.0 if on.music else 0.0
	_play_all()


func _play_all() -> void:
	AudioServer.lock()         # Alle Spuren müssen im selben Augenblick beginnen
	for k in _tracks:
		_tracks[k].play()
	AudioServer.unlock()


## Musik eines Bereichs, "" = Kartenrand und Menü. Der Wechsel blendet kurz aus und beginnt neu; darf in jedem Bild gerufen werden
func theme(id: String) -> void:
	if id == _wanted:
		return
	_wanted = id
	for file in _theme_files(id):
		ResourceLoader.load_threaded_request(file)


func _theme_files(id: String) -> Array:
	return _data.tracks.keys().map(func(k): return "res://sound/%s%s.ogg" % [id + "_" if id else "", k])


func _change_theme() -> void:
	var was: bool = _tracks.calm.playing
	var files := _theme_files(_wanted)
	var i := 0
	for k in _tracks:
		_tracks[k].stop()
		_tracks[k].volume_linear = 0
		_tracks[k].stream = ResourceLoader.load_threaded_get(files[i])
		_tracks[k].stream.loop = true
		_level[k] = 0.0
		i += 1
	for k in layers:
		layers[k] = false
	_theme = _wanted
	_now = _music_data.sets[_theme] if _theme else _data
	_grid = -1
	if was:
		_play_all()


## Kupferplatte unter der Scheibe: 0 (gerade berührt) bis 1 (bricht), -1 = keine. Ein liegender Klang statt vieler Schläge
func plate(age: float) -> void:
	_plate = age


func _update_plate(dt: float) -> void:
	var there: bool = _plate >= 0 and on.sound
	_slide_loud = _near(_slide_loud, 1.0 if there else 0.0, dt, 0.05 if there else 0.12)
	_slide_warn = _near(_slide_warn, clampf((_plate - 0.3) / 0.7, 0, 1) if there else 0.0, dt, 0.05)
	for k in _slide:
		var p: AudioStreamPlayer = _slide[k]
		var loud: float = _slide_loud * (1 - 0.3 * _slide_warn) if k == "plateslide" else _slide_warn
		if loud < 0.002:
			p.stop()
			continue
		p.volume_linear = loud * _music_data.plates[k]
		if k == "platewarn":
			p.pitch_scale = 1 + 0.5 * _slide_warn
		if not p.playing:
			p.play()


func set_option(key: String, state: bool) -> void:
	on[key] = state
	if key == "sound" and not state:
		for l in _lanes:
			l.player.stop()


## Zeit in der Musik in Sekunden
func position() -> float:
	return _tracks.lead.get_playback_position() + AudioServer.get_time_since_last_mix()


## tempo: 0 (steht) bis 1 (gleitet schnell) und TOP (Turbostück); in jedem Bild aufrufen. Ohne Lauf (Menü) klingt die Musik offen
func update(dt: float, tempo: float, run := true) -> void:
	_time += dt
	_update_plate(dt)
	var change := _wanted != _theme
	_swap = _near(_swap, 0.0 if change else 1.0, dt, 0.12 if change else 0.3)
	if change and (_swap < 0.02 or not _tracks.calm.playing) and _theme_files(_wanted).all(func(f): return ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_LOADED):
		_change_theme()
	if not _tracks.calm.playing:
		return
	var ahead := int((position() + EARLY) / _now.step / 8)
	if ahead != _grid:
		_grid = ahead
		_arrange(tempo, ahead)
	while _dips and _dips[0][0] <= _time:
		_dip = _dips.pop_front().slice(1)
	_duck = _near(_duck, _dip[0], dt, _dip[1])
	_music = _near(_music, 1.0 if on.music else 0.0, dt, 0.03)
	_bright = _near(_bright, minf(1, tempo), dt, 0.25)
	_drive = _near(_drive, tempo if run else 1.0, dt, 0.12)
	var open := minf(1, _drive)
	AudioServer.set_bus_volume_db(_bus, lerpf(FULL, QUIET + FULL, pow(1 - open, 1.3)) + PUSH * maxf(0, _drive - 1) / (TOP - 1))
	_mild.cutoff_hz = DULL * pow(CLEAR / DULL, open)
	for k in _tracks:
		var goal := 1.0
		var tau := 0.25
		match k:
			"calm": goal = 1 - _bright; tau = 0.02
			"fast": goal = _bright; tau = 0.02
			"pulse": goal = 0.5 if layers.drums else 1.0; tau = 0.1
			_: goal = 1.0 if layers[k] else 0.0; tau = 0.008 if layers[k] else 0.22
		_level[k] = _near(_level[k], goal, dt, tau)
		var loud: float = _level[k] * _duck * _music * _swap * _now.tracks[k].gain
		_tracks[k].volume_linear = loud if loud > 0.0005 else 0.0


## Spuren wechseln nur auf dem Raster: alle halben Takte, die Melodie nur zum Taktbeginn
func _arrange(tempo: float, eighth: int) -> void:
	for k in _data.layers:
		var l: Dictionary = _data.layers[k]
		if not layers[k] and tempo >= l.from and eighth % int(l.grid / 8) == 0:
			layers[k] = true
		elif layers[k] and tempo < l.from - _data.hysteresis:
			layers[k] = false


func play(e: Dictionary) -> void:
	if not FX.has(e.type):
		return
	var rank: int = FX[e.type][0]
	if _time - _last.get(e.type, -9.0) < FX[e.type][1] and not e.get("near", false):
		return
	var file: String = e.type
	var loud := 1.0
	var pitch := 1.0
	match e.type:
		"capsule":             # kleine Glocke im laufenden Akkord; mehrere hintereinander steigen auf
			_combo = mini(_combo + 1, 7) if _time - _combo_at < 1.2 else 0
			_combo_at = _time
			var chord := _chord()
			file += str(int(chord[_combo % 4]) + 12 * (_combo >> 2))
		"praise":              # zwei weiche Töne aus dem laufenden Akkord
			var chord := _chord()
			file += "%d%d" % [chord[0], chord[2]]
		"bump":                # je härter, desto lauter und heller
			var f := clampf(e.get("force", 0.0) / 10, 0, 1)
			loud = (0.1 + 0.32 * f) / 0.42
			pitch = (0.8 + 0.35 * f + randf_range(-0.05, 0.05)) / 1.15
		"deny":
			loud = 0.5 + 0.5 * clampf(e.get("force", 0.0) / 10, 0, 1)
		"shot", "luft", "funken":
			loud = 1 - 0.85 * clampf(e.get("far", 0.0), 0, 1)
		"anlauf":              # Lüfter der neuen Scheibe: leise, tiefere Turbine
			file = "boost"
			loud = 0.4
			pitch = 0.8
		"drop":                # Platten hinter der Scheibe leise, die unter ihr voll
			loud = 1.0 if e.get("near", false) else 0.4
		"magnet":
			file += e.kind
		"piston":
			file += e.phase
		"charge", "gate":
			file += "green" if e.color == "green" else "pink"
	if DIP.has(e.type):
		_dips = DIP[e.type].map(func(d): return [_time + d[0], float(d[1]), d[2]])
	if on.sound and _sing(file, loud, pitch, rank):
		_last[e.type] = _time


func _chord() -> Array:
	return _now.chords[int(position() / _now.step / 16) % _now.chords.size()]


## Nach der Ruhe am Ziel kommt die Musik weich zurück
func wake() -> void:
	_dips = []
	_dip = [1.0, 0.35]


## Tastenton des Menüs
func click(freq: float, loud: float) -> void:
	start()
	if on.sound:
		var near := 0.0                 # nächster aufgenommener Ton, der Rest geht über die Tonhöhe
		for file: String in _data.fx:
			if file.begins_with("click"):
				var f := float(file.substr(5))
				if not near or absf(log(f / freq)) < absf(log(near / freq)):
					near = f
		_sing("click%d" % int(near), loud, freq / near, 1)


func _sing(file: String, loud: float, pitch: float, rank: int) -> bool:
	var best := {}
	for l in _lanes:
		if not l.player.playing:
			best = l
			break
		if not best or l.rank < best.rank or (l.rank == best.rank and l.at < best.at):
			best = l
	if best.player.playing and best.rank > rank:
		return false
	best.rank = rank
	best.at = _time
	best.player.stream = _files[file]
	best.player.volume_linear = loud * _data.fx[file]
	best.player.pitch_scale = pitch
	best.player.play()
	return true


static func _near(a: float, b: float, dt: float, tau: float) -> float:
	return b + (a - b) * exp(-dt / tau)
