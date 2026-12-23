class_name Pen
extends Node2D
## Zeichenfläche für Bauteile, die aus vielen Strichen und Bildern bestehen. Alle Maße in Feldern, y nach unten.
## Gezeichnet wird in Bildpunkten, damit die Kantenglättung schmal bleibt.

const DOTS := 300.0            ## Bildpunkte je Feld in art/extra

static var soft: Texture2D     ## weicher runder Schein

var m := 1.0                   ## Bildpunkte je Feld
var _what: Callable


static func make(parent: Node2D, order: int, what: Callable) -> Pen:
	var p := Pen.new()
	p.z_index = order
	p._what = what
	if not soft:
		soft = Kit.radial([[0.0, "ffffffff"], [0.25, "ffffffa8"], [0.5, "ffffff52"], [0.75, "ffffff16"], [1.0, "ffffff00"]])
	parent.add_child(p)
	return p


func refresh() -> void:
	m = get_parent().scale.x
	scale = Vector2.ONE / m
	queue_redraw()


func _draw() -> void:
	_what.call()


## Bild in seiner eigenen Größe, k vergrößert, turn im Uhrzeigersinn
func img(t: Texture2D, x: float, y: float, k := 1.0, turn := 0.0, color := Color.WHITE) -> void:
	if color.a <= 0.0 or k <= 0.0:
		return
	var size := t.get_size() / DOTS * k * m
	draw_set_transform(Vector2(x, y) * m, turn)
	draw_texture_rect(t, Rect2(-size / 2.0, size), false, color)
	draw_set_transform(Vector2.ZERO)


## Bild auf w × h Felder
func fit(t: Texture2D, x: float, y: float, w: float, h: float, turn := 0.0, color := Color.WHITE) -> void:
	draw_set_transform(Vector2(x, y) * m, turn)
	draw_texture_rect(t, Rect2(Vector2(-w, -h) * m / 2.0, Vector2(w, h) * m), false, color)
	draw_set_transform(Vector2.ZERO)


## Bild, das nur zwischen den Spalten x0 und x1 zu sehen ist
func cut(t: Texture2D, x: float, y: float, x0: float, x1: float) -> void:
	var size := t.get_size() / DOTS
	var a := maxf(x - size.x / 2.0, x0)
	var b := minf(x + size.x / 2.0, x1)
	if b > a:
		draw_texture_rect_region(t, Rect2(Vector2(a, y - size.y / 2.0) * m, Vector2(b - a, size.y) * m), Rect2((a - x + size.x / 2.0) * DOTS, 0, (b - a) * DOTS, size.y * DOTS))


func glow(x: float, y: float, r: float, color: Color) -> void:
	draw_texture_rect(soft, Rect2(Vector2(x - r, y - r) * m, Vector2.ONE * 2.0 * r * m), false, color)


func dot(x: float, y: float, r: float, color: Color) -> void:
	draw_circle(Vector2(x, y) * m, r * m, color, true, -1.0, true)


func ring(x: float, y: float, r: float, color: Color, w: float, from := 0.0, to := TAU, round_ends := false) -> void:
	draw_arc(Vector2(x, y) * m, r * m, from, to, maxi(8, int(absf(to - from) * 14.0)), color, w * m, true)
	if round_ends:
		for a: float in [from, to]:
			dot(x + cos(a) * r, y + sin(a) * r, w / 2.0, color)


func line(p: PackedVector2Array, color: Color, w: float, round_ends := false) -> void:
	if p.size() < 2:
		return
	var q := PackedVector2Array()
	q.resize(p.size())
	for i in p.size():
		q[i] = p[i] * m
	draw_polyline(q, color, maxf(1.0, w * m), true)
	if round_ends:
		for e: Vector2 in [p[0], p[-1]]:
			dot(e.x, e.y, w / 2.0, color)


## Strich, dessen Farbe von a nach b ausläuft
func fade(a: Vector2, b: Vector2, color: Color, w: float) -> void:
	draw_polyline_colors([a * m, b * m], [color, Color(color, 0.0)], w * m, true)


func area(p: PackedVector2Array, color: Color) -> void:
	var q := PackedVector2Array()
	for e in p:
		q.append(e * m)
	draw_colored_polygon(q, color)
