class_name Reader
extends Node2D
## Lesefeld der Lizenzseiten: gesetzter Text zum Wischen, dazu die Stahlkugel als Rollbalken.

const PAD := Vector4(18, 22, 44, 30)     ## links, oben, rechts, unten

var rect: Rect2                ## Mulde in Punkten
var rail: Vector3              ## x, oben, unten der Goldbahn
var at := 0.0                  ## gerollte Punkte
var most := 0.0
var hot := -1                  ## Zeile unter dem Finger
var speed := 0.0
var _s := 1.0
var _list: Array[Dictionary] = []
var _rows: Array[Vector2] = []
var _ball := false
var _held := false
var _from := 0.0
var _last := 0.0
var _pulled := 0.0             ## Weg seit dem letzten Bild


func _init(d: Dictionary, k: Kit) -> void:
	rect = d.r
	rail = d.rail
	_s = k.s
	scale = Vector2.ONE / _s
	material = ShaderMaterial.new()
	material.shader = load("res://ui/read.gdshader")
	for q in [["top", rect.position.y * _s], ["low", rect.end.y * _s], ["s", _s]]:
		material.set_shader_parameter(q[0], q[1])
	var y := PAD.y
	var room := 0.0
	for b in d.blocks:
		y += maxf(room, b.before)
		var p := TextParagraph.new()
		var size := roundi(b.size * _s)
		var font := Kit.font(b.weight, roundi(b.gap * b.size * _s))
		p.width = (rect.size.x - PAD.x - PAD.z) * _s
		p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		p.add_string(b.t, font, size)
		var extra: float = b.lh * b.size * _s - font.get_height(size)
		p.line_spacing = extra
		if b.has("row"):
			_rows.append(Vector2(y - b.before, y))
		var h: float = p.get_line_count() * b.lh * b.size
		_list.append({"t": b.t, "p": p, "y": y, "h": h, "lift": extra / 2, "color": b.color, "row": b.get("row", -1), "end": b.has("end")})
		y += h
		room = b.after
		if b.has("end"):
			y += room
			room = 0
			_rows[-1].y = y
	most = maxf(0, y + maxf(room, 0) + PAD.w - rect.size.y)
	if most < 4:
		most = 0
	set_process(false)


func _draw() -> void:
	for q in _list:
		var y: float = q.y - at
		if y + q.h < -20 or y > rect.size.y:
			continue
		var color: Color = Kit.CORE if q.row >= 0 and q.row == hot else q.color
		q.p.draw(get_canvas_item(), Vector2(rect.position.x + PAD.x, rect.position.y + y) * _s + Vector2(0, q.lift), color)
		if q.end:
			var line: float = (rect.position.y + y + q.h + 8.5) * _s
			draw_line(Vector2((rect.position.x + PAD.x) * _s, line), Vector2((rect.end.x - PAD.z) * _s, line), Color(1, 1, 1, 0.07), _s)


func ball() -> Vector2:
	return Vector2(rail.x, lerpf(rail.y, rail.z, at / maxf(1, most)))


func scroll(to: float) -> void:
	at = clampf(to, 0, most)
	queue_redraw()


## Zeile an dieser Stelle, sonst -1
func row(p: Vector2) -> int:
	if rect.has_point(p) and p.x < rect.end.x - PAD.z + 18:
		for i in _rows.size():
			var y := p.y - rect.position.y + at
			if y >= _rows[i].x and y < _rows[i].y:
				return i
	return -1


## Absätze für Bildschirmleser: t, Lage r, row (antippbare Zeile, sonst -1), at (Rollstand, bei dem er oben steht). Name und Lizenz einer Zeile gehören zusammen
func said() -> Array:
	var out := []
	for i in _list.size():
		var q := _list[i]
		if q.end:
			continue
		var kind: String = ", " + _list[i + 1].t if q.row >= 0 else ""
		var h: float = _rows[q.row].y - _rows[q.row].x if q.row >= 0 else q.h
		out.append({"nr": i, "t": q.t + kind, "row": q.row, "at": q.y - PAD.y, "r": Rect2(rect.position.x + PAD.x, rect.position.y + q.y - at, rect.size.x - PAD.x - PAD.z, h)})
	return out


## Berührung beginnt. Hält ein rollender Text an, löst sie keine Zeile aus.
func grab(p: Vector2) -> bool:
	if not rect.has_point(p):
		return false
	var rolling := absf(speed) > 20
	speed = 0
	_held = true
	_ball = most > 0 and absf(p.x - rail.x) < 22
	_from = p.y + at
	_last = p.y
	hot = -1 if rolling or _ball else row(p)
	if _ball:
		_slide(p)
	set_process(true)
	queue_redraw()
	return true


func _slide(p: Vector2) -> void:
	scroll((p.y - rail.y) / (rail.z - rail.y) * most)


func drag(p: Vector2, start: Vector2) -> void:
	if _ball:
		_slide(p)
	elif hot < 0 or absf(p.y - start.y) > 8:
		if hot >= 0:
			_from = p.y + at
			hot = -1
		_pulled += _last - p.y
		scroll(_from - p.y)
	_last = p.y


## Berührung endet, liefert die angetippte Zeile
func drop(p: Vector2) -> int:
	var tapped := hot if hot >= 0 and row(p) == hot else -1
	_held = false
	hot = -1
	queue_redraw()
	return tapped


func _process(delta: float) -> void:
	if _held:
		speed = lerpf(speed, 0.0 if _ball else _pulled / maxf(delta, 0.001), 0.35)
		_pulled = 0
	elif absf(speed) > 20 and not Kit.calm:
		scroll(at + speed * delta)
		speed *= exp(-delta * 2.2)
	else:
		speed = 0
		set_process(false)
