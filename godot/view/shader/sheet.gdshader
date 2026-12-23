shader_type canvas_item;
render_mode unshaded;
uniform sampler2D state : filter_nearest, repeat_disable;
uniform float rows;
uniform float t;
uniform float still;
uniform float tall;
uniform vec2 eye;
varying vec2 at_p;
void vertex() { at_p = vec2(VERTEX.x + 5.5, VERTEX.y + .5); }
// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float k = clamp((x - a) / (b - a), 0., 1.); return k * k * (3. - 2. * k); }
float h21(vec2 p){ p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
      return mix(mix(h21(i), h21(i+vec2(1.,0.)), f.x), mix(h21(i+vec2(0.,1.)), h21(i+vec2(1.,1.)), f.x), f.y); }
    vec4 at(vec2 c){ if(c.x < 0. || c.x > 10. || c.y < 0. || c.y >= rows) return vec4(1.,0.,0.,0.); vec4 s = texture(state, (c + .5)/vec2(11., rows)); return vec4(floor(s.r*255. + .5), s.gba); }
    float ln(float x, float s){ float i = floor(x); return mix(h21(vec2(i, s)), h21(vec2(i + 1., s)), x - i) - .5; }
    float jag(float x, float s){ return .22*ln(x*2.7 + s*.37, s) + .07*ln(x*8.3, s + 31.); }
    // Zu welcher Scherbe gehört der Punkt, wie weit ist es zur senkrechten und waagerechten Naht und wer liegt gegenüber
    void look(vec2 q, out vec2 c, out vec2 d, out vec4 v, out vec4 w, out vec2 n){
      vec2 i = floor(q); n = floor(q + .5);
      vec4 a = at(vec2(n.x - 1., i.y)), b = at(vec2(n.x, i.y)), e = at(vec2(i.x, n.y - 1.)), f = at(vec2(i.x, n.y));
      vec2 g = q + vec2(a.x > 1.5 && b.x > 1.5 ? jag(q.y, n.x + 3.) : 0., e.x > 1.5 && f.x > 1.5 ? jag(q.x, n.y + 57.) : 0.);
      c = floor(g); if(at(c).x < 1.5) c = i;
      d = abs(g - n); v = c.x < n.x ? b : a; w = c.y < n.y ? f : e;
    }
    // Bruchbild: Sprünge laufen von einem Punkt nahe der Mitte zum Rand und teilen die Scherbe in n Stücke. x: Stück, y: Abstand zum Sprung, z: Lage im Stück
    float off(float k, float n, float sd){ return k + .5*(h21(vec2(mod(k + n, n), sd*91.)) - .5); }
    vec3 part(vec2 q, float n, float sd){
      q -= vec2(h21(vec2(sd, 3.)) - .5, h21(vec2(sd, 8.)) - .5)*.26; float l = length(q);
      float x = fract((atan(q.y, q.x) + .9*ln(l*7., sd*50.))/6.28318 - sd)*n, i = floor(x + .5), o = off(i, n, sd), k = x > o ? i : i - 1.;
      return vec3(mod(k + n, n), l*abs(x - o)*6.28318/n, x - k);
    }
    float bead(vec2 o, float s, inout vec3 col, float dull){                 // Lötzinn, Licht von links oben
      float k = length(o)/s; if(k > 1.25) return 0.;
      float l = clamp(.5 - dot(o, vec2(.6,.8))/s*.55, 0., 1.);
      vec3 tin = mix(vec3(.26,.27,.275), vec3(.74,.76,.76), l*l) + vec3(.35)*ss(.35,0.,length(o/s + vec2(.3,.4)));
      tin = mix(tin, vec3(.10,.10,.105) + .10*l, dull);
      col = mix(col*mix(1., .45, ss(1.25,.95,k)), tin, ss(1.,.88,k)); return 1.;
    }
    void fragment(){ vec2 p = at_p;
      vec2 c, d, n; vec4 v, w; look(p, c, d, v, w, n);
      vec4 s = at(c); if(s.x > 5.5 || s.x < 1.5) discard;
      if((v.x < 1.5 && d.x < .035) || (w.x < 1.5 && d.y < .035)) discard;     // Goldkante bleibt frei, auch von fallenden Stücken
      float f = s.y, id = h21(c + 5.), sd = fract(s.w*.93 + id), lit = 1. + .7*s.z, crack = 0., loose = 0.; vec2 m = c + .5, q = p - m;
      float many = fract(sd*7.3), pieces = many < .30 ? 2. : many < .70 ? 3. : 4.;
      if(s.x > 2.5){
        float move = 1. - still, hit = 1.;
        if(s.x < 3.5){ loose = 1.; crack = f; lit = 1. - .38*f; q += move*(.006 + .016*f)*vec2(sin(t*61. + id*9.), cos(t*53. + id*7.)); }
        else if(s.x < 4.5){                                                  // jedes Stück fällt für sich: etwas versetzt, verschieden schnell, mit eigener Drehung
          crack = 1.; hit = 0.;
          for(int i = 0; i < 4; i++){
            float k = float(i); if(k >= pieces || hit > .5) continue;
            float a = h21(vec2(k, sd*37.)), b = h21(vec2(k + 5., sd*61.)), g = clamp((f - .38*a)/(1. - .38*a), 0., 1.);
            float w1 = (.5*(off(k, pieces, sd) + off(k + 1., pieces, sd))/pieces + sd)*6.28318, turn = (b - .5)*2.4*g*move;
            vec2 mid = vec2(cos(w1), sin(w1))*.26, u = q - mid*(1. + (.10 + .35*b)*g*mix(.5, 1., move));
            u = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn)))*u/(1. - (.40 + .28*a)*g*g*move) + mid;
            if(abs(part(u, pieces, sd).x - k) < .5){ hit = 1.; q = u; lit = .62*pow(1. - g, 1.5); }
          }
        } else { q /= mix(.66, .46 + .36*f, move); lit = .22 + .38*f; }
        if(hit < .5) discard;
        vec2 c2; look(m + q, c2, d, v, w, n); if(abs(c2.x - c.x) + abs(c2.y - c.y) > .1) discard;
      }
      vec2 z = m + q; float alone = step(3.5, s.x);
      // Angelaufenes Kupfer: weiche große Verläufe, ein breiter Glanz und je Scherbe ein Hauch anderer Ton und Winkel
      float age = vn(z*.38 + 4.)*.75 + vn(z*1.1)*.25;
      vec3 col = mix(vec3(.300,.186,.142), vec3(.205,.138,.112), ss(.25,.75,age))*(.90 + .20*id);
      float glint = .5 + .5*sin((z.x*.55 + z.y)*.62 + id*.9 + eye.y*.22); col += vec3(.170,.112,.086)*pow(glint, 4.);
      // Nähte und Ränder
      for(int i = 0; i < 2; i++){
        vec4 o = i == 0 ? v : w; float e = i == 0 ? d.x : d.y, along = i == 0 ? z.y : z.x, line = i == 0 ? n.x : n.y + 40.;
        float up = i == 0 ? step(line, z.x) : step(n.y, z.y), edge = step(o.x, 1.5), torn = max(alone, step(3.5, o.x))*(1. - edge);
        float open = max(loose*f, o.x > 2.5 && o.x < 3.5 ? o.y : 0.)*(1. - edge), wide = edge*.035 + torn*.012 + (loose > .5 || o.x == 3. ? .012 + .030*open : 0.)*(1. - edge);
        if(e < wide) discard;
        if(edge > .5){                                                       // Außenkante mit umlaufender Prägung
          float other = i == 0 ? (w.x < 1.5 ? d.y : 1.) : (v.x < 1.5 ? d.x : 1.), in1 = ss(.215,.235,other);
          col *= 1. - .55*in1*ss(.016,.004,abs(e - .235)); col += vec3(.10,.065,.05)*in1*ss(.014,.002,abs(e - .235 - (up > .5 ? .020 : -.020)));
        } else if(torn + open < .01) col *= 1. - .50*ss(.017,.004,e); // im Ruhezustand nur ein feiner Haarriss
        float k = ss(wide + .045, wide + .008, e)*max(max(edge*.75, torn), max(open*.8, .16));
        col = mix(col, up > .5 ? vec3(.72,.46,.34) : vec3(.045,.028,.022), k*(up > .5 ? .80 : .75));
        // Lötstellen: ungleich verteilt am Rand zum Boden
        float cellAt = floor(along/.58), a1 = h21(vec2(cellAt, line)), a2 = h21(vec2(line, cellAt + 9.)), mid = (cellAt + .5 + (a1 - .5)*.45)*.58;
        if(o.x == 1. && a2 > .22) bead(vec2(along - mid, (e - .10)*(up > .5 ? 1. : -1.)), (.050 + .035*a1), col, alone + loose*step(a1*.6, f));
      }
      // Berührt: Die Sprünge laufen nacheinander von außen zur Mitte, dazwischen kurze Nebenrisse
      if(crack > 0.){
        vec3 b = part(q, pieces, sd); float l = length(q), k = floor(b.z > .5 ? b.x + 1.5 : b.x + .5); k = mod(k, pieces);
        float g = clamp((crack - k/pieces*.60)/.34 + .35*step(k, .5), 0., 1.), on = ss(.72 - .76*g, .77 - .76*g, l)*step(.001, g);
        float h1 = h21(vec2(b.x + 11., sd*23.)), g2 = clamp((crack - .15 - .45*h1)/.35, 0., 1.);
        float o2 = (abs(b.z - .5 - .25*(h1 - .5)) + .10*ln(l*11., sd*70. + b.x))*l*6.28318/pieces, on2 = ss(.74 - .42*g2, .78 - .42*g2, l)*step(.35, h1)*step(.001, g2);
        col = mix(col, vec3(.60,.37,.26), on*.6*ss(.014,.004,abs(b.y - .030)));
        col = mix(col, vec3(.004), max(on*ss(.026,.013,b.y), on2*ss(.016,.006,abs(o2))));
      }
      vec2 e2 = (vec2(p.x - 5.5, .5 - p.y) - eye)/vec2(4.70, tall); col *= lit*(1. - .30*ss(.6,1.4,length(e2)));
      COLOR = vec4(col, 1.);
    }
