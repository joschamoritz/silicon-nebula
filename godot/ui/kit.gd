class_name Kit
extends RefCounted
## Zeichenwerkzeug des Platinenmenüs. Alle Maße sind Punkte wie im Browser;
## gezeichnet wird in echten Gerätepixeln (Faktor s), damit Linien und Schrift scharf bleiben.

const GOLD := Color("d8a63a")
const PRINT := Color("f4f5f3")
const MATT := Color("b3b6b6")
const CELL := Color("ffb02e")
const CORE := Color("ffe9b8")

static var calm := false       ## Reduzierte Bewegung, siehe main.gd: kein Wackeln, Pulsieren und Fahren
static var parts: Dictionary
static var disc: Dictionary              ## Einzelteile der Scheibe, art/disc
static var sheet: Texture2D
static var _fonts := {}

var s := 1.0                   ## Gerätepixel je Punkt
var c: CanvasItem              ## Ziel der Zeichenbefehle
var at := Vector2.ZERO         ## Ursprung
var veil := 1.0                ## Deckkraft für Teile, Punkte und Schrift
var rec = null                 ## sammelt die Schmuckbahnen, auf denen später Signale laufen
var _tone := Vector2.ONE
var _gold := _ramp([[0.0, "c99a35"], [0.3, "a87d27"], [0.55, "bd8f30"], [0.8, "8f6a20"], [1.0, "a57b27"]])
var _shine := _ramp([[0.0, "ffe39a"], [0.4, "d9ac4c"], [0.6, "f3cb71"], [1.0, "c4963b"]])


func _init(scale: float) -> void:
	s = scale
	if not sheet:
		sheet = load("res://art/menu/parts.webp")
		parts = JSON.parse_string(FileAccess.get_file_as_string("res://data/menu-parts.json"))
		for n in ["ring", "rotor", "wisch", "licht", "nabe", "spiel-ring", "spiel-rotor", "spiel-licht", "spiel-nabe"]:
			disc[n] = load("res://art/disc/%s.png" % n)


## Zeichenfläche beginnen; w, h bestimmen den Verlauf des Goldtons
func on(target: CanvasItem, w: float, h: float, origin := Vector2.ZERO) -> void:
	c = target
	at = origin
	_tone = Vector2(w * 0.9, h)


static func _ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(q): return q[0]))
	g.colors = PackedColorArray(stops.map(func(q): return Color(q[1])))
	return g


static func radial(stops: Array, size := 128) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = _ramp(stops)
	t.width = size
	t.height = size
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


func px(p: Vector2) -> Vector2:
	return (p + at) * s


