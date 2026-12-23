shader_type canvas_item;
render_mode unshaded, blend_add;
uniform vec3 color;
uniform float t;
uniform float two;
uniform float hit;

// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float k = clamp((x - a) / (b - a), 0., 1.); return k * k * (3. - 2. * k); }
float bar(float y, float w){ return ss(w+.018, w-.006, abs(y)); }
    void fragment(){ float y = (UV.y-.5)*1.4;
      float core = two > .5 ? bar(y-.15,.022)+bar(y+.15,.022) : bar(y,.034);
      float soft = two > .5 ? exp(-abs(abs(y)-.15)*11.) : exp(-abs(y)*8.);
      float veil = two > .5 ? .16*bar(y,.15) : 0.;
      vec3 c = color*(core + soft*.5 + veil) + vec3(1.)*core*.55;
      COLOR = vec4(c*ss(.7,.45,abs(y))*(.92+.08*sin(t*5.)+hit), 1.); }
