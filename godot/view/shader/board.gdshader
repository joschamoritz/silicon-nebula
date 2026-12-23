shader_type canvas_item;
render_mode unshaded;
uniform sampler2D normals : filter_linear, repeat_disable;
uniform vec2 eye;
uniform float t;
uniform float tall;
uniform vec3 lp[9];
uniform vec3 lc[9];
uniform vec2 bp[3];
uniform vec3 bc[3];
varying vec2 vP;
uniform vec2 origin;
void vertex() { vP = vec2(origin.x + VERTEX.x, -(origin.y + VERTEX.y)); }
// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float w = clamp((x - a) / (b - a), 0., 1.); return w * w * (3. - 2. * w); }
vec4 relief(vec2 uv) {
  float rim = .5 / float(textureSize(normals, 0).x), u = clamp(uv.x * .5, rim, .5 - rim);
  vec4 a = texture(normals, vec2(u, uv.y));
  vec2 n = vec2(a.r, texture(normals, vec2(u + .5, uv.y)).r) * 2. - 1.;
  return vec4(vec3(n, sqrt(max(1. - dot(n, n), 0.))) * .5 + .5, a.a);
}
float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
      return mix(mix(h21(i), h21(i+vec2(1.,0.)), f.x), mix(h21(i+vec2(0.,1.)), h21(i+vec2(1.,1.)), f.x), f.y); }
    vec3 below(vec2 q, float s){                                             // tiefer liegende Lagen mit wandernden Signalen
      vec2 g = q*s, i = floor(g), f = fract(g)-.5; float r = h21(i), l = 0.;
      float a = r < .5 ? f.x : f.y, b = r < .5 ? g.y : g.x;
      l = ss(.07,.03,abs(a));
      float run = ss(.86,1.,sin(b*.7 + h21(vec2(r < .5 ? i.x : i.y, 3.))*6.28 - t*1.1));
      return vec3(.95,.62,.24)*l*(.045 + .55*run) + vec3(.12,.15,.19)*step(.86,r)*step(max(abs(f.x),abs(f.y)),.36)*.5;
    }
    void fragment(){
      vec4 c = texture(TEXTURE, UV), s = relief(UV);
      vec3 n = normalize(s.xyz*2.-1.);
      float dif = max(dot(n, normalize(vec3(-.5,.62,.75))), 0.);
      vec3 col = c.rgb * (.42 + 1.05*dif);
      float up = dot(n.xy, normalize(vec2(-.5,.86)));
      // Studiolicht: weiches Fenster oben links und ein breiter Glanz, der mit der Kamera wandert
      float sweep = ss(1.,0.,abs(fract((vP.x*.55 + vP.y - eye.y*.35)*.075)-.5)*3.2);
      col += s.a*vec3(.92,.96,1.)*(.20*ss(.30,.62,up)*ss(1.,.72,up)) + s.a*c.rgb*sweep*.30 + s.a*vec3(.016)*sweep;
      vec3 glow = vec3(0.);
      for(int i=0;i<9;i++){
        vec3 l = vec3(lp[i].xy - vP, .5); float fall = max(0., 1.-length(l.xy)/lp[i].z); fall *= fall;
        vec3 k = normalize(l); float hl = pow(max(dot(n, normalize(k+vec3(0.,0.,1.))),0.), 22.);
        glow += lc[i]*fall*(c.rgb*3.*max(dot(n,k),0.) + s.a*hl*.42 + .02);
      }
      for(int i=0;i<3;i++){
        vec3 l = vec3(0., bp[i].x - vP.y, .4); float fall = max(0., 1.-abs(l.y)/1.7); fall *= fall*bp[i].y;
        vec3 k = normalize(l); float hl = pow(max(dot(n, normalize(k+vec3(0.,0.,1.))),0.), 22.);
        glow += bc[i]*fall*(c.rgb*2.6*max(dot(n,k),0.) + s.a*hl*.4 + .02);
      }
      col += glow;
      if(c.a < .99){
        vec2 q = vP - eye*.35;
        vec3 deep = vec3(.006,.008,.011) + below(q, 1.6)*.8 + below(q*1.35 - eye*.12 + 9., 2.6)*.35;
        col = mix(deep, col, c.a);
      }
      // Weiche Obergrenze: alle Kanäle mit demselben Faktor, damit Gold nicht ins Zitronengelb kippt
      float top = max(col.r, max(col.g, col.b));
      if(top > .60) col *= (.60 + .36*(1. - exp((.60 - top)/.36)))/top;
      vec2 v = (vP - eye)/vec2(4.70, tall);
      col *= 1. - .30*ss(.6,1.4,length(v));
      COLOR = vec4(col, 1.);
    }
