class_name Counter
extends Node2D
## Zählwerk: Walzen mit Ziffern auf einer Achse, dazwischen Zahnräder. Jede Walze dreht nur vorwärts, das Zahnrad daneben läuft mit.

signal clicked(freq: float, loud: float)
signal ticked(ms: int, power: float)

const TIME := 1.15             ## s, so lange dreht eine Walze
const WAIT := 0.75             ## s bis zur letzten Stelle, jede davor beginnt etwas später
const LATE := 0.09
const RATTLE := 0.05           ## s: Mindestabstand im Rattern

var _k: Kit
var _r: Rect2
var _from := ""
var _to := ""
var _lead := 0                 ## führende Nullen
var _t := 0.0
var _drums: Array[Node2D] = []
var _steps: Array[int] = []    ## je Walze die Ziffern, die schon durch sind, -1: eingerastet
var _rattled := 0.0


## Maße: s Lagerbock, r Zahnrad, b Walze
static func frame(w: float, n: int) -> Dictionary:
	var s := 11.0 if w < 250 else 14.0
	var r := 7.0 if w < 250 else 9.0
	return {"s": s, "r": r, "b": (w - 2 * s - r * (n - 1)) / n}


static func places(from: int, to: int) -> int:
	return maxi(5, maxi(str(from).length(), str(to).length()))


func _init(k: Kit, r: Rect2, from: int, to: int) -> void:
	_k = Kit.new(k.s)
	_r = r
	var n := places(from, to)
	_from = str(from).pad_zeros(n)
	_to = str(to).pad_zeros(n)
	_lead = n - str(to).length() if to else n
	var m := frame(r.size.x, n)
	for i in n:
		var x: float = r.position.x + m.s + i * (m.b + m.r)
		_box(Rect2(x, r.position.y, m.b, r.size.y), _draw_drum.bind(i, m.b))
		if i < n - 1:
			_box(Rect2(x + m.b, r.position.y + r.size.y * 0.1, m.r, r.size.y * 0.8), _draw_gear.bind(i, m.r))
	for i in n:
		_steps.append(0 if _from[i] != _to[i] else -1)
	set_process(_from != _to)


func _box(r: Rect2, what: Callable) -> void:
	var box := Control.new()
	box.position = r.position
	box.size = r.size
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var n := Node2D.new()
	n.scale = Vector2.ONE / _k.s
	n.draw.connect(func():
		_k.on(n, r.size.x, r.size.y)
		what.call())
	box.add_child(n)
	_drums.append(n)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	if Kit.calm:                   # Ziffern stehen sofort, dazu ein einziger Klick
		if _t > 0.3:
			_land(true)
			set_process(false)
		return
	_listen()
	for n in _drums:
		n.queue_redraw()
	if _t > WAIT + LATE * _to.length() + TIME:
		set_process(false)


## Ab wann steht die letzte Walze, die sich dreht
static func done(from: int, to: int) -> float:
	var n := places(from, to)
	var a := str(from).pad_zeros(n)
	var b := str(to).pad_zeros(n)
	for i in n:
		if a[i] != b[i]:
			return WAIT + (n - 1 - i) * LATE + TIME
	return 0.0


## Leises Rattern je Ziffer, ein Klick je einrastender Walze, der letzte tiefer
func _listen() -> void:
	for i in _steps.size():
		if _steps[i] < 0:
			continue
		if _t >= WAIT + (_to.length() - 1 - i) * LATE + TIME:
			_steps[i] = -1
			_land(_steps.max() < 0)
			continue
		var step := floori(_at(i).y + 0.5)
		if step > _steps[i]:
			_steps[i] = step
			if _t - _rattled >= RATTLE:
				_rattled = _t
				clicked.emit(420.0, 0.05)


func _land(last: bool) -> void:
	clicked.emit(120.0 if last else 170.0, 0.22 if last else 0.12)
	ticked.emit(12 if last else 8, 0.5 if last else 0.35)


## Stand der Walze i in Ziffern, dazu der ganze Weg
func _at(i: int) -> Vector2:
	var a := int(_from[i])
	var way := posmod(int(_to[i]) - a, 10)
	var t := 1.0 if Kit.calm else clampf((_t - WAIT - (_to.length() - 1 - i) * LATE) / TIME, 0, 1)
	return Vector2(a, way * Kit.ease_css(t, 0.4, 0, 0.25, 1.12))


func _draw_drum(i: int, w: float) -> void:
	var h := _r.size.y
	var f := h * 0.62
	var radius := f / 2 / tan(PI / 10)
	var fs := minf(f * 0.98, w * 1.12)
	var at := _at(i)
	_flat(Rect2(0, 0, w, h), Color("08090a"))
	for j in 10:
		var a := (at.x + at.y - j) * TAU / 10
		if cos(a) <= 0.02:
			continue
		var deep := 4 * h / (4 * h + radius * (1 - cos(a)))      # Fluchtpunkt vier Höhen vor der Walze
		_k.c.draw_set_transform(Vector2(w / 2, h / 2 - radius * sin(a) * deep) * _k.s, 0, Vector2(deep, cos(a) * deep))
		_k.at = Vector2(0, 0)
		across(_k, Rect2(-w / 2, -f / 2, w, f), [[0.0, "0a0b0c"], [0.14, "2a2e30"], [0.5, "1c1f21"], [0.86, "24282a"], [1.0, "0a0b0c"]])
		_flat(Rect2(-w / 2, -f / 2, w, 1), Color(1, 1, 1, 0.11))
		_flat(Rect2(-w / 2, f / 2 - 1, w, 1), Color.BLACK)
		_k.ink(str(j), 0, fs * 0.36, fs, 700, Color("565b5d") if i < _lead else Kit.PRINT, 0.5)
	_k.c.draw_set_transform(Vector2.ZERO)
	down(_k, Rect2(0, 0, w, h), [[0.0, "000000ee"], [0.16, "00000077"], [0.36, "00000000"], [0.47, "ffffff12"], [0.58, "00000000"], [0.82, "00000066"], [1.0, "000000ee"]])


