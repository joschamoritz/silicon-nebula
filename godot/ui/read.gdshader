shader_type canvas_item;
// Der Text läuft oben und unten weich aus, außerhalb der Mulde ist nichts zu sehen
uniform float top;
uniform float low;
uniform float s = 1.0;
varying float y;

void vertex() {
	y = VERTEX.y;
}

void fragment() {
	COLOR.a *= clamp((y - top) / (22.0 * s), 0.0, 1.0) * clamp((low - y) / (30.0 * s), 0.0, 1.0);
}
