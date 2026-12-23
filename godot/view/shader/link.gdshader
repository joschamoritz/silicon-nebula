shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float len;
uniform float push;
uniform float power;
uniform float t;
uniform vec3 tone;
varying vec2 at_p;
void vertex() { at_p = vec2(UV.x * len, (.5 - UV.y) * 2.6); }
// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float w = clamp((x - a) / (b - a), 0., 1.); return w * w * (3. - 2. * w); }
void fragment(){ vec2 p = at_p;
      float s = p.x/len, sum = 0., haze = 0.;
      for (int i = 0; i < 6; i++) {
        float a = (float(i) - 2.5)/2.5;
        float join = a*.40*sin(3.14159*clamp(s, 0., 1.)) + a*.10;
        float part = a*(.26 + .95*s*s*s) + sign(a)*.16*s*s;
        float y = mix(join, part, push), slope = mix(a*.40*3.14159*cos(3.14159*s), a*2.85*s*s + sign(a)*.32*s, push)/len;
        float d = abs(p.y - y)/sqrt(1. + slope*slope);
        float glim = .5 + .5*sin(s*7. + float(i)*2.1 + t*mix(1.5, -1.5, push)), wave = .45 + .55*glim*glim;
        sum += (1. - ss(.008, .034, d))*wave; haze += exp(-d*d*90.)*wave;
      }
      float ends = ss(.46, .80, p.x)*mix(1. - ss(len - .62, len - .44, p.x), 1. - ss(len - .75, len - .05, p.x), push);
      COLOR = vec4(mix(tone, vec3(1.), .22)*(sum*.62 + haze*.13)*ends*power, 1.);
    }
