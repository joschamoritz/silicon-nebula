shader_type canvas_item;
render_mode unshaded;
// Ruhe am Ziel: Dem Computer geht der Strom aus. Jedes Teil hat seinen eigenen Zeitpunkt (Bild plan), das fernste zuerst.
// Es verliert Farbe und Licht und bleibt als graues Teil stehen. Nur der Sockel bleibt an, bis kern auch ihn abschaltet
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D plan : repeat_disable, filter_linear;
uniform vec2 heart;
uniform float rows;
uniform float zeit;
uniform float still;
uniform float kern;
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec2 q = abs(p - heart);
	float aus = mix(0.4 + texture(plan, vec2((p.x + 5.5) / 11.0, (p.y + 0.5) / rows)).r * 1.2, 0.45, still);
	float an = 1.0 - smoothstep(aus, aus + mix(0.3, 0.8, still), zeit);
	float raum = 1.0 - smoothstep(0.45, 1.5, zeit);
	vec3 tot = vec3(min(c.r, min(c.g, c.b))) * 0.92 + c * 0.05;
	vec3 col = mix(tot, c, an) * mix(0.34, 1.0, max(raum, an * 0.8));
	float ziel = 1.0 - smoothstep(1.11, 1.15, max(q.x, q.y));
	col += vec3(1.0, 0.72, 0.34) * 0.075 * exp(-max(0.0, length(max(q - 1.1, 0.0))) * 1.5) * (1.0 - raum);   // der Sockel scheint auf seine Umgebung
	col = mix(col, c, ziel);
	COLOR = vec4(mix(col, vec3(min(col.r, min(col.g, col.b))) * mix(0.30, 0.16, ziel), kern), 1.0);
}
