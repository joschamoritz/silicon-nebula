class_name Sprites
extends Node2D
## Eine Schicht gleicher Bilder in Spielfeldern (1 = ein Feld, y nach unten). Je Bild neu füllen: clear(), put(), fertig.

var map: Texture2D
var lean := Transform2D.IDENTITY   ## kippt das Bild im Raum, gilt für alles, was danach kommt
var _items: Array[Array] = []


static func make(parent: Node, texture: Texture2D, order: int, add := false) -> Sprites:
	var s := Sprites.new()
	s.map = texture
	s.z_index = order
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = m
	parent.add_child(s)
	return s


func clear() -> void:
	if _items:
		_items.clear()
		queue_redraw()


## turn: Drehung gegen den Uhrzeigersinn, power: Helligkeit der Farbe, negative Breite spiegelt.
## part: sichtbarer Anteil des Bilds vom rechten Ende her, für Teile, die aus einem Schacht fahren
func put(x: float, y: float, w: float, h: float, turn := 0.0, color := Color.WHITE, power := 1.0, part := 1.0) -> void:
	if w == 0.0 or h <= 0.0:
		return
	if not _items:
		queue_redraw()
	_items.append([Vector2(x, y), Vector2(absf(w), h), -turn, Color(color.r * power, color.g * power, color.b * power, color.a), Vector2(signf(w), 1.0), part, lean])


func _draw() -> void:
	var size := map.get_size()
	for i in _items:
		draw_set_transform_matrix(Transform2D(0.0, i[0]) * i[6] * Transform2D(i[2], i[4], 0.0, Vector2.ZERO))
		draw_texture_rect_region(map, Rect2(-i[1] * 0.5, i[1]), Rect2(size.x * (1.0 - i[5]), 0, size.x * i[5], size.y), i[3])