func pxs(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list:
		out.append(px(p))
	return out


# ---------------------------------------------------------------- Teile aus dem Bogen
func put(n: String, x: float, y: float, k := 1.0, tint := Color.WHITE) -> void:
	var m: Array = parts[n]
	var size := Vector2(m[2], m[3]) * k / 3.0
	c.draw_texture_rect_region(sheet, Rect2(px(Vector2(x, y) - size / 2.0), size * s), Rect2(m[0], m[1], m[2], m[3]), Color(tint, tint.a * veil))


## Wie put, aber auf ein Rechteck beschnitten
func put_cut(n: String, x: float, y: float, k: float, room: Rect2) -> void:
	var m: Array = parts[n]
	var size := Vector2(m[2], m[3]) * k / 3.0
	var from := Vector2(x, y) - size / 2.0
	var cut := Rect2(from, size).intersection(room)
	if cut.has_area():
		c.draw_texture_rect_region(sheet, Rect2(px(cut.position), cut.size * s), Rect2(Vector2(m[0], m[1]) + (cut.position - from) * 3.0 / k, cut.size * 3.0 / k), Color(1, 1, 1, veil))


## Gedrehtes Bild, r = halbe Breite
func turn(tex: Texture2D, p: Vector2, r: float, angle: float) -> void:
	c.draw_set_transform(px(p), angle)
	c.draw_texture_rect(tex, Rect2(Vector2.ONE * -r * s, Vector2.ONE * 2 * r * s), false)
	c.draw_set_transform(Vector2.ZERO)


## Ruhende Scheibe mit leerer Rille, r = halbe Bildbreite. set: "" mit Schatten (Bild 74/54 der Scheibe) oder "spiel-" ohne
func fan(set: String, p: Vector2, r: float, turn := 0.0, tint := Color.WHITE, rim := true) -> void:
	if rim:
		glow(disc[set + "ring"], p, r, tint)
		ring(p, r * (47.75 / 54 if set else 47.75 / 74), Color(Color("3b3a37"), tint.a), r * (2.5 / 54 if set else 2.5 / 74))
	c.draw_set_transform(px(p), turn)
	c.draw_texture_rect(disc[set + "rotor"], Rect2(Vector2.ONE * -r * s, Vector2.ONE * 2 * r * s), false, Color(tint, tint.a * veil))
	c.draw_set_transform(Vector2.ZERO)
	for n in ["licht", "nabe"]:
		glow(disc[set + n], p, r, tint)


## Rahmenteil auf beliebige Größe. Kühlrippen werden gekachelt, damit ihr Abstand stimmt
func nine(n: String, x: float, y: float, w: float, h: float, k := 1.0) -> void:
	var src := Vector2(parts[n][0], parts[n][1])
	var m := 16.0 * k
	var e := 64.0 * k
	var x0 := x - m
	var y0 := y - m
	var iw := w + 2 * m - 2 * e
	var ih := h + 2 * m - 2 * e
	var d := func(a: float, b: float, sw: float, sh: float, dx: float, dy: float, dw: float, dh: float) -> void:
		if dw > 0 and dh > 0:
			c.draw_texture_rect_region(sheet, Rect2(px(Vector2(dx, dy)), Vector2(dw, dh) * s), Rect2(src + Vector2(a, b) * 3.0, Vector2(sw, sh) * 3.0), Color(1, 1, 1, veil))
	for q in [[0.0, 64.0, x0, e], [64.0, 32.0, x0 + e, iw], [96.0, 64.0, x0 + e + iw, e]]:
		d.call(q[0], 0.0, q[1], 64.0, q[2], y0, q[3], e)
		if n == "kuehler":
			var v := 0.0
			while v < ih - 0.01:
				var part := minf(32.0 * k, ih - v)
				d.call(q[0], 64.0, q[1], part / k, q[2], y0 + e + v, q[3], part + 0.3)
				v += 32.0 * k
		else:
			d.call(q[0], 64.0, q[1], 32.0, q[2], y0 + e, q[3], ih)
		d.call(q[0], 96.0, q[1], 64.0, q[2], y0 + e + ih, q[3], e)


## Höhe, bei der die Rippen aufgehen
static func rib(h: float, k := 1.0) -> float:
	return roundf((h - 96 * k) / (8 * k)) * 8 * k + 96 * k


# ---------------------------------------------------------------- Linienzüge
## Ecken eines rechtwinkligen Zugs um r abschrägen
static func bend(p: Array, r := 12.0) -> Array:
	var o := [p[0]]
	for i in range(1, p.size() - 1):
		var a: Vector2 = p[i - 1]
		var b: Vector2 = p[i]
		var e: Vector2 = p[i + 1]
		var l1 := a.distance_to(b)
		var l2 := e.distance_to(b)
		if l1 == 0 or l2 == 0:
			continue
		var m := minf(r, minf(l1 / 2, l2 / 2))
		if absf((b - a).cross(e - b)) < 0.01 or (a.x != b.x and a.y != b.y) or (e.x != b.x and e.y != b.y):
			o.append(b)
			continue
		o.append(b + (a - b) / l1 * m)
		o.append(b + (e - b) / l2 * m)
	o.append(p[-1])
	return o


## Parallel versetzter Linienzug, damit Bündel auch um Ecken gleichen Abstand halten
static func shift(p: Array, d: float) -> Array:
	var n := []
	for i in range(1, p.size()):
		var v: Vector2 = p[i] - p[i - 1]
		n.append(Vector2(-v.y, v.x) / maxf(v.length(), 0.0001))
	var out := []
	for i in p.size():
		var a: Vector2 = n[maxi(0, i - 1)]
		var b: Vector2 = n[mini(n.size() - 1, i)]
		out.append(p[i] + (a + b) / (1 + a.dot(b)) * d)
	return out


func line(list: Array, color: Color, w: float) -> void:
	c.draw_polyline(pxs(list), color, w * s, true)


func trace(p: Array, w := 1.5, dim := 1.0) -> void:
	if rec != null and w < 2 and dim > 0.6:
		rec.append(p)
	# In kurze Stücke geteilt, damit der Goldton über lange Bahnen wandert
	var fine := [p[0]]
	for i in range(1, p.size()):
		var n := maxi(1, ceili(p[i].distance_to(p[i - 1]) / 40.0))
		for j in range(1, n + 1):
			fine.append(p[i - 1].lerp(p[i], float(j) / n))
	var g := PackedColorArray()
	var h := PackedColorArray()
	for q in fine:
		var t: float = q.dot(_tone) / _tone.length_squared()
		g.append(Color(_gold.sample(t), dim))
		h.append(Color(_shine.sample(t), dim))
	line(p.map(func(q): return q + Vector2(0.7, 1)), Color(0, 0, 0, 0.55), w + 1.4)
	c.draw_polyline_colors(pxs(fine), g, w * s, true)
	c.draw_polyline_colors(pxs(fine.map(func(q): return q - Vector2(w * 0.16, w * 0.18))), h, w * 0.38 * s, true)


## Bündel: n Bahnen, an den Enden vs und ve gestaffelt mit Durchkontaktierung
func bundle(p: Array, n := 5, o := {}) -> void:
	var b := bend(p, o.get("r", 14.0))
	var stag: float = o.get("stag", 7.0)
	for i in n:
		var q := shift(b, (i - (n - 1) / 2.0) * o.get("pitch", 5.2))
		if o.get("vs"):
			q[0] += (q[1] - q[0]).normalized() * i * stag
		if o.get("ve"):
			q[-1] += (q[-2] - q[-1]).normalized() * i * stag
		trace(q, o.get("w", 1.5), o.get("dim", 1.0))
		if o.get("vs"):
			put("via", q[0].x, q[0].y, 0.9)
		if o.get("ve"):
			put("via", q[-1].x, q[-1].y, 0.9)


func vias(x: float, y: float, cols: int, rows: int, d := 8.5) -> void:
	grid("punkt", x, y, cols, rows, d, d, 0.95)


func grid(n: String, x: float, y: float, cols: int, rows: int, dx: float, dy: float, k := 1.0) -> void:
	for j in rows:
		for i in cols:
			put(n, x + i * dx, y + j * dy, k)


static func length(p: Array) -> float:
	var l := 0.0
	for i in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l


## Stück eines Linienzugs zwischen zwei Strecken ab dem Anfang
static func span(p: Array, from: float, to: float) -> Array:
	var out := []
	var d := 0.0
	for i in range(1, p.size()):
		var l: float = p[i].distance_to(p[i - 1])
		if l > 0 and d + l > from and d < to:
			if not out:
				out.append(p[i - 1].lerp(p[i], maxf(0, from - d) / l))
			out.append(p[i - 1].lerp(p[i], minf(1, (to - d) / l)))
		d += l
	return out


# ---------------------------------------------------------------- Flächen
static func cham(x: float, y: float, w: float, h: float, e: float) -> Array:
	return [Vector2(x + e, y), Vector2(x + w - e, y), Vector2(x + w, y + e), Vector2(x + w, y + h - e), Vector2(x + w - e, y + h), Vector2(x + e, y + h), Vector2(x, y + h - e), Vector2(x, y + e)]


static func oct(p: Vector2, r: float) -> Array:
	return cham(p.x - r, p.y - r, 2 * r, 2 * r, r * 0.5858)


static func shut(p: Array) -> Array:
	return p + [p[0]]


func area(p: Array, color: Color, soft := true) -> void:
	c.draw_colored_polygon(pxs(p), color)
	if soft:
		c.draw_polyline(pxs(shut(p)), color, 1.0, true)


## Fläche mit senkrechtem Verlauf in gleichen Abständen
func fade(p: Array, colors: Array) -> void:
	var top := INF
	var low := -INF
	for q in p:
		top = minf(top, q.y)
		low = maxf(low, q.y)
	var g := _ramp(range(colors.size()).map(func(i): return [i / float(colors.size() - 1), colors[i]]))
	var tint := func(list: PackedVector2Array) -> PackedColorArray:
		var out := PackedColorArray()
		for q in list:
			out.append(g.sample((q.y - top) / (low - top)))
		return out
	var step := (low - top) / (colors.size() - 1)
	for i in colors.size() - 1:
		var y := top + i * step
		for cut in Geometry2D.intersect_polygons(PackedVector2Array(p), PackedVector2Array([Vector2(-9999, y), Vector2(9999, y), Vector2(9999, y + step), Vector2(-9999, y + step)])):
			c.draw_polygon(pxs(Array(cut)), tint.call(cut))
	var edge := PackedVector2Array(shut(p))
	c.draw_polyline_colors(pxs(Array(edge)), tint.call(edge), 1.0, true)


func dot(p: Vector2, r: float, color: Color) -> void:
	c.draw_circle(px(p), r * s, Color(color, color.a * veil), true, -1, true)


func ring(p: Vector2, r: float, color: Color, w: float, from := 0.0, to := TAU) -> void:
	c.draw_arc(px(p), r * s, from, to, 64, Color(color, color.a * veil), w * s, true)


func glow(tex: Texture2D, p: Vector2, r: float, color := Color.WHITE, ry := -1.0) -> void:
	var size := Vector2(r, r if ry < 0 else ry)
	c.draw_texture_rect(tex, Rect2(px(p - size), size * 2 * s), false, color)


func frame(x: float, y: float, w: float, h: float, e := 5.0, a := 0.34) -> void:
	line(shut(cham(x, y, w, h, e)), Color(PRINT, a), 0.8)


## Kupferfläche unter dem Lack: nur eine Spur heller, mit Lichtkante
func pour(x: float, y: float, w: float, h: float, e := 14.0) -> void:
	var q := cham(x, y, w, h, e)
	area(q, Color(1, 1, 1, 0.016), false)
	line(shut(q.map(func(v): return v + Vector2(0.6, 0.7))), Color(0, 0, 0, 0.6), 1)
	line(shut(q), Color(1, 1, 1, 0.055), 0.8)


## Bestückung für freie Flächen, seed wählt das Muster
func fill(x: float, y: float, w: float, h: float, seed := 0) -> void:
	var cols := floori(w / 27)
	var rows := floori(h / 26)
	if cols < 1 or rows < 1:
		return
	for j in rows:
		for i in cols:
			var a := x + w / cols * (i + 0.5)
			var b := y + h / rows * (j + 0.5)
			var t := (i * 5 + j * 3 + seed + (i * j) % 4) % 9
			if t < 3:
				put("r1", a - 5.5, b, 0.8)
				put("r1", a + 5.5, b, 0.8)
			elif t < 5:
				put("c1", a, b, 0.85)
			elif t == 5:
				frame(a - 9, b - 7, 18, 14, 2, 0.4)
			elif t == 6:
				put("c2", a, b, 0.8)
			elif t == 7:
				put("via", a - 5, b, 0.9)
				put("via", a + 5, b, 0.9)
			else:
				vias(a - 6, b - 6, 3, 3, 6)


# ---------------------------------------------------------------- Schrift
static func font(weight: int, gap: int) -> FontVariation:
	var key := weight * 100 + gap
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://font/Sora.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		f.spacing_glyph = gap
		f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		_fonts[key] = f
	return _fonts[key]


func _face(size: float, weight: int, gap: float) -> FontVariation:
	return font(weight, roundi(gap * size * s))


func wide(t: String, size: float, weight: int, gap := 0.0) -> float:
	return _face(size, weight, gap).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * s)).x / s