func _draw_gear(i: int, w: float) -> void:
	var h := _r.size.y * 0.8
	_flat(Rect2(0, 0, w, h), Color("050607"))
	var y := fposmod(_at(i).y * 12, 6.0) - 6.0
	while y < h:
		for q in [[0, 1, "ffe39a"], [1, 2, "c99a35"], [3, 1, "5d4413"]]:
			_flat(Rect2(1, y + q[0], w - 2, q[1]), Color(q[2]))
		y += 6
	down(_k, Rect2(0, 0, w, h), [[0.0, "000000dd"], [0.34, "00000000"], [0.62, "00000000"], [1.0, "000000dd"]])


func _flat(r: Rect2, color: Color) -> void:
	_k.c.draw_rect(Rect2(_k.px(r.position), r.size * _k.s), color)


## Rechteck mit Verlauf von links nach rechts
static func across(k: Kit, r: Rect2, stops: Array) -> void:
	for i in range(1, stops.size()):
		var a := Color(stops[i - 1][1])
		var b := Color(stops[i][1])
		var x0: float = r.position.x + r.size.x * stops[i - 1][0]
		var x1: float = r.position.x + r.size.x * stops[i][0]
		k.c.draw_polygon(k.pxs([Vector2(x0, r.position.y), Vector2(x1, r.position.y), Vector2(x1, r.end.y), Vector2(x0, r.end.y)]), PackedColorArray([a, b, b, a]))


## Rechteck mit Verlauf von oben nach unten
static func down(k: Kit, r: Rect2, stops: Array) -> void:
	for i in range(1, stops.size()):
		var a := Color(stops[i - 1][1])
		var b := Color(stops[i][1])
		var y0: float = r.position.y + r.size.y * stops[i - 1][0]
		var y1: float = r.position.y + r.size.y * stops[i][0]
		k.c.draw_polygon(k.pxs([Vector2(r.position.x, y0), Vector2(r.end.x, y0), Vector2(r.end.x, y1), Vector2(r.position.x, y1)]), PackedColorArray([a, a, b, b]))


## Gehäuse: Lötfüße oben und unten, Stahlrahmen, Achse, zwei Lagerböcke mit Schrauben
static func housing(k: Kit, x: float, y: float, w: float, h: float, n: int) -> void:
	var m := frame(w, n)
	for i in n:
		for j in [-1, 0, 1]:
			var u: float = x + m.s + i * (m.b + m.r) + m.b / 2 + j * m.b * 0.29
			for v in [y - 11, y + h + 5]:
				down(k, Rect2(u - 2.2, v + 1, 6, 7), [[0.0, "000000aa"], [1.0, "000000aa"]])
				across(k, Rect2(u - 2.5, v, 5, 6), [[0.0, "8f6a20"], [0.4, "ffe39a"], [1.0, "a87d27"]])
	var shell := func(d: float, e: float) -> Array: return Kit.cham(x - d, y - d, w + 2 * d, h + 2 * d, e)
	for i in 6:                                      # weicher Schatten
		k.area(shell.call(5 + i * 1.2, 7).map(func(q): return q + Vector2(0, 3)), Color(0, 0, 0, 0.16), false)
	k.area(shell.call(5, 6), Color("050607"))
	k.fade(shell.call(4.4, 6), ["eef0ef", "8d9397", "6c7275", "4b5053", "9aa0a3"])
	k.area(shell.call(2.6, 5), Color("050607"))
	down(k, Rect2(x, y + h / 2 - 4, w, 8), [[0.0, "25282a"], [0.35, "dfe3e3"], [1.0, "1b1d1f"]])
	for right in [false, true]:
		var bw: float = m.s - 0.5
		var u: float = x + w - m.s + 1.5 if right else x - 1
		across(k, Rect2(u, y - 1, bw, h + 2), [[0.0, "4d5356" if right else "a9afb2"], [0.5, "73797c"], [1.0, "8d9397" if right else "34383a"]])
		var c := u + bw / 2
		for v in [] if h < 44 else [y + 8, y + h - 8]:
			var r := minf(3.8, bw * 0.33)
			k.dot(Vector2(c, v), r + 1, Color("0a0b0c"))
			k.dot(Vector2(c, v), r, Color("c3c8ca"))
			var d := Vector2.from_angle(0.5 if right else -0.7) * r
			k.line([Vector2(c, v) - d, Vector2(c, v) + d], Color("1b1d1f"), 1.4)
		k.dot(Vector2(c, y + h / 2), minf(5, bw * 0.42), Color("0a0b0c"))
		k.dot(Vector2(c, y + h / 2), minf(3.6, bw * 0.3), Color("d8a63a"))
