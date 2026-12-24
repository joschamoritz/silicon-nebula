shader_type canvas_item;
render_mode blend_add;
// Lob auf der Platine: Der Strom läuft vom Abzweig ins Wort. Im Bild ist rot die scharfe Fassung, grün der Schein
uniform float wide;
uniform float front;
uniform float power;
uniform float side;

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	float s = (side > 0.0 ? UV.x : 1.0 - UV.x) * wide;
	float on = smoothstep(0.0, 0.5, front - s);
	float tip = on * (1.0 - smoothstep(0.2, 1.1, front - s));
	vec3 c = mix(vec3(1.0, 0.5, 0.1), vec3(1.0, 0.8, 0.45), clamp(power - 0.5, 0.0, 1.0)) * m.r * (power + tip * 0.5)
			+ vec3(1.0, 0.5, 0.08) * m.g * (power * 0.75 + tip * 0.5);
	COLOR = vec4(c * on, 1.0);
}
