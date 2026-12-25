class_name Hud
extends Control
## Anzeige im Spiel: Zellen links, Scheibenmagazin und Pausentaste rechts.

signal paused

const CELL := 30.0             ## Breite einer Fassung
const H := 40.0
const EDGE := 7.0
const SHOWN := 5
const RIM := ["f1f3f3", "8d9397", "4b5053", "777d80"]

var top := 0.0
var _k: Kit
var _bar: Node2D
var _tray: Node2D
var _key: Node2D
var _text := ""
var _rate := 0.0               ## Serie der Endlosrunde: so viel zählt der laufende Abschnitt. 0 = keine Anzeige
var _was := 0.0
var _roll := 1.0               ## Fortschritt des Zählrads
var _dial: Node2D
var _lives := 0
var _slots := 0
var _up := true
var _t := 1.0                  ## Fortschritt des Einrastens
var _finger := -1
var _on := false
var _press := 0.0
var _cap := Kit.radial([[0.0, "fff6d8"], [0.141, "fff6d8"], [0.636, "ffb02e"], [0.877, "7a4a08"], [0.933, "2b2d30"], [1.0, "2b2d30"]], 64)
var _spark := Kit.radial([[0.0, "ffb02e00"], [0.24, "ffb02e00"], [0.58, "ffc860ff"], [1.0, "ffb02e00"]])
var _shadow := Kit.radial([[0.0, "000000cc"], [0.7, "000000aa"], [1.0, "00000000"]])


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bar = _paint(_draw_bar)
	_dial = _paint(_draw_dial)
	_tray = _paint(_draw_tray)
	_key = _paint(_draw_key)
	resized.connect(fit)


func _paint(what: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(func():
		if _k:
			_k.on(n, size.x, size.y)
			what.call())
	add_child(n)
	return n


func fit() -> void:
	_k = Kit.new(maxf(1.0, get_window().content_scale_factor))
	for n in [_bar, _dial, _tray, _key]:
		n.scale = Vector2.ONE / _k.s
		n.queue_redraw()


func cells(got: int, all: int) -> void:
	var t := "%d/%d" % [got, all]
	if t != _text:
		_text = t
		_bar.queue_redraw()


## Das Zählrad rückt am Kontrollpunkt eine Stufe weiter und fällt bei einem Verlust auf ×1 zurück
func rate(f: float, still := false) -> void:
	if f == _rate:
		return
	_was = _rate
	_rate = f
	_roll = 1.0 if still or _was == 0.0 else 0.0
	_dial.queue_redraw()


func _draw_dial() -> void:
	if _rate == 0.0:
		return
	_k.at = Vector2(18, top + 37)
	const W := 50.0
	const T := 25.0
	_k.area(Kit.cham(0, 0, W, T, 5), Color("050607"))
	_k.fade(Kit.cham(0.8, 0.8, W - 1.6, T - 1.6, 4.5), RIM)
	_k.area(Kit.cham(2.6, 2.6, W - 5.2, T - 5.2, 3.2), Color("050607"))
	_k.fade(Kit.cham(3.2, 3.2, W - 6.4, T - 6.4, 3), ["060708", "24282a", "060708"])
	var e := 1.0 if Kit.calm else 1 - pow(1 - _roll, 3)
	var up := 1.0 if _rate > _was else -1.0
	for l in [[_was, 1 - e, -e * up], [_rate, e, (1 - e) * up]]:
		if l[1] > 0.02 and l[0] > 0:
			var tone := Kit.PRINT.lerp(Kit.CELL, 0.0 if l[0] <= 1.0 else 1.0)
			_k.ink(Pages.times(l[0]), W / 2, T / 2 + 14.5 * 0.35 + l[2] * 11, 14.5, 700, Color(tone, l[1] * l[1]), 0.5)
	if _roll < 1 and up > 0:
		_k.glow(_spark, Vector2(W / 2, T / 2), 24, Color(1, 1, 1, 0.22 * (1 - _roll)))


func lives(n: int, still := false) -> void:
	if n == _lives and not still:
		return
	_up = n > _lives
	_t = 1.0 if still else 0.0
	_slots = maxi(Rules.LIVES, n) if still else maxi(_slots, n)
	_lives = n
	_tray.queue_redraw()


func _draw_bar() -> void:
	var low := top + (78 if _rate > 0 else 58)
	var a := Color("0b0c0ee6")
	var b := Color("0b0c0e00")
	_bar.draw_polygon(_k.pxs([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, low), Vector2(0, low)]), [a, a, b, b])
	var y := top + 12
	var p := [Vector2(6, 0), Vector2(14, 0), Vector2(20, 6), Vector2(20, 14), Vector2(14, 20), Vector2(6, 20), Vector2(0, 14), Vector2(0, 6)]
	_bar.draw_colored_polygon(_k.pxs(p.map(func(q): return q + Vector2(18, y))), Color.WHITE, PackedVector2Array(p.map(func(q): return q / 20.0)), _cap)
	_k.ink(_text, 48, y + 10 + 19 * 0.34, 19, 600, Kit.PRINT)


