shader_type canvas_item;
// Schwarzer Lack: zwei weiche Lichtkreise und feines Korn, ein Korn je Gerätepixel
uniform vec2 size;
uniform float s;

float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

void fragment() {
	vec2 p = UV * size, a = size * vec2(.2, .12), b = size * vec2(.35, .3);
	float t = 0., r = size.y * .95;
	for (int i = 0; i < 6; i++) t = clamp((length(p - mix(a, b, t)) - 10.) / (r - 10.), 0., 1.);
	vec4 g = t < .5 ? mix(vec4(150., 156., 164., 25.5), vec4(120., 126., 134., 11.5), t * 2.) : mix(vec4(120., 126., 134., 11.5), vec4(0., 0., 0., 71.4), t * 2. - 1.);
	vec3 c = mix(vec3(13., 14., 16.) / 255., g.rgb / 255., g.a / 255.);
	float n = h(mod(floor(UV * size * s), 220.) + 3.7);
	COLOR = vec4(mix(c, vec3(step(.5, n)), abs(n - .5) * 17. / 255.), 1.);
}
