class_name Praise
extends RefCounted
## Lob unterwegs: Das Wort steht in mattem Kupfer auf der Platine. Wer die Stelle ohne Verlust schafft, dem leuchtet es auf
## und bleibt matt an, bis das Level neu beginnt.

var _v: LevelView
var _all: Array[Dictionary] = []


func _init(view: LevelView, spots: Array) -> void:
	_v = view
	for p in spots:
		var map: Texture2D = load("res://art/level%d%s/praise%d.png" % [view.nr + 1, "en" if Slabs.english else "", p.row])
		var wide: float = 3.6 + p.reach
		var f := Fields.make(view, "praise", 5, map)
		f.add(Rect2(p.x - 5.0 - p.side * p.reach / 2.0 - wide / 2.0, p.y - 0.85, wide, 1.7))
		f.shader.set_shader_parameter("wide", wide)
		f.shader.set_shader_parameter("side", p.side)
		f.hide()
		_all.append({"row": p.row, "y": p.y, "wide": wide, "light": f, "t": -1.0})


func light(row: float) -> void:
	for l in _all:
		if l.row == row:
			l.t = 0.0


## Der Strom läuft vom Abzweig ins Wort. Bei ruhiger Darstellung blendet es nur ein
func draw_frame(dt: float) -> void:
	for l in _all:
		if l.t < 0.0:
			continue
		l.t += dt
		l.light.visible = absf(l.y - _v.cam.y) < _v.tall + 1.0
		var rest := 0.36 + 0.64 * (1.0 - LevelView._ramp(0.9, 2.3, l.t))
		l.light.shader.set_shader_parameter("front", 99.0 if Kit.calm else LevelView._ramp(0.0, 0.75, l.t) * (l.wide + 0.6))
		l.light.shader.set_shader_parameter("power", (LevelView._ramp(0.0, 0.5, l.t) * 0.8 if Kit.calm else 1.0) * rest)
