class_name Menu
extends Control
## Das Platinenmenü: Die Karte wird einmal eingesteckt, danach sind Lötstellen und Leitungen die Bedienung.
## host ist main.gd: levels, progress, enable_tilt, set_zero, tilt_vec, tilt_on, has_pose,
## set_option, play(level, fresh), pause_game.

signal clicked(freq: float, loud: float)       ## Tastenton
signal ticked(ms: int, power: float)           ## feines Ticken in der Hand

const CAP := {"start": "Los", "tilt": "Neigen", "finger": "Finger", "zero": "Nullpunkt setzen", "ready": "Weiter|nächstes", "done": "Zurück", "back": "Zurück", "play": "Weiter|Pause", "next": "Weiter|nächstes", "again": "Nochmal", "levels": "Level wählen",
	"begin": "Los", "goon": "Weiter|Pause", "resume": "Weiter|Pause", "anew": "Noch einmal", "onward": "Weiter|nächstes"}
## Tasten, die etwas verwerfen: Rückfrage auf der Taste und Folge unter dem Lüfter
const SURE := {"new": ["Wirklich neu?", "Die offene Runde endet"], "again": ["Wirklich neu?", "Dieser Versuch endet"], "levels": ["Wirklich raus?", "Dieser Versuch endet"], "wipe": ["Wirklich löschen?", "Das ist endgültig"]}
const GRADES := ["g0", "g1", "g2"]    ## Schwierigkeit: Entspannt, Normal, Anspruchsvoll
const TRAVEL := 70.0
const ROLL := 0.32             ## so lange rollt die Kugel nach dem Setzen in die Mitte
const SAID := 1.6              ## so lange steht „Gesetzt“ da
const DR := Pages.DR

## Eine gezeichnete Seite: zwei ruhende Bilder, dazwischen der Strom, darüber Tasten und Schrift
class Page extends Node2D:
	var name_: String
	var d: Dictionary
	var lit := {}              ## id -> Fortschritt des Stroms 0..1
	var dots := {}             ## Leitung -> Phase des Signals
	var state := {}            ## Index der Taste -> Deckkraft des Zinns
	var shake := {}
	var out := {}              ## Leitungen, deren Strom wieder zurückgeht
	var rec := []              ## Schmuckbahnen, auf denen Signale laufen dürfen
	var sigs := []             ## laufende Signale
	var age := 0.0
	var since := 9.0           ## Sekunden seit dem Setzen des Nullpunkts
	var roll := Vector2.ZERO   ## Lage der Kugel, bevor er gesetzt wurde
	var read: Reader
	var flow: Node2D
	var over: Node2D


var host: Node
var pages: Pages
var k: Kit
var mode := "start"
var busy := false
var stage: Control
var _s := 1.0
var _bottom := 0.0
var _cam: Control
var _world: Node2D
var _dark: ColorRect
var _base: Node2D
var _base_art: Node2D
var _rub: Node2D
var _disc: Node2D
var _fans: Array[Dictionary] = []     ## Scheibe des Menüs und Lüfter der Karte: rotor, blur, shine, groove
var _front: Control
var _card: Node2D
var _card_base: Node2D
var _card_sig: Node2D
var _card_parts: Node2D
var _card_title: Control
var _card_fan: Node2D
var _groove: Node2D
var _slot: Node2D
var _page: Page
var _back_to := "levels"
var _sure := ""                ## Taste aus SURE, die einmal angetippt ist
var _trail: Array[String] = []  ## Weg durch die Seiten: jede liegt rechts neben der, von der man kommt
var _col := 0
var _parts_at := 0.0           ## gerollte Stelle der Komponentenliste
var _reading := false
var _from_settings := false
var _boost := 0.0
var _spin := 0.0
var _turn := 0.0               ## Grad je Sekunde
var _blur := 0.0               ## Anteil des Wischers bei Schwung
var _cap := ""
var _cap_dim := false
var _cap_nr := 0
var _down := ""                ## Taste unter dem Finger
var _hot := ""                 ## Taste, zu der gerade eine Leitung gezogen wird
var _pressed := {}
var _touch := -1
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _pull := false             ## Leitung wird gezogen
var _disc_down := false
var _sig := Kit.radial([[0.0, "fff8e6ff"], [0.155, "ffcf6bff"], [0.32, "ffb02e55"], [0.5, "ffb02e00"], [1.0, "ffb02e00"]], 64)
var _warm := Kit.radial([[0.0, "ffb02e88"], [1.0, "ffb02e00"]])
var _finger := Kit.radial([[0.0, "ffe9b8cc"], [0.3, "ffc86066"], [0.68, "ffb02e00"], [1.0, "ffb02e00"]])
# Start: Am Anfang liegt nur die Scheibe in der Bildmitte wie im Startbild, die Karte entsteht um sie herum.
# Je Teil Beginn, Dauer und Versatz in Sekunden
const T := {"light": [0.08, 0.34], "glide": [0.3, 0.72], "card": [0.42, 0.85], "cooler": [0.72, 0.24], "coils": [0.98, 0.2, 0.045], "small": [1.08, 0.16, 0.012],
	"chips": [1.2, 0.22, 0.08], "pins": [1.3, 0.1, 0.02], "title": [1.42, 0.42], "slot": [1.5, 0.5], "end": 2.2}
var _intro := 0.0              ## Sekunden seit dem Start, -1: fertig
var _rate := 1.0
var _dip := 0.0                ## Die Karte senkt sich kurz zum Steckplatz
var _hint_at := -0.9
var _sig_in := 2.2
var _sig_last := []
var _card_rec := []
var _card_sigs := []
# Karte
var _w := 317.0
var _h := 590.0
var _fs := 1.3
var _fy := 0.0
var _rest := 0.0
var _ins := 0.0
var _iv := 0.0
var _goal := 0.0
var _drag := false
var _live := 0.0
var _world_tween: Tween
var _show_tween: Tween
var _size := Vector2.ZERO


func setup(main: Node) -> void:
	host = main
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_dark = ColorRect.new()
	_dark.color = Color("050606")
	_dark.mouse_filter = MOUSE_FILTER_IGNORE
	_dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(Voice.new(self))        # vor allem Gezeichneten: Hinter unsichtbaren Knoten bricht der Bildschirmleser ab
	add_child(_dark)
	stage = _box(self)
	_cam = _box(stage)
	var ground := ColorRect.new()
	ground.color = Color("0c0d0f")
	ground.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	_cam.add_child(ground)
	_world = Node2D.new()
	_cam.add_child(_world)
	_base = Node2D.new()
	stage.add_child(_base)
	_base_art = _paint(_base, _draw_base)
	_rub = _paint(stage, _draw_rub)
	_disc = Node2D.new()
	stage.add_child(_disc)
	_fan(_disc, func(): return 1.04)
	_front = _box(stage)
	var night := ColorRect.new()
	night.color = Color("060707")
	night.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	night.mouse_filter = MOUSE_FILTER_IGNORE
	_front.add_child(night)
	_card = Node2D.new()
	_front.add_child(_card)
	_card_base = _paint(_card, _draw_card.bind(true))
	_card_sig = _paint(_card, func(): _draw_signals(_card_sigs))
	_card_parts = _paint(_card, _draw_card.bind(false))
	_card_title = Control.new()
	_card_title.mouse_filter = MOUSE_FILTER_IGNORE
	_card.add_child(_card_title)
	_paint(_card_title, func():
		var ts := minf(_w * 0.2, _h * 0.16)
		k.on(k.c, pages.vw, _h, -_card_title.position)
		k.row("Silicon", (pages.vw - _w) / 2 + 20, 20.0 if _h < 400 else 26.0, ts * 0.94, ts, 700, Kit.PRINT, 0, -0.055)
		k.row("Nebula", (pages.vw - _w) / 2 + 20, (20.0 if _h < 400 else 26.0) + ts * 0.94, ts * 0.94, ts, 700, Kit.PRINT, 0, -0.055))
	_card_fan = Node2D.new()
	_card.add_child(_card_fan)
	_groove = _fan(_card_fan, func(): return _fs).groove
	_slot = _paint(_front, _draw_slot)
	for n in [_rub, _disc]:            # Lüfter und gezogene Leitung liegen auch über der Karte
		stage.move_child(n, -1)
	_cam.modulate.a = 0
	_cam.hide()
	_base.hide()
	_disc.hide()
	_refresh()
	resized.connect(_fit)
	_card_base.material = ShaderMaterial.new()
	_card_base.material.shader = load("res://ui/reveal.gdshader")
	_fit()
	if Kit.calm:                       # kein Flug, die fertige Karte blendet ein
		_intro_end()
		for n in [_card, _slot]:
			create_tween().tween_property(n, "modulate:a", 1.0, 0.5).from(0.0)
	else:
		_intro_step(0)


