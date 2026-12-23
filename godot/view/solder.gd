class_name Solder
extends RefCounted
## Lötpunkte: Zinnnaht zwischen zwei Wänden. Sie wird an der Berührstelle flüssig, reißt dort auf und zieht sich zurück.

var _v: LevelView
var _g: Rules
var _seams: Array[Dictionary] = []


func _init(view: LevelView) -> void:
	_v = view
	_g = view.g
	for l in _g.solders:
		var n: float = l.x1 - l.x0 + 1.0
		var across: bool = n == 1.0 and not _wall(l.x0 - 1, l.y) and not _wall(l.x0 + 1, l.y) and _wall(l.x0, l.y - 1) and _wall(l.x0, l.y + 1)
		var size := Vector2(1.5, n + 0.5) if across else Vector2(n + 0.5, 1.5)
		var f := Fields.make(view, "solder", 25)
		f.position = Vector2((l.x0 + l.x1) / 2.0, l.y)
		f.add(Rect2(-size / 2.0, size))
		for u in [["quer", 1.0 if across else 0.0], ["n", n], ["an", (n - 1.0) / 2.0], ["seite", -0.3], ["heiss", Vector3(Machines.TONE.hot.r, Machines.TONE.hot.g, Machines.TONE.hot.b)]]:
			f.shader.set_shader_parameter(u[0], u[1])
		_seams.append({"l": l, "f": f, "on": false, "across": across})


func _wall(x: float, y: float) -> bool:
	var r := int(y)
	var c := int(x) + 5
	return r < 0 or r >= _g.rows.size() or c < 0 or c > 10 or _g.rows[r][c] == "#"


func draw_frame() -> void:
	for s in _seams:
		var l: Dictionary = s.l
		var f: Fields = s.f
		f.visible = absf(l.y - _v.cam.y) < _v.tall + 1.0
		if l.left > 0.0 and not s.on:
			s.on = true
			f.shader.set_shader_parameter("an", clampf(_g.x - l.x0, 0.0, l.x1 - l.x0))
			f.shader.set_shader_parameter("seite", -0.3 if (_g.x < l.x0 if s.across else _g.y > l.y) else 0.3)
		var k: float = 1.0 if l.open else 1.0 - l.left / Rules.SOLDER if l.left > 0.0 else 0.0
		# Ruhige Fassung: kein Fließen, das Zinn blendet auf die Pads über
		f.shader.set_shader_parameter("k", 0.0 if Kit.calm and k < 1.0 else k)
		f.shader.set_shader_parameter("da", 1.0 - k if Kit.calm else 1.0)
		f.shader.set_shader_parameter("px", 1.0 / _v.scale.x)
