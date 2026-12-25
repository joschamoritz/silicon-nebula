extends SceneTree
## Prüft den Ton ohne Gehör: Dateien vollständig, Spuren bleiben über die Schleife hinaus zusammen, Einsätze auf dem Raster,
## jedes Ereignis klingt, Schalter wirken. Nimmt den fertigen Klang bei festem Tempo auf, zum Vergleich mit build/ton.
## Aufruf: godot --path . --script res://test/sound.gd [-- <Zielordner für Aufnahmen>]

var _bad := 0
var _s: Sound


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_s = Sound.new()
	root.add_child(_s)
	_loops("", _s._data)
	for id: String in _s._music_data.sets:
		_loops(id + "_", _s._music_data.sets[id])
	var rec := AudioEffectCapture.new()
	rec.buffer_length = 60
	AudioServer.add_bus_effect(0, rec)
	_s.start()
	await _pass(0.5, 0.0)
	_check(_heard(rec) > 0.001, "Musik klingt im Stand")
	var spread := 0.0
	for k in _s._tracks:
		spread = maxf(spread, absf(_s._tracks[k].get_playback_position() - _s._tracks.lead.get_playback_position()))
	_check(spread < 0.0001, "Spuren laufen gemeinsam (%.6f s)" % spread)
	await _pass(1.2, 1.0)
	_check(_s.layers.bass and _s.layers.drums and _s.layers.arp, "Bass, Schlagzeug und Arpeggio setzen ein")
	await _pass(2.2, 1.0)
	_check(_s.layers.lead, "Melodie setzt ein")
	await _pass(2.2, 0.0)
	_check(not _s.layers.values().has(true), "im Stand schweigen alle Zusatzspuren")
	for id: String in _s._music_data.sets.keys() + [""]:
		_s.theme(id)
		await _pass(3.0, 1.0)
		_heard(rec)
		await _pass(1.0, 1.0)
		_check(_s._theme == id and _heard(rec) > 0.01 and _s.layers.drums, "Wechsel zur Musik „%s“" % id)
	_s.set_option("music", false)
	await _pass(0.6, 0.0)
	_heard(rec)
	await _pass(0.3, 0.0)
	_check(_heard(rec) < 0.0001, "Musik aus")
	for e in _events():
		_s._last.clear()
		for l in _s._lanes:
			l.player.stop()
		await _pass(0.08, 0.0)
		_heard(rec)
		_s.play(e)
		await _pass(0.3 if e.type != "won" and e.type != "poweroff" else 0.9, 0.0)
		var loud := _heard(rec)
		_check(loud > 0.004, "%s klingt (%.3f)" % [" ".join(e.values().map(str)), loud])
	_s.plate(0.8)
	await _pass(0.3, 0.0)
	_check(_heard(rec) > 0.01, "Kupferplatte klingt")
	_s.plate(-1)
	await _pass(1.2, 0.0)
	_heard(rec)
	await _pass(0.2, 0.0)
	_check(_heard(rec) < 0.001, "Kupferplatte verstummt")
	for f in [80, 95, 120, 170, 380, 420]:
		_check(_s._files.has("click%d" % f), "Tastenton %d" % f)
	_s.set_option("sound", false)
	await _pass(0.1, 0.0)
	_heard(rec)
	_s._last.clear()
	_s.play({"type": "jump"})
	await _pass(0.2, 0.0)
	_check(_heard(rec) < 0.0001, "Töne aus")
	if OS.get_cmdline_user_args():
		_s.set_option("music", true)
		_s._dips.clear()
		_s._dip = [1.0, 0.01]
		for tempo in [0.0, 0.2, 0.35, 0.5, 0.75, 1.0, 1.4]:
			for k in _s._tracks:
				_s._tracks[k].stop()
			_s._grid = -1
			_s.start()
			for i in 60:               # Blenden vorab einschwingen
				_s.update(0.05, tempo)
			rec.clear_buffer()
			await _pass(33.1, tempo)
			_save(rec, "%s/godot%d.wav" % [OS.get_cmdline_user_args()[0], tempo * 100])
	print("Ton in Ordnung" if not _bad else "%d Fehler" % _bad)
	quit(1 if _bad else 0)


