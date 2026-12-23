shader_type canvas_item;
// Startanimation: Die Karte entsteht als wachsender Kreis um die Scheibe, sein Rand leuchtet. Maße in Gerätepixeln
uniform vec2 mid;
uniform float r = 0.0;
uniform float s = 1.0;
uniform float light = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = distance(at, mid);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.784, 0.376), light * clamp(1.25 * s + 0.5 - abs(d - r + 1.5 * s), 0.0, 1.0));
	COLOR.a *= clamp(r - d + 0.5, 0.0, 1.0);
}
