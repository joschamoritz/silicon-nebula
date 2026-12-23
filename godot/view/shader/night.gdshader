shader_type canvas_item;
render_mode unshaded;
uniform vec2 heart;
uniform float zone[5];
uniform float core;
varying vec2 vP;
void vertex() { vP = vec2(VERTEX.x, -VERTEX.y); }
// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float k = clamp((x - a) / (b - a), 0., 1.); return k * k * (3. - 2. * k); }
void fragment(){ vec2 q = abs(vP - heart); float d = max(max(q.x, q.y), (q.x + q.y)*.62), a = core;
      a = max(a, zone[4]*ss(1.62,1.70,d)); a = max(a, zone[3]*ss(2.80,2.90,d)); a = max(a, zone[2]*ss(4.05,4.15,d)); a = max(a, zone[1]*ss(5.55,5.65,d)); a = max(a, zone[0]*ss(7.35,7.45,d));
      COLOR = vec4(.012, .013, .016, a*.93); }
