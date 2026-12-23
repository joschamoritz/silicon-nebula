shader_type canvas_item;
render_mode unshaded;
uniform float run;
uniform vec3 disc;
uniform vec3 wave;
uniform vec2 eye;
uniform float tall;
varying vec2 vP;
varying vec2 vD;
varying vec2 vC;
varying vec4 vE;
void vertex() {
  float k = floor(COLOR.r + .5), e = floor(COLOR.g + .5);
  vD = k < .5 ? vec2(-1., 0.) : k < 1.5 ? vec2(1., 0.) : k < 2.5 ? vec2(0., -1.) : vec2(0., 1.);
  vE = vec4(floor(e / 125.), mod(floor(e / 25.), 5.), mod(floor(e / 5.), 5.), mod(e, 5.));
  vP = VERTEX; vC = VERTEX - UV + .5;
}
// smoothstep mit vertauschten Rändern ist nicht auf jeder Grafikkarte festgelegt
float ss(float a, float b, float x) { float w = clamp((x - a) / (b - a), 0., 1.); return w * w * (3. - 2. * w); }
float is(float e, float k){ return step(abs(e - k), .1); }
    void fragment(){
      vec2 q = vP - vC + .5;                                                 // 0 bis 1 im Feld, y nach unten
      vec4 e = vec4(q.x, 1.-q.x, q.y, 1.-q.y);                               // Abstand zu den vier Rändern
      vec4 ends = vec4(abs(vD.x), abs(vD.x), abs(vD.y), abs(vD.y));          // Ränder quer zur Laufrichtung: dort sitzen Walzen
      float d = 9., up = 0., shade = 1., roll = 9., seam = 9.;
      for(int i=0;i<4;i++){
        float k = i==0?vE.x:i==1?vE.y:i==2?vE.z:vE.w, a = i==0?e.x:i==1?e.y:i==2?e.z:e.w, n = i==0?ends.x:i==1?ends.y:i==2?ends.z:ends.w;
        float open = is(k,1.) + is(k,2.), at = a - .03 - .11*is(k,2.);       // vor dem Abgrund bleibt die Goldkante frei
        if(open > .5){ if(at < d){ d = at; up = i==0||i==2 ? 1. : 0.; } if(n > .5) roll = min(roll, at - .075); }
        if(is(k,3.) > .5) shade *= 1. - (i==0||i==2 ? .62 : .30)*ss(i==0||i==2 ? .34 : .14, 0., a);
        if(is(k,4.) > .5) seam = min(seam, a);
      }
      if(d < 0.) discard;
      float along = dot(vP, vD), side = abs(vD.x) > .5 ? q.y : q.x, v = abs(side - .5)*2.;
      float u = (along + .26*v)*2. - run, link = mod(floor(u), 120.), f = fract(u);
      // Glied: hinten dunkle Fuge, nach vorn ansteigend, helle Vorderkante
      float body = ss(.05,.10,f)*ss(1.,.965,f), front = ss(.80,.86,f)*ss(.985,.94,f);
      vec3 c = mix(vec3(.018,.020,.023), mix(vec3(.085,.092,.100), vec3(.215,.228,.240), f*f), body);
      c += vec3(.20,.212,.222)*front*(1.-.35*v);
      c *= 1. - .72*ss(.93,.985,v);                                  // Fuge zwischen den Spuren
      float r = length(vP - disc.xy), press = disc.z*ss(.95,.35,r);
      // Bit: Kontakt in der Gliedmitte. Jedes dritte Glied leuchtet, in allen Spuren gleichauf: so wandern ruhige Reihen statt Geflimmer
      float on = step(mod(link, 3.), .5), bit = ss(.13,.10,abs(side-.5))*ss(.24,.30,f)*ss(.70,.64,f);
      vec2 away = vP - wave.xy; float ring = wave.z > 0. ? ss(.9,0.,abs(length(away) - (1.-wave.z)*4.5))*wave.z*step(-.6, dot(away, vD)) : 0.;
      float wake = disc.z*ss(2.6,.4,r);
      vec3 lamp = mix(vec3(.105,.105,.105), vec3(.74,.735,.71), on);
      c = mix(c, lamp*(.62 + .38*on), bit) + vec3(1.,.93,.78)*(bit*(wake*.5 + ring*.9) + ring*front*.35);
      // Unter der Scheibe geben die Glieder nach
      c *= 1. - .45*press; c += vec3(.20,.21,.22)*disc.z*ss(.12,0.,abs(r-.74))*body;
      // Naht zu einem Band anderer Richtung und Umlenkwalzen an den Enden
      if(seam < .085){ float z = seam/.085; c = mix(vec3(.015), vec3(.30,.315,.33), ss(.25,.55,z)*ss(1.,.8,z)); }
      if(roll < .15){ float z = clamp(roll/.15, 0., 1.), g = sin(z*3.14159); float notch = ss(.10,.16,abs(fract(side*4.)-.5)); c = mix(vec3(.02), vec3(.30,.315,.33), g*g)*mix(.55,1.,notch); }
      // Rinne: Stahlschiene mit Licht von links oben
      if(d < .075){ float z = d/.075; c = mix(vec3(.02), mix(vec3(.40,.42,.435), vec3(.80,.82,.835), up), ss(0.,.22,z)*ss(1.,.72,z)); }
      c *= shade; vec2 w = (vP*vec2(1.,-1.) - eye)/vec2(4.70, tall); c *= 1. - .30*ss(.6,1.4,length(w));
      COLOR = vec4(c, 1.);
    }