func _box(parent: Node) -> Control:
	var o := Control.new()
	o.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	o.mouse_filter = MOUSE_FILTER_IGNORE
	o.clip_contents = true
	parent.add_child(o)
	return o


## Zeichenfläche in Gerätepixeln; das Werkzeug k rechnet um
func _paint(parent: Node, what: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(func():
		if k:
			k.on(n, pages.vw, pages.vh)
			what.call())
	parent.add_child(n)
	return n


## Scheibe aus Einzelteilen: Ring und Licht stehen, der Rotor dreht sich, bei Schwung überblendet der Wischer die Flügel
func _fan(parent: Node, size_of: Callable) -> Dictionary:
	var piece := func(n: String) -> Node2D: return _paint(parent, func(): k.glow(Kit.disc[n], Vector2.ZERO, 74 * size_of.call()))
	piece.call("ring")
	_paint(parent, func(): k.ring(Vector2.ZERO, 47.75 * size_of.call(), Color("2a2012"), 2.5 * size_of.call()))
	var f := {}
	f.groove = _paint(parent, func():
		var z: float = size_of.call()
		for q in [[6.5, 0.12], [4.5, 0.2], [2.5, 1.0]]:
			k.ring(Vector2.ZERO, 47.75 * z, Color(Kit.CELL, q[1]), q[0] * z))
	f.blur = piece.call("wisch")
	f.rotor = piece.call("rotor")
	f.shine = piece.call("licht")
	piece.call("nabe")
	_fans.append(f)
	return f


# ---------------------------------------------------------------- Maße
func _fit() -> void:
	if size == _size or size.x < 10:
		return
	_size = size
	_s = maxf(1.0, get_window().content_scale_factor)
	k = Kit.new(_s)
	var fresh := pages == null
	if fresh:
		pages = Pages.new()
		_refresh()
	pages.k = k
	pages.vw = minf(460, size.x)
	pages.vh = size.y
	var edge: Vector2 = host.safe_edges()
	pages.top = edge.x
	_bottom = edge.y
	pages.DY = size.y - maxf(_bottom, 12) - (98 if pages.small() else 104)
	stage.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	stage.position = Vector2(roundf((size.x - pages.vw) / 2), 0)
	stage.size = Vector2(pages.vw, size.y)
	var sl := 104 + _bottom
	_w = minf(pages.vw - 48, 340)
	_h = minf(size.y - sl - pages.top0() - (40 if pages.small() else 52) - 8, 600)
	_fs = clampf(_h * 0.0024, 0.8, 1.42)
	_fy = _h - 30 - 22 - 54 * _fs - 14
	_rest = size.y - sl - 10 - _h
	_slot.position = Vector2(0, size.y - sl)
	_card_fan.position = Vector2(pages.vw / 2, _fy)
	_card_title.position = Vector2((pages.vw - _w) / 2 + 20 - _title_wide() * 0.05, 0)
	_disc.position = Vector2(pages.vw / 2, pages.DY)
	_base.position = Vector2(0, pages.DY + 30)
	_all_scale(stage)
	if mode != "start" and mode != "game":
		show_page(mode, true)


func _all_scale(n: Node) -> void:
	for o in n.get_children():
		if o is Page or o is SubViewport:
			continue
		if o is Node2D and o.get_child_count() == 0 and o != _world:
			o.scale = Vector2.ONE / _s
			o.queue_redraw()
		_all_scale(o)


func _h2() -> float:
	return 23.0 if pages.small() else 26.0


func _refresh() -> void:
	if not pages:
		return
	pages.levels = host.level_list()
	pages.sound = host.progress.get_option("sound")
	pages.music = host.progress.get_option("music")
	pages.buzz = host.progress.get_option("buzz")
	pages.motor = host.motor
	pages.tilt = host.tilt_on
	pages.grade = host.progress.get_grade()
	pages.held = _back_to == "pause"
	pages.round = host.round_info()
	pages.wipe = host.has_progress() and _back_to != "pause"
	if mode == "start":
		pages.sel = pages.up_next() if pages.up_next() else pages.levels.size()
		pages.level = pages.sel


# ---------------------------------------------------------------- Seiten zeichnen und zeigen
func _view(size_: Vector2, clear: bool, draw: Callable, ground: bool) -> SubViewport:
	var v := SubViewport.new()
	v.size = Vector2i((size_ * _s).round())
	v.transparent_bg = clear
	v.disable_3d = true
	v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	if ground:
		var g := ColorRect.new()
		g.size = Vector2(v.size)
		g.material = ShaderMaterial.new()
		g.material.shader = load("res://ui/ground.gdshader")
		g.material.set_shader_parameter("size", size_)
		g.material.set_shader_parameter("s", _s)
		v.add_child(g)
	var n := Node2D.new()
	n.draw.connect(func():
		k.on(n, size_.x, size_.y)
		draw.call())
	v.add_child(n)
	return v


func _build(m: String) -> Page:
	var p := Page.new()
	p.name_ = m
	p.d = pages.build(m)
	for w in p.d.wires:
		w.q = Kit.bend(w.p, w.get("r", 12.0))
	var all := Vector2(pages.vw, pages.vh)
	var low := _view(all, false, func():
		p.rec.clear()
		k.rec = p.rec
		p.d.low.call()
		k.rec = null
		for w in p.d.wires:
			k.trace(w.q, 2.8), true)
	var high := _view(all, true, p.d.high, false)
	for v in [low, high]:
		p.add_child(v)
		var t := Sprite2D.new()
		t.texture = v.get_texture()
		t.centered = false
		t.scale = Vector2.ONE / _s
		t.texture_filter = TEXTURE_FILTER_NEAREST
		if v == high:
			t.material = CanvasItemMaterial.new()
			t.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		p.add_child(t)
		if v == low:
			p.flow = _paint(p, _draw_flow.bind(p))
			p.flow.scale = Vector2.ONE / _s
	if p.d.has("read"):
		p.read = Reader.new(p.d.read, k)
		p.add_child(p.read)
		if m == "parts":
			p.read.scroll(_parts_at)
	if p.d.has("count"):
		var drums := Counter.new(k, p.d.count[0], p.d.count[1], p.d.count[2])
		drums.clicked.connect(clicked.emit)
		drums.ticked.connect(ticked.emit)
		p.add_child(drums)
	p.over = _paint(p, _draw_over.bind(p))
	p.over.scale = Vector2.ONE / _s
	p.position = Vector2(_col * all.x, 0)
	return p


func _now(m: String, d: Dictionary) -> Array:
	if m == "settings":
		return ["sound", "music", "buzz", "control"].filter(func(i): return pages.tilt if i == "control" else pages.get(i))
	if m == "grade":
		return [GRADES[pages.grade]]
	if m == "levels":
		return ["L%d" % pages.sel]
	if m == "zero":
		return ["auf", "zu"] if pages.zeroed else ["auf"]
	return [d.main]


## Strom auf die genannten Leitungen legen
func _light(ids: Array) -> void:
	for w in _page.d.wires:
		if ids.has(w.id):
			if not _page.lit.has(w.id):
				_page.lit[w.id] = 0.0
		else:
			_page.lit.erase(w.id)


## Die neue Seite liegt rechts neben der vorigen, der Rückweg führt nach links. Aus dem Spiel heraus beginnt der Weg neu.
func _place(m: String) -> bool:
	if mode == "start" or mode == "game" or not _trail:
		_trail = [m]
	elif _trail[-1] == m:
		return false
	elif _trail.size() > 1 and _trail[-2] == m:
		_trail.pop_back()
		_col -= 1
		return true
	else:
		_trail.append(m)
		_col += 1
		return true
	return false


func show_page(m: String, still := false) -> void:
	var same := _page != null and mode == m
	var moved := _place(m)
	mode = m
	_boost = 1.0
	_pressed.clear()
	_sure = ""
	if m != "reset":
		pages.wiped = {}
	_refresh()
	var old := _world.get_children()
	var p := _build(m)
	_world.add_child(p)
	_page = p
	_light(_now(m, p.d))
	if m == "levels":
		pages.was = pages.sel
		pages.seen = pages.up_next() if pages.up_next() else pages.levels.size() + 1
		pages.closed = pages.finished()
		for tone in ([p.d.tone] if p.d.tone else []) + p.d.tones:
			_ring(p, tone)
	if moved and not Kit.calm:
		_arrive(p)
	if same or still:
		_world.move_child(p, 0)       # die alte Seite bleibt liegen, bis die neue gezeichnet ist
		p.lit = p.lit.duplicate()
		if still:
			for id in p.lit:
				p.lit[id] = 1.0
		_drop.call_deferred(old, 0.0)
	else:
		_drop.call_deferred(old, 0.9)
	var goal := Vector2(-_col * pages.vw, 0)
	if _world_tween:
		_world_tween.kill()
	if still or Kit.calm or not _cam.visible or _cam.modulate.a < 0.5:
		_world.position = goal
	elif _world.position != goal:
		var a := _world.position
		_world_tween = create_tween()
		_world_tween.tween_method(func(t: float): _world.position = a.lerp(goal, Kit.ease_css(t, 0.5, 0.05, 0.15, 1.0)), 0.0, 1.0, 0.72)
	_label(Words.t(CAP[p.d.main]))
	_board(true)


## Klang einer neuen Zone oder eines neu geöffneten Levels, im Takt mit dem Bild
func _ring(p: Page, tone: Array) -> void:
	if not Kit.calm:
		await get_tree().create_timer(tone[2]).timeout
	if is_instance_valid(p) and p == _page:
		clicked.emit(float(tone[0]), tone[1])


## Der Strom der alten Seite kommt am linken Rand der neuen an und verlischt wieder
func _arrive(p: Page) -> void:
	p.lit["in"] = 0.0
	await get_tree().create_timer(1.1).timeout
	if is_instance_valid(p) and p.lit.has("in"):
		p.out["in"] = true


func _drop(old: Array, after: float) -> void:
	if after > 0:
		await get_tree().create_timer(after).timeout
	else:
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	for o in old:
		if is_instance_valid(o) and o != _page:
			o.queue_free()


## Menü ein- oder ausblenden: Die Kamera fährt beim Start durch die Platine ins Spiel
func _board(on: bool) -> void:
	if on == _cam.visible and (not _show_tween or not _show_tween.is_running()):
		return
	if _show_tween:
		_show_tween.kill()
	_show_tween = create_tween().set_parallel()
	if Kit.calm:
		_show_tween.set_speed_scale(50)
	_cam.pivot_offset = stage.size / 2
	if on:
		for n in [_cam, _base, _disc, _dark]:
			n.show()
		_cam.scale = Vector2.ONE * 0.5
		_base.modulate.a = 0
		if _front.visible:
			var a := _front.modulate.a
			_show_tween.tween_property(_front, "modulate:a", 0.0, 0.35).from(a)
			_show_tween.tween_callback(_front.hide).set_delay(0.72)
	_show_tween.tween_method(func(t: float): _cam.scale = Vector2.ONE * lerpf(0.5 if on else 1.0, 1.0 if on else 2.6, Kit.ease_css(t, 0.3, 0.7, 0.2, 1.0)), 0.0, 1.0, 0.7)
	_show_tween.tween_property(_cam, "modulate:a", 1.0 if on else 0.0, 0.35)
	_show_tween.tween_property(_dark, "modulate:a", 1.0 if on else 0.0, 0.35)
	_show_tween.tween_property(_base, "modulate:a", 1.0 if on else 0.0, 0.2)
	_show_tween.tween_property(_disc, "modulate:a", 1.0 if on else 0.0, 0.2)
	var a0 := _disc.scale.x if _disc.visible else 0.45
	var y0 := _disc.position.y
	_show_tween.tween_method(func(t: float):
		var e := Kit.ease_css(t, 0.3, 0.7, 0.2, 1.0)
		_disc.scale = Vector2.ONE * lerpf(a0, 1.0 if on else 0.45, e)
		_disc.position.y = lerpf(y0, pages.DY, e), 0.0, 1.0, 0.6)
	if not on:
		_show_tween.chain().tween_callback(func():
			for n in [_cam, _base, _disc, _dark]:
				n.hide()
			for o in _world.get_children():
				o.queue_free()
			_page = null)


func covers() -> bool:
	return mode == "start" or (mode != "game" and _cam.modulate.a >= 1.0 and not (_show_tween and _show_tween.is_running()))


# ---------------------------------------------------------------- bewegte Zeichnungen
## Anfang eines Linienzugs bis zum Anteil t
static func _part(q: Array, t: float) -> Array:
	if t >= 1:
		return q
	var all := 0.0
	for i in range(1, q.size()):
		all += q[i].distance_to(q[i - 1])
	var left := all * t
	var out := [q[0]]
	for i in range(1, q.size()):
		var d: float = q[i].distance_to(q[i - 1])
		if left <= d:
			out.append(q[i - 1].lerp(q[i], left / maxf(d, 0.001)))
			break
		out.append(q[i])
		left -= d
	return out


func _current(q: Array, w: float) -> void:
	k.line(q, Color(1.0, 0.604, 0.071, 0.2), 11 * w)
	k.line(q, Kit.CELL, 3.4 * w)
	k.line(q, Kit.CORE, 1.1 * w)


func _draw_flow(p: Page) -> void:
	_draw_signals(p.sigs)
	if p.d.has("flow"):
		_draw_stream(p)
		p.d.grow.call(p.age)
	for w in p.d.wires:
		if not p.lit.has(w.id) or p.lit[w.id] <= 0:
			continue
		_current(_part(w.q, p.lit[w.id]), 1.0)
	for w in p.d.wires:
		if p.lit.has(w.id) and not w.get("quiet") and not Kit.calm:
			var t: float = p.dots.get(w.id, 0.0)
			var a := minf(1, minf(t / 0.08, (1 - t) / 0.12))
			k.glow(_sig, _part(w.q, maxf(0.001, t))[-1], 9 * 1.41, Color(1, 1, 1, a))


## Levelseite: Der Strom fließt in 0,4 s vom alten zum neuen Platz, danach läuft ein einzelner Lichtpunkt den Weg entlang
func _draw_stream(p: Page) -> void:
	var f: Dictionary = p.d.flow
	var t := 1.0 if Kit.calm else clampf((p.age - f.wait) / 0.4, 0, 1)
	_current(Kit.span(f.path, 0, lerpf(f.from, f.to, Kit.ease_css(t, 0.4, 0, 0.2, 1))), 1.0)
	var on: float = p.age - f.wait - 0.45
	if on > 0 and not Kit.calm:
		var u := fposmod(on / maxf(2.6, f.to / 170), 1.0)
		k.glow(_sig, _part(f.q, maxf(0.001, u))[-1], 9 * 1.41, Color(1, 1, 1, minf(1, minf(u / 0.08, (1 - u) / 0.12))))


func _on(o: Dictionary, p: Page) -> bool:
	if o.id == _hot:
		return true
	if o.has("pin"):
		return p.lit.has(o.id)
	return o.get("on", false) or _pressed.has(o.id)


func _draw_over(p: Page) -> void:
	var h2 := _h2()
	var y := pages.top0()
	for t in k.wrap(Words.t(p.d.head[0]), pages.vw - 48, h2, 700, -0.035) if p.d.get("title") else []:
		k.row(t, 24, y, h2 * 1.12, h2, 700, Kit.PRINT, 0, -0.035)
		y += h2 * 1.12
	if p.d.has("sensor"):
		_draw_hints(p)
	if p.d.get("title") and p.d.head[1]:
		var f := 14.0 if pages.small() else 15.0
		y += 4 if pages.small() else 6
		for t in k.lines(Words.t(p.d.head[1]), pages.sub_wide(), f, 400):
			k.row(t, 24, y, f * 1.35, f, 400, Kit.MATT)
			y += f * 1.35
	if p.d.has("alive"):
		p.d.alive.call(p.age)
	for i in p.d.items.size():
		var o: Dictionary = p.d.items[i]
		var a: float = p.state.get(i, 0.0)
		var dx: float = sin(p.shake[i] * TAU) * -4 if p.shake.has(i) and not Kit.calm else 0.0
		var up := clampf((p.age - 0.92) / 0.26, 0, 1) if o.get("fresh") and not Kit.calm else 1.0    # ein neu geöffneter Platz zündet
		if a * up > 0:
			for l in o.lots:
				k.put(l[0], l[1] + dx, l[2], l[3], Color(1, 1, 1, a * up))
		if o.has("num"):
			var mid: Vector2 = o.r.get_center() + Vector2(dx, 0)
			if o.next and up > 0:
				p.d.key.call(mid, o.k, up, o.fresh)
			if a * up > 0 and not o.lock and not o.lots:
				p.d.ring.call(mid, o.k, a * up)
			var f := 15.0 if o.k < 0.8 else 17.0
			var dark := clampf((p.age - o.gold_at) / 0.1, 0, 1) if o.gold_at >= 0 else 0.0     # die Zahl auf frischem Gold wird dunkel
			k.ink(str(o.num), mid.x, mid.y + f * 0.34, f, 600 if o.lock else 700, Color("8d9092") if o.lock else Color("ffe2a0").lerp(Color("201603"), dark) if o.part else Color("8d9092").lerp(Color("201603"), up), 0.5)
		for t in o.texts:
			var hot: bool = o.id == _hot or o.id == _down
			if o.id == _sure:
				var ask := Words.t(SURE[o.id][0])
				var fs := pages.fit(ask, o.r.size.x - 6, t.size, 11.5)
				k.row(ask, t.x, t.y, t.size * 1.2, fs, 600, Kit.CELL, t.al, t.gap)
				continue
			k.row(t.t, t.x, t.y, t.size * 1.2, t.size, 600, Kit.CORE if hot else Kit.PRINT, t.al, t.gap)
			if t.sub:
				k.row(t.sub, t.x, t.y + t.size * 1.2 + (0 if pages.small() else 2), 16.8, 13 if pages.small() else 14, 400, Kit.MATT, t.al)
	if p.read and p.read.most > 0:
		var b := p.read.ball()
		k.put("kugel", b.x, b.y, 0.42)
	if p.d.get("ball"):
		_draw_ball(p)


## Die Kugel folgt der Neigung. Nach dem Setzen rollt sie in die Mitte, und das kleine Achteck leuchtet kurz auf
func _draw_ball(p: Page) -> void:
	var b: Dictionary = p.d.ball
	var a := clampf((p.since - 0.22) / 0.1, 0, 1) * clampf((1.4 - p.since) / 0.4, 0, 1)
	if a > 0:
		var ring := Kit.shut(Kit.oct(b.p, b.g * (0.18 if b.mini else 0.12)))
		k.line(ring, Color(1.0, 0.604, 0.071, 0.3 * a), 7.0 if b.mini else 12.0)
		k.line(ring, Color(Kit.CELL, a), 2.2 if b.mini else 3.6)
		k.line(ring, Color(Kit.CORE, a), 0.8 if b.mini else 1.2)
	var u := 1.0 if Kit.calm else minf(1, p.since / ROLL)
	var v: Vector2 = host.tilt_vec() + p.roll * (1 - u) * (1 - u) * (1 - 2.2 * u)
	var at: Vector2 = b.p + v * b.g * 0.36
	k.put("kugel", at.x, at.y, b.g / (128.0 if b.mini else 210.0))


## Steuerung: Der Sensor kippt kurz, danach streicht ein Lichtpunkt über die Tastfläche. Alle 8 Sekunden
func _draw_hints(p: Page) -> void:
	var u := fposmod(p.age - 1.2, 8.0) if p.age > 1.2 and not Kit.calm else 7.9
	var go := func(from: float, time: float) -> float: return Kit.ease_css(clampf((u - from) / time, 0, 1), 0.4, 0, 0.3, 1)
	var m: Vector3 = p.d.sensor
	if m.z > 0:
		var a := deg_to_rad(-7 * go.call(0.0, 0.4) + 13 * go.call(0.4, 0.56) - 6 * go.call(0.96, 0.48))
		var c := k.px(Vector2(m.x, m.y))
		k.c.draw_set_transform_matrix(Transform2D(a, c) * Transform2D(0, -c))
		k.put("sensor", m.x, m.y, m.z)
		k.put("masse", m.x, m.y, m.z)
		k.c.draw_set_transform_matrix(Transform2D())
	var on := 0.9 * minf(smoothstep(3.52, 3.92, u), 1 - smoothstep(4.8, 5.28, u))
	if on > 0:
		k.glow(_finger, p.d.touch + Vector2(-14, 20).lerp(Vector2(14, -22), go.call(3.92, 0.88)), 31.1, Color(1, 1, 1, on))


func _draw_base() -> void:
	var w := 212.0
	var y := 16.0
	var h := 48.0
	var vw := pages.vw
	var all := pages.vh - pages.DY - 30
	k.on(_base_art, vw, all)
	k.bundle([Vector2(vw / 2, y + h - 4), Vector2(vw / 2, all + 8)], 13, {"pitch": 13.0})
	k.nine("kern", (vw - w) / 2, y, w, h, 0.5)
	# Ausfräsung für den Lüfter, Licht auf der unteren Kante
	var r := DR + 6
	var a := asin((y + 1 + 30) / r)
	var arc := []
	for i in 25:
		arc.append(Vector2(vw / 2, -30) + Vector2.from_angle(lerpf(a, PI - a, i / 24.0)) * r)
	k.area(arc, Color("040505"))
	k.line(arc, Color(0.84, 0.855, 0.863, 0.75), 1.3)
	k.row(_cap, vw / 2, 35, 20, 14 if _cap_dim else 16, 600, Kit.MATT if _cap_dim else Kit.PRINT, 0.5, -0.01)


func _draw_rub() -> void:
	if not _pull:
		return
	var o := Vector2(pages.vw / 2, pages.DY)
	var d := _to - o
	var l := d.length()
	if l < DR + 4:
		return
	# gerade weg von der Scheibe, dann ein Knick unter 45 Grad
	var m := minf(absf(d.x), absf(d.y))
	var b := _to - Vector2(signf(d.x), signf(d.y)) * m
	var n := b.distance_to(o)
	var q := [o + (b - o) / n * DR, b, _to] if n > DR else [o + d / l * DR, _to]
	if m < 0.5 and q.size() == 3:
		q.remove_at(1)
	_current(q, 1.18)
	k.dot(_to, 7, Kit.CORE)


## base: Platine und Bahnen, sonst die Bauteile, die sich beim Start darauf setzen
func _draw_card(base: bool) -> void:
	var node := k.c
	var vw := pages.vw
	var cx := vw / 2
	var x := (vw - _w) / 2
	var tight := _h < 400
	k.on(node, vw, _h)
	var edge := _h - 30
	var n := floori((_w - 70) / 10.5)
	var fx := cx - n * 10.5 / 2
	var box := func(a: float, b: float, w: float, h: float, color: String) -> void:
		k.area([Vector2(a, b), Vector2(a + w, b), Vector2(a + w, b + h), Vector2(a, b + h)], Color(color), false)
	var ts := minf(_w * 0.2, _h * 0.16)
	var ty := 20.0 if tight else 26.0
	var tb := ty + ts * 1.9 + 8
	var fr := 54 * _fs
	var sh := fr * 2 + 30
	var sy := _fy - sh / 2
	var sw := minf(_w - 30, sh + 80)
	var gap := sy - tb
	var c3 := (_w - 54) / 3
	var hh := minf(74, gap - 104)
	var y0 := tb + 14
	var mid := sy - 46 if gap > 150 else (tb + sy) / 2
	if not base:
		_draw_parts(n, fx, sy, sh, sw, gap, c3, hh, y0, mid)
		return
	# Zunge mit Goldkontakten
	box.call(fx - 5, edge - 20, n * 10.5 + 10, _h - edge + 20, "101214")
	box.call(fx - 5, edge - 20, 0.8, _h - edge + 20, "8f6a20")
	box.call(fx + n * 10.5 + 4.2, edge - 20, 0.8, _h - edge + 20, "8f6a20")
	k.nine("karte", x, 0, _w, edge, 0.9)
	box.call(fx + 5 * 10.5 - 0.5, _h - 26, 10.5, 30, "060707")
	# Bündel vom Kühler zur Steckleiste
	_card_rec.clear()
	k.rec = _card_rec
	for q in [-1, 1]:
		k.bundle([Vector2(cx + q * 34, edge + 2), Vector2(cx + q * 34, edge - 9), Vector2(cx + q * (_w / 2 - 24), edge - 9), Vector2(cx + q * (_w / 2 - 24), sy + sh * 0.55)], 3 if tight else 4, {"pitch": 4.6, "r": 9.0, "ve": 1, "stag": 6.0})
	k.rec = null
	if gap > 150:
		for i in 3:
			for j in 6:
				var tx := x + 17 + i * (c3 + 10) + c3 / 2 - 15 + j * 6
				k.trace([Vector2(tx, y0 + hh), Vector2(tx, y0 + hh + 24)], 1.4)
	if gap > 44:
		for i in 9:
			k.trace([Vector2(cx - 60 + i * 15, sy + 10), Vector2(cx - 60 + i * 15, mid if gap > 84 else mid + 17)], 1.4)
	if not tight or _w / 2 - sw / 2 > 30:
		for q in [-1, 1]:
			k.put("punkt", cx + q * (_w / 2 - 12), 12, 1.6)


## Fortschritt eines Teils der Startanimation, i: wievieltes Stück
func _done(what: String, i := 0) -> float:
	var q: Array = T[what]
	return 1.0 if _intro < 0 else clampf((_intro - q[0] - (i * q[2] if q.size() > 2 else 0.0)) / q[1], 0, 1)


## Ein Bauteil setzt sich auf die Karte: von 1,25 auf 1, dabei blendet es ein
func _seat(e: float, x: float, y: float, what: Callable) -> void:
	if e <= 0:
		return
	var z := 1 + 0.25 * pow(1 - e, 3)
	var p := k.px(Vector2(x, y))
	k.c.draw_set_transform(p * (1 - z), 0, Vector2.ONE * z)
	k.veil = smoothstep(0, 1, e)
	what.call()
	k.veil = 1.0
	k.c.draw_set_transform(Vector2.ZERO)


func _draw_parts(n: int, fx: float, sy: float, sh: float, sw: float, gap: float, c3: float, hh: float, y0: float, mid: float) -> void:
	var cx := pages.vw / 2
	var x := cx - _w / 2
	var fr := 54 * _fs
	if gap > 150:
		for i in 3:
			var x3 := x + 17 + i * (c3 + 10)
			_seat(_done("chips", i), x3 + c3 / 2, y0 + hh / 2, func():
				k.nine("chip", x3, y0, c3, hh, 0.6)
				k.ink("U%d" % (i + 1), x3 + c3 - 20, y0 + hh - 13, 8, 600, Color(Kit.PRINT, 0.42)))
	if gap > 44:
		var m := floori((_w - 40) / 40)
		var my := mid - (14 if gap > 84 else 0)
		for i in m:
			var mx := cx - (m - 1) * 20 + i * 40
			_seat(_done("coils", i), mx, my, func(): k.put("elko" if i == m - 1 and m > 5 else "spule", mx, my, 0.96 if gap > 70 else 0.8))
		var row := floori((_w - 60) / 17) if gap > 84 else 0
		for i in row:
			var mx := cx - (row - 1) * 8.5 + i * 17
			_seat(_done("small", i), mx, mid + 22, func(): k.put("c1", mx, mid + 22, 0.74))
	_seat(_done("cooler"), cx, _fy, func():
		k.nine("kuehler", cx - sw / 2, sy, sw, Kit.rib(sh, 0.9), 0.9)
		# Schacht für den Lüfter
		var hub := Vector2(cx, _fy)
		for i in 8:
			k.dot(hub, fr + 8 - i, Color("1a1c1e").lerp(Color("040505"), minf(1, i / 3.0)))
		k.dot(hub, fr, Color.BLACK)
		k.ring(hub, fr + 8, Color(0.824, 0.84, 0.847, 0.5), 1, 2.4, 5.2))
	for i in n:
		if i != 5:
			k.put("kontakt", fx + i * 10.5 + 5.2, _h - 16, 0.98, Color(1, 1, 1, _done("pins", i)))
	if _h >= 400 and _done("title") >= 1:
		k.ink("SN 01", x + _w - 18, 26 + minf(_w * 0.2, _h * 0.16) * 0.2, 8, 600, Color(Kit.PRINT, 0.5), 1.0)


func _title_wide() -> float:
	var ts := minf(_w * 0.2, _h * 0.16)
	return maxf(k.wide("Silicon", ts, 700, -0.055), k.wide("Nebula", ts, 700, -0.055))


func _intro_step(dt: float) -> void:
	_intro += dt * _rate
	if _intro >= T.end:
		_intro_end()
		return
	var lit := smoothstep(0, 1, _done("light"))
	var e := _done("glide")
	e = 4 * e * e * e if e < 0.5 else 1 - pow(2 - 2 * e, 3) / 2
	# Das Startbild wird eingepasst (iOS „Scale to Fit“, Godot „Keep“), die Scheibe muss darauf liegen
	var big := 1.42 * minf(size.x / 430, size.y / 932) / _fs
	var y := _fy + (size.y / 2 - _rest - _fy) * (1 - e)
	_card_fan.position.y = y
	_card_fan.scale = Vector2.ONE * lerpf(big, 1, e)
	_groove.modulate.a = lit
	if _intro >= 0.08 and _intro < 0.3 and _boost < 0.2:
		_boost = 0.7
	var open := _done("card")
	var m: ShaderMaterial = _card_base.material
	_card_base.visible = open > 0
	m.set_shader_parameter("mid", Vector2(pages.vw / 2, y) * _s)
	m.set_shader_parameter("r", (54 * _fs + smoothstep(0, 1, open) * (_h + 60)) * _s)
	m.set_shader_parameter("s", _s)
	m.set_shader_parameter("light", 0.55 * (1 - smoothstep(0, 1, open)))
	_card_parts.queue_redraw()
	_card_title.clip_contents = true
	_card_title.size = Vector2(_title_wide() * (0.05 + 1.1 * smoothstep(0, 1, _done("title"))), _h)
	_card_title.visible = _done("title") > 0
	var up := 1 - pow(1 - _done("slot"), 3)
	_slot.position.y = size.y - 104 - _bottom + (1 - up) * 70
	_slot.modulate.a = up


func _intro_end() -> void:
	_intro = -1
	_card_fan.position.y = _fy
	_card_fan.scale = Vector2.ONE
	_groove.modulate.a = 1
	_card_base.show()
	_card_base.material = null
	_card_parts.queue_redraw()
	_card_title.clip_contents = false
	_card_title.show()
	_slot.position.y = size.y - 104 - _bottom
	_slot.modulate.a = 1


## Statt einer Aufforderung: Die Karte senkt sich kurz zum Steckplatz, dessen Kontakte antworten mit Licht
func _hint(dt: float) -> void:
	var live := 0.4
	if not Kit.calm:
		if _intro >= 0 or _drag or busy or _goal != 0 or _ins > 0.02:
			_dip *= exp(-dt * 14)
			if _drag or busy:
				_hint_at = -2
			live = maxf(clampf(_ins, 0, 1) * 0.8, _dip / 16 * 0.6)
		else:
			_hint_at += dt
			if _hint_at > 4.8:
				_hint_at = 0
			var q := clampf((_hint_at - 0.62) / 0.68, 0, 1) - 1
			var v := smoothstep(0, 0.45, _hint_at) if _hint_at < 0.62 else -2.2 * q * q * q - 1.2 * q * q
			_dip = 16 * v
			live = maxf(0, v) * 0.6
	else:
		_dip = 0                       # die Einstellung kann sich im laufenden Spiel ändern
	if not busy and live != _live:
		_live = live
		_slot.queue_redraw()


# ---------------------------------------------------------------- Signale auf den Schmuckbahnen
## Vereinzelt läuft ein kurzer, matter Lichtstrich. Kein Schein und nie auf Leitungen, die etwas auswählen
func _signals(dt: float) -> void:
	for p in _world.get_children():
		if p is Page and p.sigs:
			_move_signals(p.sigs, dt)
			if p != _page:
				p.flow.queue_redraw()
	if _card_sigs:
		_move_signals(_card_sigs, dt)
		_card_sig.queue_redraw()
	if Kit.calm or _intro >= 0 or busy:
		return
	_sig_in -= dt
	var list: Array = _card_sigs if mode == "start" else _page.sigs if _page else []
	if _sig_in > 0 or list.size() > 2 or (mode != "start" and not _page):
		return
	_sig_in = randf_range(0.6, 2.1)
	var ways: Array = (_card_rec if mode == "start" else _page.rec).filter(func(q): return q != _sig_last and Kit.length(q) > 60)
	if not ways:
		return
	var way: Array = ways.pick_random()
	_sig_last = way
	if randf() < 0.35:
		way = way.duplicate()
		way.reverse()
	var l := Kit.length(way)
	list.append({"q": way, "l": l, "t": 0.0, "time": maxf(0.7, l / 140)})


func _move_signals(list: Array, dt: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		list[i].t += dt
		if list[i].t > list[i].time + 0.5:
			list.remove_at(i)


func _draw_signals(list: Array) -> void:
	for o in list:
		var u: float = o.t / o.time
		for q in [[26.0, 2.0, Color("ffc860"), 0.45, 0.85, 0.0], [8.0, 1.6, Color("fff0cc"), 0.85, 0.9, 0.2]]:
			var at := lerpf(-q[0], o.l, u)
			var part := Kit.span(o.q, at, at + q[0]) if u < 1 else []
			if part.size() > 1:
				k.line(part, Color(q[2], q[3] * minf(1, minf(u / 0.15, lerpf(1, q[5], (u - q[4]) / (1 - q[4]))))), q[1])
		var g: float = (o.t - o.time + 0.06) / 0.52
		if g > 0 and g < 1:
			k.dot(o.q[-1], 3.4, Color(Color("ffc860"), 0.55 * minf(g / 0.3, (1 - g) / 0.7)))


func _draw_slot() -> void:
	var vw := pages.vw
	var w := minf(_w + 18, vw - 12)
	var x := (vw - w) / 2
	k.on(_slot, vw, 104 + _bottom)
	if _live > 0:
		k.glow(_warm, Vector2(vw / 2, 28), (w + 40) / 2, Color(1, 1, 1, _live), 50)
	var src := Vector2(Kit.parts.steck[0], Kit.parts.steck[1])
	for q in [[0.0, 48.0, x - 16, 48.0], [48.0, 64.0, x + 32, w - 64], [112.0, 48.0, x + w - 32, 48.0]]:
		k.c.draw_texture_rect_region(Kit.sheet, Rect2(k.px(Vector2(q[2], -8)), Vector2(q[3], 92) * _s), Rect2(src.x + q[0] * 3, src.y, q[1] * 3, 276))
	var m := floori((_w - 70) / 10.5)
	for i in m:
		if i != 5:
			k.put("feder", vw / 2 - m * 10.5 / 2 + i * 10.5 + 5.2, 30, 0.9)


# ---------------------------------------------------------------- Bedienung
func _label(t: String, dim := false) -> void:
	_cap = t
	_cap_dim = dim
	_cap_nr += 1
	_base_art.queue_redraw()
	if dim:
		var nr := _cap_nr
		await get_tree().create_timer(2.2).timeout
		if nr == _cap_nr and _page:
			_label(Words.t(CAP[_page.d.main]))


func _hit(p: Vector2) -> String:
	if not _page:
		return ""
	for i in range(_page.d.items.size() - 1, -1, -1):
		if _page.d.items[i].r.has_point(p):
			return _page.d.items[i].id
	return ""


func press(id: String, linked := false) -> void:
	if busy or mode == "game" or mode == "start":
		return
	if id in ["sound", "music", "buzz"]:
		host.set_option(id, not pages.get(id))
		pages.set(id, host.progress.get_option(id))
		clicked.emit(170.0, 0.35)
		for o in _page.d.items:
			if o.id == id:
				o.on = pages.get(id)
		_light(_now(mode, _page.d))
		if id == "buzz" and pages.buzz:          # zur Probe, der Motor im Bild läuft mit
			_page.d.turned = _page.age
			ticked.emit(60, 0.8)
		return
	if GRADES.has(id):
		if GRADES[pages.grade] != id:
			pages.grade = GRADES.find(id)
			host.set_grade(pages.grade)
			clicked.emit(170.0, 0.35)
			for o in _page.d.items:
				o.on = o.id == id
			_light(_now(mode, _page.d))
		return
	if id == "zero":
		_center()
		return
	if id == "control" and pages.tilt:
		host.set_option("control", false)
		clicked.emit(170.0, 0.35)
		show_page("settings")
		return
	if Licenses.LINKS.has(id):
		if Licenses.link(id):
			clicked.emit(170.0, 0.35)
			OS.shell_open(Licenses.link(id))
		else:
			clicked.emit(80.0, 0.35)
			_shake(id)
			_label(Words.t("Adresse fehlt noch"), true)
		return
	if id.begins_with("L"):
		var n := int(id.substr(1))
		if not pages.levels[n - 1].open:
			clicked.emit(80.0, 0.35)
			_shake(id)
			_label(Words.t("Öffnet sich nach Level %s", [n - 1]), true)
			return
		if n != pages.sel:
			pages.sel = n
			clicked.emit(380.0, 0.18)
			show_page("levels")
		if not linked:
			return
		id = "start"
	if id == "round" and not pages.loop_open():
		clicked.emit(80.0, 0.35)
		_shake(id)
		_label(Words.t("Öffnet sich nach Level %s", [pages.levels.size()]), true)
		return
	if id != _sure and (id in ["new", "wipe"] or (mode == "pause" and SURE.has(id) and host.at_stake())):    # etwas geht verloren, darum einmal nachfragen
		_sure = id
		clicked.emit(170.0, 0.3)
		_page.over.queue_redraw()
		_label(Words.t(SURE[id][1]), true)
		if id == "wipe":                         # die Steckbrücke hebt sich an
			_page.d.armed = _page.age
		return
	if id == "wipe" and _page.age - _page.d.armed < 0.6:         # ein Doppeltipp löscht nichts
		return
	var row := id.begins_with("c") and id.substr(1).is_valid_int()
	busy = true
	_boost = 1.6
	clicked.emit(95.0, 0.5)
	if not mode in ["settings", "levels", "zero"]:
		_light([id])
	_page.lit["x-" + ("c" if row else id)] = 0.0      # bis zum Rand, dort übernimmt die nächste Seite
	_pressed[id] = true
	await get_tree().create_timer(0.04 if Kit.calm else 0.16 if linked or row else 0.38).timeout
	await _act(id)
	busy = false


## Setzt den Nullpunkt sofort beim Tipp, die Seite bleibt offen
func _center() -> void:
	var p := _page
	p.roll = host.tilt_vec()
	p.since = 0.0
	host.set_zero()
	clicked.emit(95.0, 0.5)
	_boost = 1.6
	for o in p.d.items:
		if o.id == "zero" and o.texts:
			o.texts[0].t = Words.t("Gesetzt")
	if mode != "zero":
		return
	pages.zeroed = true
	for o in p.d.items:
		o.on = true
	p.d.main = pages.zero_out
	_light(_now(mode, p.d))
	_label(Words.t(CAP[p.d.main]))
	busy = true                    # ein schneller Doppeltipp auf den Lüfter verlässt die Seite nicht
	await get_tree().create_timer(0.35).timeout
	busy = false


func _shake(id: String) -> void:
	for i in _page.d.items.size():
		if _page.d.items[i].id == id:
			_page.shake[i] = 0.0


func _after() -> void:
	if _from_settings:
		_from_settings = false
		show_page("settings")
	else:
		show_page("levels")


func _act(id: String) -> void:
	if id.begins_with("c") and id.substr(1).is_valid_int():
		_open(id.substr(1))
		return
	match id:
		"tilt", "control":
			_from_settings = _from_settings or id == "control"
			var ok: bool = await host.enable_tilt()
			host.set_option("control", ok)
			pages.zeroed = false
			pages.zero_out = "done" if _from_settings else "ready"
			show_page("zero" if ok else "none")
		"finger":
			host.set_option("control", false)
			_after()
		"ready", "done":
			_after()
		"rezero":
			_from_settings = true
			pages.zeroed = true
			pages.zero_out = "done"
			show_page("zero")
		"back":
			show_page({"settings": _back_to, "reset": "settings", "grade": "settings", "info": "settings", "parts": "info", "text": pages.text_from}[mode])
		"info":
			show_page("info")
		"grade":
			show_page("grade")
		"reset":
			show_page("reset")
		"wipe":
			pages.wiped = {"stars": pages.levels.map(func(l): return l.stars), "best": pages.round.best, "open": pages.round.open}
			host.reset_progress()
			show_page("reset")
		"parts":
			_parts_at = 0
			show_page("parts")
		"godot", "sora":
			_open(id)
		"set":
			_back_to = mode
			show_page("settings")
		"levels":
			pages.sel = pages.fresh() if pages.result.get("won") and pages.fresh() else pages.level
			show_page("levels")
		"round":
			show_page("round")
		"begin", "goon", "onward", "anew", "new":
			mode = "game"
			host.play_round(not id in ["goon", "onward"])
			_board(false)
		"resume":
			_play(false)
		"start":
			pages.level = pages.sel
			_play(true)
		"play":
			_play(false)
		"again":
			_play(true)
		"next":
			pages.level += 1
			pages.sel = pages.level
			_play(true)


func _open(text: String) -> void:
	pages.text = text
	pages.text_from = mode
	show_page("text")


func _play(fresh: bool) -> void:
	mode = "game"
	host.play(pages.level - 1, fresh)
	_board(false)


func pause(audible := true) -> void:
	if mode == "game" and host.pause_game():
		if audible:
			clicked.emit(120.0, 0.4)
		if host.run:
			pages.run = host.run_info()
		show_page("hold" if host.run else "pause")


## Das Spiel meldet das Ende eines Durchlaufs
func end(run: Dictionary) -> void:
	pages.result = run
	_refresh()
	show_page("end")


## Ende einer Etappe („clear“) oder der ganzen Endlosrunde („over“)
func end_stage(page: String, what: Dictionary) -> void:
	pages.run = what
	show_page(page)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if mode == "start" and e.keycode in [KEY_ENTER, KEY_SPACE, KEY_DOWN]:
			_plug()
		elif e.keycode == KEY_ESCAPE:
			if mode == "game":
				pause()
			elif mode == "pause":
				press("play")
			elif mode == "hold":
				press("resume")
			elif mode in ["settings", "reset", "grade", "info", "parts", "text"]:
				press("back")
		elif e.keycode == KEY_ENTER and _page and mode != "game":
			press(_page.d.main)
		return
	if mode == "game" or not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()
	var p: Vector2 = e.position - stage.position
	if mode == "start":
		_card_input(e, p)
	elif e is InputEventScreenTouch and e.pressed:
		if _touch >= 0 or busy or not _page:
			return
		_touch = e.index
		_from = p
		_to = p
		_disc_down = p.distance_to(_disc.position) < DR
		_reading = not _disc_down and _page.read and _page.read.grab(p)
		if not _disc_down and not _reading:
			_down = _hit(p)
	elif e.index != _touch:
		return
	elif e is InputEventScreenDrag:
		_to = p
		if _reading:
			if is_instance_valid(_page.read):
				_page.read.drag(p, _from)
		elif _disc_down and (_pull or p.distance_to(_from) >= 14):
			_pull = true
			var b := _hit(p) if p.distance_to(_disc.position) > DR else ""
			if b != _hot:
				_hot = b
				if b:
					clicked.emit(420.0, 0.12)
			_rub.queue_redraw()
	else:
		var hot := _hot
		var pulled := _pull
		var tapped := _down
		var disc := _disc_down
		var row := _page.read.drop(p) if _reading and _page and _page.read else -1
		var reading := _reading
		_reading = false
		_touch = -1
		_hot = ""
		_down = ""
		_pull = false
		_disc_down = false
		_rub.queue_redraw()
		if e.canceled:
			return
		if reading:
			if row >= 0:
				press("c%d" % row)
		elif pulled:
			if hot:
				press(hot, true)
		elif disc:
			press(_page.d.main)
		elif tapped and _hit(p) == tapped:
			press(tapped)
		elif not tapped and not _cap_dim and Rect2(pages.vw / 2 - 106, pages.DY + 46, 212, 48).has_point(p):
			press(_page.d.main)


# ---------------------------------------------------------------- Karte, wird genau einmal eingesteckt
func _card_input(e: InputEvent, p: Vector2) -> void:
	if _intro >= 0:                    # Ein Tipp kürzt den Start nur ab
		if e is InputEventScreenTouch and e.pressed:
			_rate = 7
		return
	if busy:
		return
	if e is InputEventScreenTouch and e.pressed:
		if not _drag and p.y > _card.position.y:
			_drag = true
			_touch = e.index
			_from = p
	elif e.index != _touch or not _drag:
		return
	elif e is InputEventScreenDrag:
		_ins = clampf((p.y - _from.y) / TRAVEL, -0.25, 1)
		if _ins >= 1:
			_drag = false
			_touch = -1
			_plug()
	else:
		_drag = false
		_touch = -1
		var d := p.y - _from.y
		if _ins > 0.4 or d > 24 or absf(d) < 8:
			_plug()


func _plug() -> void:
	if _intro >= 0:
		_rate = 7
		return
	if mode != "start" or busy:
		return
	busy = true
	_goal = 1
	var t := Time.get_ticks_msec()
	while _ins < 0.97 and Time.get_ticks_msec() - t < 900:
		await get_tree().process_frame
	clicked.emit(95.0, 0.6)
	_boost = 2
	create_tween().tween_method(func(a: float):
		_live = a
		_slot.queue_redraw(), _live, 1.0, 0.2)
	await get_tree().create_timer(0.06 if Kit.calm else 0.62).timeout
	# Der Lüfter der Karte wird zur Scheibe des Menüs, die Kamera fährt in die Karte
	_goal = -1
	var fy := _rest + TRAVEL + _fy
	_disc.position.y = fy
	_disc.scale = Vector2.ONE * _fs / 1.04
	_disc.modulate.a = 1
	_disc.show()
	_card_fan.hide()
	var ride := create_tween()
	if Kit.calm:
		ride.set_speed_scale(50)
	ride.tween_method(func(x: float):
		var q := Kit.ease_css(x, 0.4, 0, 0.3, 1)
		var z := lerpf(1, 2.4, q)
		var y := lerpf(fy, pages.DY, q)
		_card.scale = Vector2.ONE * z
		_card.position = Vector2(pages.vw / 2 * (1 - z), y - _fy * z), 0.0, 1.0, 0.7)
	show_page("setup")
	await get_tree().create_timer(0.3).timeout
	busy = false


# ---------------------------------------------------------------- Schleife
func _process(delta: float) -> void:
	if not k:
		return
	var dt := minf(0.033, delta)
	if _goal >= 0 and _front.visible:
		if not _drag and Kit.calm:
			_ins = _goal
		elif not _drag:
			_iv += ((_goal - _ins) * 260 - _iv * 26) * dt
			_ins = minf(1.02, _ins + _iv * dt)
		_hint(dt)
		_card.position = Vector2(0, _rest + _ins * TRAVEL + _dip)
	if _intro >= 0:
		_intro_step(dt)
	_boost *= exp(-dt * 1.6)
	if mode == "game":
		return
	if not Kit.calm:
		# Gleiche Drehrichtung wie im Spiel. Schwung zeigt der Wischer, schneller als 120 Grad/s würden die Flügel flimmern
		var start := mode == "start"
		var want := minf(120, (20 + _ins * 160 + _boost * 500) * smoothstep(0, 1, _done("light")) if start else 60 + _boost * 620)
		_turn = lerpf(_turn, want, 1 - exp(-4 * dt))
		_blur = lerpf(_blur, smoothstep(0.1, 0.8, maxf(_boost, _ins) if start else _boost), 1 - exp(-6 * dt))
		_spin = fposmod(_spin - dt * _turn, 360)
	else:
		_blur = 0
	for f in _fans:
		f.rotor.rotation_degrees = _spin
		f.rotor.modulate.a = 1 - 0.62 * _blur
		f.blur.modulate.a = _blur
		f.shine.modulate.a = 1 - _blur
	_signals(dt)
	var p := _page
	if not p:
		return
	p.age += dt
	if p.d.get("ball"):
		var was := p.since
		p.since += dt
		if was <= ROLL * 0.45 and p.since > ROLL * 0.45:
			clicked.emit(380.0, 0.18)
		if was < SAID and p.since >= SAID:
			for o in p.d.items:
				if o.id == "zero" and o.texts:
					o.texts[0].t = Words.t(o.then)
	for id in p.lit.keys():
		p.lit[id] = 1.0 if Kit.calm else minf(1, p.lit[id] + dt / 0.34 * (-1 if p.out.has(id) else 1))
		if p.lit[id] < 0:
			p.lit.erase(id)
			p.out.erase(id)
			continue
		p.dots[id] = fposmod(p.dots.get(id, 0.0) + dt / 2.6, 1.0)
	var moved: bool = not p.d.get("ball", {}).is_empty() or (p.d.has("sensor") and not Kit.calm) or p.d.has("alive")
	if p.read and p.read.at != p.get_meta("at", -1.0):
		p.set_meta("at", p.read.at)
		moved = true
		if p.name_ == "parts":
			_parts_at = p.read.at
	for i in p.d.items.size():
		var want := 1.0 if _on(p.d.items[i], p) else 0.0
		var a: float = p.state.get(i, 0.0)
		if a != want:
			p.state[i] = move_toward(a, want, dt / 0.14)
			moved = true
	for i in p.shake.keys():
		p.shake[i] += dt / 0.3
		if p.shake[i] >= 1:
			p.shake.erase(i)
		moved = true
	var key := _down + "|" + _hot
	if key != p.get_meta("key", ""):
		p.set_meta("key", key)
		moved = true
	if moved:
		p.over.queue_redraw()
	p.flow.queue_redraw()