## Schleifen exakt: gleiche oder halbe Länge, und nach dem Umlauf kommt derselbe Klang wieder
func _loops(start: String, data: Dictionary) -> void:
	var full: int = data.tracks.lead.length
	for c in data.chords:
		_check(_s._files.has("praise%d%d" % [c[0], c[2]]) and _s._files.has("capsule%d" % c[3]), start + "Klänge zum Akkord")
	_check(is_equal_approx(full / 44100.0, data.step * 16 * data.chords.size() * (2 if not start else 1)) or absf(full / 44100.0 - data.step * 16 * data.chords.size()) < 0.01, start + "Länge und Takt passen")
	for k in data.tracks:
		var n: int = data.tracks[k].length
		var stream: AudioStream = load("res://sound/%s%s.ogg" % [start, k])
		stream.loop = true
		_check(full % n == 0, "%s%s: Länge passt" % [start, k])
		var p: AudioStreamPlayback = stream.instantiate_playback()
		p.start(0)
		var a := p.mix_audio(AudioServer.get_mix_rate() / 44100.0, n + 44100)     # unabhängig vom Takt der Tonausgabe
		var worst := 0.0
		var loudest := 0.0
		for i in range(4410, 44100):
			worst = maxf(worst, absf(a[i].x - a[n + i].x))
			loudest = maxf(loudest, absf(a[i].x))
		var jump := 0.0
		var usual := 0.0
		for i in range(n - 2000, n + 2000):
			var d := absf(a[i + 1].x - a[i].x)
			if absi(i - n) < 40:
				jump = maxf(jump, d)
			else:
				usual = maxf(usual, d)
		_check(worst < 0.02 * loudest + 0.001 and jump <= usual * 1.5 + 0.001, "%s: Schleife nahtlos (Abweichung %.4f, Naht %.4f, sonst %.4f)" % [k, worst, jump, usual])


func _events() -> Array:
	return [{"type": "capsule"}, {"type": "extra"}, {"type": "jump"}, {"type": "land"}, {"type": "bump", "force": 5.0}, {"type": "boost"},
		{"type": "belt"}, {"type": "magnet", "kind": "push"}, {"type": "magnet", "kind": "pull"}, {"type": "drop"},
		{"type": "piston", "phase": "warn"}, {"type": "piston", "phase": "push"}, {"type": "shove"}, {"type": "crush"},
		{"type": "charge", "color": "green"}, {"type": "charge", "color": "pink"}, {"type": "gate", "color": "green"}, {"type": "gate", "color": "pink"},
		{"type": "check"}, {"type": "shot", "far": 0.0}, {"type": "fall"}, {"type": "deny", "force": 5.0}, {"type": "shotdown"},
		{"type": "won"}, {"type": "poweroff"}, {"type": "over"}]


func _pass(secs: float, tempo: float) -> void:
	var end := Time.get_ticks_usec() + int(secs * 1e6)
	var last := Time.get_ticks_usec()
	while Time.get_ticks_usec() < end:
		await process_frame
		var now := Time.get_ticks_usec()
		_s.update((now - last) / 1e6, tempo)
		last = now


func _heard(rec: AudioEffectCapture) -> float:
	var top := 0.0
	for v in rec.get_buffer(rec.get_frames_available()):
		top = maxf(top, maxf(absf(v.x), absf(v.y)))
	return top


func _save(rec: AudioEffectCapture, file: String) -> void:
	var a := rec.get_buffer(rec.get_frames_available())
	var raw := PackedByteArray()
	raw.resize(a.size() * 4)
	for i in a.size():
		raw.encode_s16(i * 4, int(clampf(a[i].x, -1, 1) * 32767))
		raw.encode_s16(i * 4 + 2, int(clampf(a[i].y, -1, 1) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(AudioServer.get_mix_rate())
	w.stereo = true
	w.data = raw
	w.save_to_wav(file)


func _check(good: bool, what: String) -> void:
	if not good:
		_bad += 1
	print("%s  %s" % ["gut   " if good else "FEHLER", what])