## Text auf Grundlinie y. align: 0 links, 0.5 Mitte, 1 rechts
func ink(t: String, x: float, y: float, size: float, weight: int, color: Color, align := 0.0, gap := 0.0) -> void:
	var f := _face(size, weight, gap)
	c.draw_string(f, px(Vector2(x - wide(t, size, weight, gap) * align, y)), t, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * s), Color(color, color.a * veil), 3, 0, 0, 1.0)


## Textzeile, deren Kasten bei y beginnt und lh Punkte hoch ist (wie line-height in CSS)
func row(t: String, x: float, y: float, lh: float, size: float, weight: int, color: Color, align := 0.0, gap := 0.0) -> void:
	ink(t, x, y + lh / 2 + size * 0.34, size, weight, color, align, gap)


## Umbruch in möglichst gleich lange Zeilen
func wrap(t: String, width: float, size: float, weight: int, gap := 0.0) -> Array:
	if wide(t, size, weight, gap) <= width:
		return [t]
	var words := t.split(" ")
	var best := [t]
	var least := INF
	for i in range(1, words.size()):
		var two := [" ".join(words.slice(0, i)), " ".join(words.slice(i))]
		var long := maxf(wide(two[0], size, weight, gap), wide(two[1], size, weight, gap))
		if long < least:
			least = long
			best = two
	return best


## Umbruch, der jede Zeile füllt
func lines(t: String, width: float, size: float, weight: int) -> Array:
	var out := [""]
	for w in t.split(" "):
		var more: String = w if out[-1] == "" else out[-1] + " " + w
		if out[-1] == "" or wide(more, size, weight) <= width:
			out[-1] = more
		else:
			out.append(w)
	return out


## Wie cubic-bezier in CSS
static func ease_css(x: float, x1: float, y1: float, x2: float, y2: float) -> float:
	var lo := 0.0
	var hi := 1.0
	for i in 16:
		var t := (lo + hi) / 2
		if 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t < x:
			lo = t
		else:
			hi = t
	var u := (lo + hi) / 2
	return 3 * (1 - u) * (1 - u) * u * y1 + 3 * (1 - u) * u * u * y2 + u * u * u
