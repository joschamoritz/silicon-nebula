shader_type canvas_item;
render_mode unshaded;
// Luft um ein Lüfterrad: drei Lagen Schlieren wandern nach außen, weiten sich und vergehen. Wände werfen einen Windschatten.
uniform sampler2D a : filter_linear, repeat_disable;
uniform sampler2D b : filter_linear, repeat_disable;
uniform sampler2D c : filter_linear, repeat_disable;
uniform sampler2D edge : filter_linear, repeat_enable;   // freie Strecke je Richtung, 1 = reach
uniform float run;
uniform float power;
uniform float reach;
uniform float still;

float layer(sampler2D map, vec2 p, float k) {
	float w = run * .95 + k / 3.;
	float u = mix(fract(w), (k + .5) / 3., still);
	float turn = k * 2.1 + floor(w) * 1.7 * (1. - still) + u * .35;
	float r = reach * (.35 + .75 * u);
	vec2 q = vec2(cos(turn) * p.x + sin(turn) * p.y, cos(turn) * p.y - sin(turn) * p.x) / r;
	if (max(abs(q.x), abs(q.y)) >= 1.) return 0.;
	return textureLod(map, q * .5 + .5, 0.).a * .46 * pow(sin(PI * u), .8);
}

void fragment() {
	vec2 p = (UV - .5) * 2.2 * reach;
	float r = length(p), at = atan(p.y, p.x) / TAU, free = 0.;
	for (int i = -3; i <= 3; i++) {
		float l = texture(edge, vec2(at + float(i) * .06 / max(r, .3) / TAU, .5)).r * reach - .16;
		free += clamp((l + .3 - r) / .6, 0., 1.);
	}
	free /= 7.;
	float x = 1. - (1. - layer(a, p, 0.)) * (1. - layer(b, p, 1.)) * (1. - layer(c, p, 2.));
	COLOR = vec4(vec3(226., 232., 236.) / 255., x * free * free * (3. - 2. * free) * power);
}