## Gefräste Stahlleiste, in der Magazin und Pausentaste sitzen
func _rail(w: float) -> void:
	_k.area(Kit.cham(0, 0, w, H, 8), Color("050607"))
	_k.fade(Kit.cham(1, 1, w - 2, H - 2, 7.5), RIM)
	_k.area(Kit.cham(3, 3, w - 6, H - 6, 6), Color("050607"))
	_k.fade(Kit.cham(4, 4, w - 8, H - 8, 5.5), ["0c0d0f", "1b1e20"])


func _one(x: float, grow: float, turn: float, a: float) -> void:
	var p := Vector2(x, H / 2)
	var white := Color(1, 1, 1, a)
	_k.glow(_shadow, p + Vector2(0, 2), 15.5 * grow, white)
	_k.fan("spiel-", p, 13 * grow, turn, white)


func _draw_tray() -> void:
	var many := _lives > SHOWN
	var w := 78.0 if many else _slots * CELL + EDGE * 2
	_k.at = Vector2(size.x - 56 - w, top + 6)
	_rail(w)
	var ease_out := 1 - pow(1 - _t, 3)
	for i in (1 if many else _slots):
		var x := EDGE + CELL * (i + 0.5)
		var p := Vector2(x, H / 2)
		_k.dot(p, 13.5, Color("050607"))
		_k.ring(p + Vector2(0, 0.6), 13.5, Color("4a5053"), 1, 0.15 * PI, 0.85 * PI)
		_k.ring(p, 4, Color("7d6024"), 1)
		var fresh := _t < 1 and _up and i == (0 if many else _lives - 1)
		if many or i < _lives:
			var turns := fresh and not Kit.calm
			_one(x, 1.45 - 0.45 * ease_out if turns else 1.0, (1 - ease_out) * -2 if turns else i * 0.4, minf(1, _t * 3) if fresh else 1.0)
		elif _t < 1 and not _up and i == _lives:
			_one(x, 1.0 if Kit.calm else 1 - ease_out * 0.45, 0.0 if Kit.calm else ease_out * 2, 1 - ease_out)
		if fresh:
			_k.glow(_spark, p, 25, Color(1, 1, 1, 1 - _t))
	if many:
		_k.ink(str(_lives), 55, H / 2 + 1 + 18 * 0.34, 18, 600, Kit.PRINT, 0.5)


func _draw_key() -> void:
	_k.at = Vector2(size.x - 50, top + 6)
	_rail(40)
	_k.area(Kit.cham(6, 6.5, 28, 28.5, 5), Color("050607"))
	# Taste: sinkt beim Druck ein und wird dunkler, die Schlitze leuchten
	var sink := 0.0 if Kit.calm else _press
	var z := 1 - 0.07 * sink
	var dim := 1 - 0.38 * _press
	var to := func(list: Array) -> Array: return list.map(func(q): return (q - Vector2(20, 20)) * z + Vector2(20, 20 + 0.8 * sink))
	var tone := func(c: String) -> Color: return Color(Color(c).r * dim, Color(c).g * dim, Color(c).b * dim)
	_k.area(to.call(Kit.cham(7, 7, 26, 26, 4.5)), tone.call("565c60"))
	_k.area(to.call(Kit.cham(7, 7, 26, 25, 4.5)), tone.call("f4f6f6"))
	_k.fade(to.call(Kit.cham(8, 8, 24, 24, 4)), [tone.call("d3d7d8"), tone.call("8b9195")])
	for x in [15, 25]:
		var bar: Array = to.call([Vector2(x, 14), Vector2(x, 26)])
		_k.line(bar, Color("0b0c0e"), 4.4 * z)
		if _press > 0:
			_k.line(bar, Color(Kit.CELL, _press), 2.6 * z)


func _process(delta: float) -> void:
	if _t < 1:
		_t = minf(1, _t + delta / (0.9 if _up else 0.45))
		_tray.queue_redraw()
	if _roll < 1:
		_roll = minf(1, _roll + delta / 0.45)
		_dial.queue_redraw()
	var want := 1.0 if _on else 0.0
	if _press != want:
		_press = move_toward(_press, want, delta / (0.04 if _on else 0.12))
		_key.queue_redraw()


## Endet das Spiel, während ein Finger auf der Taste liegt, käme sein Loslassen nicht mehr an
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_finger = -1
		_on = false


## Trefferfläche 52 x 52, größer als die Taste
func key_area() -> Rect2:
	return Rect2(size.x - 56, top, 52, 52)


func _input(e: InputEvent) -> void:
	if not visible or not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	var inside := key_area().has_point(e.position)
	if e is InputEventScreenTouch and e.pressed:
		if inside and _finger < 0:
			_finger = e.index
			_on = true
			get_viewport().set_input_as_handled()
	elif e.index == _finger:
		get_viewport().set_input_as_handled()
		_on = inside
		if e is InputEventScreenTouch:
			_finger = -1
			_on = false
			if inside and not e.canceled:
				paused.emit()
