class_name Fields
extends Node2D
## Feste Rechtecke in Feldern, deren Aussehen ganz aus einem Shader kommt: Platine, Bänder, Platten, Strahlen.

var map: Texture2D
var _rects: Array[Rect2] = []
var _colors: Array[Color] = []
var _parts: Array[Rect2] = []  ## Ausschnitt des Bilds, 0 bis 1
var shader: ShaderMaterial


static func make(parent: Node, file: String, order: int, texture: Texture2D = null) -> Fields:
	var f := Fields.new()
	f.map = texture if texture else load("res://art/parts/bar.png")
	f.shader = ShaderMaterial.new()
	f.shader.shader = load("res://view/shader/%s.gdshader" % file)
	f.material = f.shader
	f.z_index = order
	parent.add_child(f)
	return f


func add(rect: Rect2, color := Color.WHITE, part := Rect2(0, 0, 1, 1)) -> void:
	_rects.append(rect)
	_colors.append(color)
	_parts.append(part)


func _draw() -> void:
	for i in _rects.size():
		var high := map.get_size()
		draw_texture_rect_region(map, _rects[i], Rect2(_parts[i].position * high, _parts[i].size * high), _colors[i])
