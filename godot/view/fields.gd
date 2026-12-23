class_name Fields
extends Node2D
## Feste Rechtecke in Feldern, deren Aussehen ganz aus einem Shader kommt: Platine, Bänder, Platten, Strahlen.

var map: Texture2D
var _rects: Array[Rect2] = []
var _colors: Array[Color] = []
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


func add(rect: Rect2, color := Color.WHITE) -> void:
	_rects.append(rect)
	_colors.append(color)


func _draw() -> void:
	for i in _rects.size():
		draw_texture_rect(map, _rects[i], false, _colors[i])
