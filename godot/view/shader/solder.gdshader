shader_type canvas_item;
render_mode unshaded;
uniform float n;
uniform float k;
uniform float an;
uniform float px;
uniform float seite;
uniform float da;
uniform float quer;
uniform vec3 heiss;
varying vec2 at_p;
void vertex() { at_p = mix(vec2(VERTEX.x, -VERTEX.y), vec2(-VERTEX.y, VERTEX.x), quer) + vec2((n - 1.) / 2., 0.); }
// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float w = clamp((x - a) / (b - a), 0., 1.); return w * w * (3. - 2. * w); }
float hash(vec2 q){ return fract(sin(dot(q, vec2(41.3, 289.1))) * 43758.5); }
    float korn(vec2 q){ vec2 i = floor(q), f = fract(q); f = f*f*(3.-2.*f); return mix(mix(hash(i), hash(i+vec2(1.,0.)), f.x), mix(hash(i+vec2(0.,1.)), hash(i+1.), f.x), f.y); }
    float smin(float a, float b, float r){ float h = max(r - abs(a - b), 0.) / r; return min(a, b) - h*h*r*.25; }
    // Halbe Breite der Naht: von Hand gezogen, also nie ganz gerade, an den Wänden läuft sie hoch
    float halb(float x){ float e = min(x + .5, n - .5 - x); return .345 + .07 * (korn(vec2(x*.9 + 3.7, 2.)) - .5) + .035 * (korn(vec2(x*2.1, 9.)) - .5) + .02 * exp(-max(e + .1, 0.) * 4.); }
    // Erst wird das Zinn weich, ab gut der Hälfte reißt es auf: Die Lücke ist erst kurz vor dem freien Weg breit genug
    float auf(){ return ss(.55, 1., k); }
    // Tropfen von a bis b, an beiden Enden rund. Wird er kürzer als breit, schrumpft er
    float tropfen(vec2 q, float a, float b, float r){ r = min(r, max((b - a) * .5, 0.)); return length(vec2(max(max(a + r - q.x, q.x - b + r), 0.), q.y)) - r; }
    // Abstand zum Rand des Zinns, innen negativ
    float zinn(vec2 q){
      float R = halb(q.x), warm = ss(.04, .58, k), dx = q.x - an, A = -.67, B = n - .33;
      q.y -= .03 * (korn(vec2(q.x*1.3, 5.)) - .5) * (1. - warm);
      R *= 1. - .62 * warm * exp(-dx*dx * 3.6) * (1. - auf());
      float ganz = tropfen(q, A, B, R); if (k < .53) return ganz;
      float o = auf(), r = R * (1. + .10 * sin(o * 3.14));
      return mix(ganz, smin(tropfen(q, mix(an, B, o), B, r), tropfen(q, A, mix(an, A, o), r), .22 * (1. - o)+.001), ss(.53, .64, k));
    }
    float hoch(vec2 q){ float t = clamp(-zinn(q) / .36, 0., 1.), u = 1. - t, fl = ss(.0, .3, k - abs(q.x - an) * .09);
      return sqrt(max(1. - u*u, 0.)) * .30 + (1. - fl) * (.022 * korn(vec2(q.x*1.9 + q.y*1.6, q.y*2.2)) + .004 * korn(vec2(q.x*5. + q.y*3., q.y*5.))) + fl * .012 * sin(q.x*9. - k*22.) * sin(q.y*8. + k*15.); }
    void lege(inout vec4 c, vec3 f, float a){ c.rgb = mix(c.rgb, f, a); c.a = c.a + a * (1. - c.a); }
    float rand(float d){ return clamp(.5 - d / px, 0., 1.); }
    void fragment(){ vec2 p = at_p;
      vec4 c = vec4(0.);
      vec2 mitte = vec2((n - 1.) / 2., 0.);
      // Verzinnte Bahn darunter: ein flacher, matter Streifen mit feinem Goldrand, von Wand zu Wand
      vec2 bq = abs(p - mitte) - vec2(n * .5 + .02, .33) + .10; float band = length(max(bq, 0.)) + min(max(bq.x, bq.y), 0.) - .10, ruhe = ss(.75, 1., k);
      lege(c, mix(vec3(.60, .45, .18), vec3(.40, .30, .12), ruhe), rand(band));
      float in1 = band + .028;
      lege(c, mix(vec3(.105, .112, .118), vec3(.135, .143, .150), clamp(.5 + p.y, 0., 1.)) * (.94 + .12 * korn(vec2(p.x*3., p.y*40.))), rand(in1));
      float d = zinn(p), innen = 1.;
      // Schatten, dann das Zinn
      lege(c, vec3(0.), .6 * da * innen * ss(.10, -.10, zinn(p + mix(vec2(-.05, .08), vec2(.08, -.05), quer))));
      float voll = rand(d) * da * innen;
      if (voll > 0.) {
        float e = .014, h = hoch(p), fl = ss(0., .3, k - abs(p.x - an) * .09);
        vec3 N = normalize(vec3(h - hoch(p + vec2(e, 0.)), h - hoch(p + vec2(0., e)), e * .75));
        // Spiegelung quer zur Naht: heller Himmel oben, scharfe dunkle Kante, Bodenlicht unten
        N.xy = mix(N.xy, N.yx, quer); float y = N.y - N.x * .35;
        vec3 t = mix(vec3(.40, .415, .425), vec3(.74, .765, .78), ss(-.10, .60, y));
        t = mix(t, vec3(.125, .132, .14), ss(-.10, -.52, y));
        t = mix(t, vec3(.36, .375, .39), ss(-.72, -.95, y));
        t += pow(max(dot(N, normalize(vec3(-.25, .55, .8))), 0.), mix(36., 80., fl)) * mix(.55, .8, fl);
        t *= mix(.95 + .10 * korn(vec2(p.x*24., p.y*24.)), 1., fl);
        // Hitze: von der Berührstelle aus, am stärksten an der Kante, die gerade zurückweicht
        float o = auf(), G = o * (p.x > an ? n - .5 - an : an + .5), naeh = exp(-max(abs(p.x - an) - G - .9 * ss(.05, .55, k), 0.) * 2.2), hz = ss(0., .1, k) * (1. - ss(.78, 1., k)) * naeh;
        t = mix(t, t * .55 + heiss * .62 + .10, hz * .75);
        lege(c, t, voll);
      }
      // Überschlag an der Berührstelle
      vec2 z = p - vec2(an, seite);
      float b = exp(-dot(z, z) * 7.) * ss(0., .02, k) * (1. - ss(.05, .22, k));
      c.rgb += (heiss * .9 + .4) * b; c.a = max(c.a, b * .8);
      COLOR = vec4(c.rgb, c.a);
    }
