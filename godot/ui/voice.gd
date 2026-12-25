class_name Voice
extends Control
## Unsichtbare Beschreibung der gezeichneten Menüs für Bildschirmleser: Namen, Rollen, Zustände und Reihenfolge.
## Zeichnet nichts und nimmt keine Berührung an. Arbeitet nur, solange ein Bildschirmleser läuft.
## Mit Godot 4.8 erreicht VoiceOver auf dem iPhone nur das Fenster selbst (godotengine/godot, Fehler 126385), unter Windows geht es.

const EVERY := 0.2             ## s zwischen zwei Blicken auf die Seite

var menu: Menu
var _shown := []               ## zuletzt gemeldete Teile
var _made := {}                ## id -> Element beim Bildschirmleser
var _wait := 0.0


func _init(of: Menu) -> void:
	menu = of
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Alle Teile der offenen Seite in Lesereihenfolge: id, name, more (Erklärung), role, r (Lage in Punkten),
## act (Auslöser), on (Schalter oder Auswahl), off (gesperrt), live (wird von selbst vorgelesen)
func parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match menu.mode:
		"start":
			_add(out, "card", "Silicon Nebula", AccessibilityServer.ROLE_BUTTON, Rect2(menu._card.position, Vector2(menu.pages.vw, menu._h)), {"act": menu._plug})
		"game":
			_game(out)
		_:
			if menu._page:
				_page(out, menu._page)
	for o in out:
		o.id = menu.mode + "/" + o.id
		if menu.mode != "game":
			o.r.position += menu.stage.position
	return out


func _add(out: Array[Dictionary], id: String, name_: String, role: int, r: Rect2, more := {}) -> void:
	var o := {"id": id, "name": name_, "role": role, "r": r}
	o.merge(more)
	out.append(o)


func _game(out: Array[Dictionary]) -> void:
	var main := menu.host
	if main.tale:
		_add(out, "tale", Words.t("Weiter|nächstes"), AccessibilityServer.ROLE_BUTTON, Rect2(Vector2.ZERO, size), {"act": func(): if main.tale: main._end_tale(0.45)})
	elif main.playing:
		_add(out, "cells", Words.t("Zellen") + " " + main.hud._text, AccessibilityServer.ROLE_STATIC_TEXT, Rect2(12, main.hud.top, 120, 48))
		_add(out, "pause", "Pause", AccessibilityServer.ROLE_BUTTON, main.hud.key_area(), {"act": menu.pause})


func _page(out: Array[Dictionary], p: Menu.Page) -> void:
	var d := p.d
	var pages := menu.pages
	var head := ". ".join(d.head.map(func(t): return Words.t(t).trim_suffix(".")).filter(func(t): return t))
	if head:
		_add(out, "head", head, AccessibilityServer.ROLE_STATIC_TEXT, Rect2(24, pages.top0(), pages.vw - 48, 44), {"live": AccessibilityServer.LIVE_POLITE})
	for i in d.get("said", []).size():
		_add(out, "said%d" % i, d.said[i][0], AccessibilityServer.ROLE_STATIC_TEXT, d.said[i][1], {} if head or i else {"live": AccessibilityServer.LIVE_POLITE})
	if p.read:
		for q in p.read.said():
			var more := {"see": p.read.scroll.bind(q.at)}
			if q.row >= 0:
				more.act = menu.press.bind("c%d" % q.row)
			_add(out, "row%d" % q.nr, q.t, AccessibilityServer.ROLE_BUTTON if q.row >= 0 else AccessibilityServer.ROLE_STATIC_TEXT, q.r, more)
	var seen := {}
	for o in d.items:
		var twin: bool = not o.texts and d.items.any(func(b): return b.id == o.id and b.texts)      # Lötstelle oder Mulde zu einer beschrifteten Taste
		var disc: bool = o.id == d.main and not o.texts and o.id != "start"                        # dasselbe wie der Lüfter
		if not twin and not disc and not seen.has(o.id):
			seen[o.id] = true
			_item(out, o)
	var c: Vector2 = menu._disc.position
	_add(out, "disc", Words.t(Menu.CAP[d.main]), AccessibilityServer.ROLE_BUTTON, Rect2(c - Vector2.ONE * Menu.DR, Vector2(2, 2.7) * Menu.DR), {"act": _main})
	if menu._cap_dim:                  # kurze Antwort unter dem Lüfter, zum Beispiel warum ein Level zu ist
		_add(out, "answer", menu._cap, AccessibilityServer.ROLE_STATIC_TEXT, Rect2(c + Vector2(-106, 46), Vector2(212, 48)), {"live": AccessibilityServer.LIVE_ASSERTIVE})


