class_name Licenses
extends RefCounted
## Texte der Seite „Info & Lizenzen“. Alles kommt aus Godot selbst und aus font/OFL.txt, der Wortlaut bleibt unverändert.
## Nur MoltenVK, das Godot der iPhone-App beilegt, fehlt in Godots Liste.

## Adressen für die beiden Links nach draußen. Solange eine leer ist, sagt die Taste das und öffnet nichts.
const LINKS := {"privacy": "https://joschamoritz.github.io/silicon-nebula/datenschutz/", "support": "https://joschamoritz.github.io/silicon-nebula/support/"}
const LINKS_EN := {"privacy": "https://joschamoritz.github.io/silicon-nebula/en/privacy/", "support": "https://joschamoritz.github.io/silicon-nebula/en/support/"}
const TEXT := Color("d3d6d6")

static var _parts: Array[Dictionary] = []


static func link(id: String) -> String:
	return (LINKS_EN if Words.english else LINKS)[id]


## Drittkomponenten alphabetisch: n Name, l Lizenz, c Urheber. Godot selbst hat eine eigene Seite.
static func parts() -> Array[Dictionary]:
	if _parts:
		return _parts
	for q in Engine.get_copyright_info():
		if q.name == "Godot Engine":
			continue
		var kinds := []
		var owners := []
		for p in q.parts:
			if not kinds.has(p.license):
				kinds.append(p.license)
			for o in p.copyright:
				if not owners.has(o):
					owners.append(o)
		_parts.append({"n": q.name, "l": ", ".join(kinds), "c": owners})
	_parts.append({"n": "MoltenVK", "l": "Apache-2.0", "c": ["2015-2026, The Brenwill Workshop Ltd."]})
	_parts.sort_custom(func(a, b): return a.n.naturalnocasecmp_to(b.n) < 0)
	return _parts


## Godot nennt die MIT-Lizenz nach Debian-Art „Expat“
static func _name(t: String) -> String:
	return t.replace("Expat", "MIT (Expat)")


static func _block(t: String, size: float, weight: int, color: Color, lh: float, before: float, after: float, gap := 0.0) -> Dictionary:
	return {"t": t, "size": size, "weight": weight, "color": color, "lh": lh, "before": before, "after": after, "gap": gap}


static func rows(small: bool) -> Array:
	var out := []
	for i in parts().size():
		var p := _parts[i]
		var name_ := _block(p.n, 14.5 if small else 15.0, 600, Kit.PRINT, 1.3, 8, 0, -0.01)
		var kind := _block(_name(p.l if Words.english else p.l.replace(" and ", " und ").replace(" or ", " oder ")), 13, 400, Kit.MATT, 1.5 if small else 1.55, 0, 9)
		name_.row = i
		kind.end = i
		out.append(name_)
		out.append(kind)
	out[0].before = 0
	return out


static func text(id: String, small: bool) -> Array:
	if id == "godot":
		return _flow(Engine.get_license_text(), small)
	if id == "sora":
		return _flow(FileAccess.get_file_as_string("res://font/OFL.txt"), small)
	var p := parts()[int(id)]
	var out := [_block(p.n, 19, 700, Kit.PRINT, 1.2, 0, 10, -0.03)]
	for o in p.c:
		out.append(_block("© " + o, 13.5 if small else 14.0, 400, Kit.MATT, 1.5 if small else 1.55, 0, 4))
	var all := Engine.get_license_info()
	var seen := []
	for q in p.l.replace(" and ", ", ").replace(" or ", ", ").split(", "):
		if not seen.has(q):
			seen.append(q)
			out.append(_block(_name(q), 14, 600, Kit.PRINT, 1.3, 20, 8))
			out.append_array(_flow(all[q], small))
	return out


## Die Originale sind bei etwa 75 Zeichen fest umbrochen. Zeilen eines Absatzes werden verbunden,
## vor Aufzählungen und Copyright-Zeilen wird getrennt, reine Strichzeilen entfallen.
static func _flow(t: String, small: bool) -> Array:
	var rule := RegEx.create_from_string("^[-=*_]{5,}$")
	var title := RegEx.create_from_string("^[A-Z][A-Z &,'-]{5,}$")
	var fresh := RegEx.create_from_string("(?i)^(\\(?[a-z0-9]{1,2}[.)]\\s|\\d+(\\.\\d+)+\\.?\\s|[-*•]\\s|Copyright\\b|\\(c\\) )")
	var list := []
	var cur := ""
	for raw in t.replace("\r", "").split("\n"):
		var l := raw.strip_edges()
		if l == "" or rule.search(l):
			list.append(cur)
			cur = ""
			continue
		var head := cur == "" and l.length() < 50 and title.search(l) != null
		if fresh.search(l):
			list.append(cur)
			cur = ""
		cur += (" " if cur else "") + l
		if head:
			list.append(cur)
			cur = ""
	list.append(cur)
	var out := []
	for q in list:
		if q == "":
			continue
		if (q.length() < 50 and title.search(q)) or q.begins_with("SIL OPEN FONT LICENSE"):
			out.append(_block(q, 14, 600, Kit.PRINT, 1.3, 20, 8))
		else:
			out.append(_block(q, 13.5 if small else 14.0, 400, TEXT, 1.5 if small else 1.55, 0, 12))
	return out