func _main() -> void:
	if menu._page:
		menu.press(menu._page.d.main)


func _item(out: Array[Dictionary], o: Dictionary) -> void:
	var pages := menu.pages
	var role := AccessibilityServer.ROLE_BUTTON
	var more := {"act": menu.press.bind(o.id)}
	var name_ := ""
	if o.has("num"):
		name_ = pages.spell(o.num)
		role = AccessibilityServer.ROLE_RADIO_BUTTON
		more.on = o.on
		if o.lock:
			more.off = true
			more.more = Words.t("Öffnet sich nach Level %s", [o.num - 1])
	elif o.id == menu._sure:
		name_ = Words.t(Menu.SURE[o.id][0])
	elif o.texts:
		name_ = o.texts[0].t
		more.more = o.texts[0].sub
		if o.id in ["sound", "music", "buzz", "control"]:
			role = AccessibilityServer.ROLE_CHECK_BUTTON
			more.on = o.on
		elif Menu.GRADES.has(o.id):
			role = AccessibilityServer.ROLE_RADIO_BUTTON
			more.on = o.on
		elif Licenses.LINKS.has(o.id):
			role = AccessibilityServer.ROLE_LINK
	elif o.id == "round":
		name_ = "Idle Loop"
		if not pages.loop_open():
			more.off = true
			more.more = Words.t("Öffnet sich nach Level %s", [pages.levels.size()])
	elif o.id == "start":
		name_ = pages.spell(pages.sel)
	elif Menu.CAP.has(o.id):
		name_ = Words.t(Menu.CAP[o.id])
	_add(out, o.id, name_, role, o.r, more)


# ---------------------------------------------------------------- Meldung an den Bildschirmleser
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0 or not menu.k or not get_tree().is_accessibility_enabled():
		return
	_wait = EVERY
	var now := parts()
	if now.map(_look) == _shown.map(_look):
		return
	_shown = now
	var ids := now.map(func(o): return o.id)
	for id in _made.keys():            # entfernen geht nur außerhalb der Meldung
		if not ids.has(id):
			AccessibilityServer.free_element(_made[id])
			_made.erase(id)
	queue_accessibility_update()


## Was sich ändern muss, damit neu gemeldet wird. Auslöser gehören nicht dazu
func _look(o: Dictionary) -> Array:
	return [o.id, o.name, o.get("more", ""), o.get("on"), o.get("off", false), o.r]


func _notification(what: int) -> void:
	if what == NOTIFICATION_ACCESSIBILITY_INVALIDATE:       # Godot hat die Elemente mit dem Knoten gelöscht
		_made.clear()
		_shown.clear()
	elif what == NOTIFICATION_ACCESSIBILITY_UPDATE:
		for i in _shown.size():
			_tell(_shown[i], i)


func _tell(o: Dictionary, place: int) -> void:
	if not _made.has(o.id):
		_made[o.id] = AccessibilityServer.create_sub_element(get_accessibility_element(), o.role, place)
	var e: RID = _made[o.id]
	AccessibilityServer.update_set_name(e, o.name)
	if o.role == AccessibilityServer.ROLE_STATIC_TEXT:      # Texte werden über ihren Wert vorgelesen
		AccessibilityServer.update_set_value(e, o.name)
	AccessibilityServer.update_set_description(e, o.get("more", ""))
	AccessibilityServer.update_set_bounds(e, o.r)
	AccessibilityServer.update_set_flag(e, AccessibilityServer.FLAG_DISABLED, o.get("off", false))
	AccessibilityServer.update_set_live(e, o.get("live", AccessibilityServer.LIVE_OFF))
	if o.has("on"):
		AccessibilityServer.update_set_checked(e, o.on)
	if o.has("act"):
		AccessibilityServer.update_add_action(e, AccessibilityServer.ACTION_CLICK, func(_data): o.act.call())
	if o.has("see"):
		AccessibilityServer.update_add_action(e, AccessibilityServer.ACTION_SCROLL_INTO_VIEW, func(_data): o.see.call())
