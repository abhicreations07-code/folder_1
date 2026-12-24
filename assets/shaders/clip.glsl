// Built once for each effect: FX is the effect number.
// ProCut clip shader: placement, background, effects, colour, filter.
precision highp float;
varying vec2 vUv;
uniform sampler2D uTex;
uniform sampler2D uBg;
uniform vec2 uOut;      // canvas px
uniform vec2 uSrc;      // source px
uniform float uFlipY;   // 1 for bitmaps
uniform float uPx;      // canvas px per source px
uniform float uAng;     // radians, clockwise
uniform vec2 uOff;      // fraction of the canvas, y up
uniform vec2 uMir;      // 1 or -1
uniform float uBgMode;  // 0 colour, 1 blur
uniform vec3 uBgCol;
uniform float uAlpha;
// 0 bright, contrast, sat, exposure, 4 temp, tint, highlights, shadows, 8 sharpen, vignette, fade, hue,
// 12 brilliance, whites, blacks, clarity, 16 grain, vibrance, then 8 colours x (hue, sat, light) from 18
// 42 dehaze, texture, 44 shadow colour + amount, 46 highlight colour + amount, 48 five points of the curve
uniform float uA[53];
uniform float uF[16];   // filter
uniform float uFi;
#ifndef LUT
#define LUT 0
#endif
#if LUT
uniform sampler2D uSmall; // the same picture, eight times smaller: enough for a glow, and quick on every phone
uniform sampler2D uLut;  // 32 x 32 x 32 colours side by side
vec3 table(vec3 c){ c = clamp(c,0.0,1.0)*31.0; float b = floor(c.b); vec2 p = vec2((c.r+0.5)/1024.0,(c.g+0.5)/32.0);
  return mix(texture2D(uLut,p+vec2(b/32.0,0.0)).rgb, texture2D(uLut,p+vec2(min(b+1.0,31.0)/32.0,0.0)).rgb, c.b-b); }
#endif
uniform float uFxI;
uniform float uT;
const float PI = 3.14159265;

float hash(vec2 p){ vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
  return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y); }
float luma(vec3 c){ return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 back(vec2 uv){
  if (uBgMode < 0.5) return uBgCol;
  vec2 d = vec2(1.0/64.0);
  vec3 c = texture2D(uBg, uv).rgb*2.0 + texture2D(uBg, uv+vec2(d.x,0.)).rgb + texture2D(uBg, uv-vec2(d.x,0.)).rgb
    + texture2D(uBg, uv+vec2(0.,d.y)).rgb + texture2D(uBg, uv-vec2(0.,d.y)).rgb;
  return c/6.0*0.62;
}
#if KEY
uniform vec3 uKeyCol;
uniform vec3 uKey;      // strength, softness, clean the edge colour
float gA = 0.0, gN = 0.0;
vec2 cbcr(vec3 c){ return vec2(dot(c,vec3(-0.1146,-0.3854,0.5)), dot(c,vec3(0.5,-0.4542,-0.0458))); }
float green(vec3 c, vec2 dir, float full){ vec2 v = cbcr(c); return (dot(v,dir) - abs(dot(v,vec2(-dir.y,dir.x)))*0.9)/full; }
vec4 keyed(vec2 q){
  vec2 k = cbcr(uKeyCol); float full = max(length(k),0.02); vec2 dir = k/full; vec2 d = 1.0/uSrc; vec3 c = texture2D(uTex,q).rgb;
  // the colour part of video is coarse: look at the neighbours too, so the edge is smooth
  float g = green(c,dir,full)*4.0;
  g += (green(texture2D(uTex,q+vec2(d.x,0.)).rgb,dir,full)+green(texture2D(uTex,q-vec2(d.x,0.)).rgb,dir,full)+green(texture2D(uTex,q+vec2(0.,d.y)).rgb,dir,full)+green(texture2D(uTex,q-vec2(0.,d.y)).rgb,dir,full))*2.0;
  g += green(texture2D(uTex,q+d*1.5).rgb,dir,full)+green(texture2D(uTex,q-d*1.5).rgb,dir,full)+green(texture2D(uTex,q+vec2(d.x,-d.y)*1.5).rgb,dir,full)+green(texture2D(uTex,q+vec2(-d.x,d.y)*1.5).rgb,dir,full);
  g /= 16.0;
  float lo = mix(0.62,0.04,uKey.x), hi = lo+mix(0.05,0.50,uKey.y);
  float a = 1.0-smoothstep(lo,hi,g);
  // take the reflected key colour out of what stays
  vec2 v = cbcr(c); float s = max(0.0, dot(v,dir)-abs(dot(v,vec2(-dir.y,dir.x)))*0.35)*uKey.z; v = -dir*s; float y0 = dot(c,vec3(0.2126,0.7152,0.0722));
  c += vec3(1.5748*v.y, -0.1873*v.x-0.4681*v.y, 1.8556*v.x);
  return vec4(clamp(c,0.0,1.0), a);
}
#endif
vec3 pic(vec2 q, vec2 uv){
#if KEY
  vec4 k = keyed(q); gA += k.a; gN += 1.0; return LAYER == 1 ? k.rgb : mix(back(uv), k.rgb, k.a);
#else
  return texture2D(uTex, q).rgb;
#endif
}
vec3 src(vec2 uv){
  vec2 p = (uv - 0.5 - uOff) * uOut;
  float c = cos(uAng), s = sin(uAng);
  p = vec2(c*p.x - s*p.y, s*p.x + c*p.y) / uPx;
  vec2 q = p / uSrc * uMir + 0.5;
  vec2 e = (0.5 - abs(q - 0.5)) * uSrc * uPx;   // px inside the edge
  float a = clamp(min(e.x, e.y) + 0.5, 0.0, 1.0);
  if (a >= 1.0) { q.y = mix(q.y, 1.0-q.y, uFlipY); return pic(q, uv); }
  vec3 b = back(uv);
  if (a <= 0.0) return b;
  q = clamp(q, 0.0, 1.0); q.y = mix(q.y, 1.0-q.y, uFlipY);
  return mix(b, pic(q, uv), a);
}
vec2 mirror(vec2 u){ return 1.0 - abs(1.0 - mod(u, 2.0)); }

vec3 blurred(vec2 uv, float r){ // golden spiral
  vec3 s = vec3(0.0); float w = 0.0;
  vec2 k = vec2(uOut.y/uOut.x, 1.0) * (uOut.y > uOut.x ? uOut.x/uOut.y : 1.0);
  float j = hash(uv*uOut)*6.283;
  for (int i=0;i<28;i++){ float f = float(i)+0.5; float rr = sqrt(f/28.0); float t = f*2.39996+j;
    float g = 1.0-0.6*rr; s += src(mirror(uv + vec2(cos(t),sin(t))*rr*r*k))*g; w += g; }
  return s/w;
}

vec3 withFx(vec2 uv){
  float I = uFxI; float asp = uOut.x/uOut.y; vec2 c = uv-0.5;
#if FX == 1
  return blurred(uv, 0.06*I);                                          // blur
#endif
#if FX == 2
  {                                                                     // glitch
    float t = floor(uT*12.0); float on = step(0.45, hash(vec2(t,3.0)));
    float b = floor(uv.y*mix(8.0,26.0,hash(vec2(t,9.0)))); float n = hash(vec2(b,t));
    float dx = (n>0.72 ? (hash(vec2(b,t+5.0))-0.5)*0.22 : 0.0)*I*on; vec2 u = vec2(uv.x+dx, uv.y); float s = 0.014*I*(0.4+on);
    return vec3(src(mirror(u+vec2(s,0.))).r, src(mirror(u)).g, src(mirror(u-vec2(s,0.))).b); }
#endif
#if FX == 3
  {                                                                     // vhs
    float w = noise(vec2(uv.y*40.0, uT*8.0))-0.5; float bar = smoothstep(0.06,0.0,abs(fract(uv.y+uT*0.13)-0.5));
    vec2 u = vec2(uv.x + w*0.006*I + bar*0.03*I*(hash(vec2(floor(uv.y*200.0),floor(uT*30.0)))-0.3), uv.y); float s = 0.005*I;
    vec3 k = vec3(src(mirror(u+vec2(s,0.))).r, src(mirror(u)).g, src(mirror(u-vec2(s*1.6,0.))).b);
    k = mix(k, vec3(luma(k)), 0.25*I); k *= 1.0-0.16*I*(0.5+0.5*sin(uv.y*900.0)); return k + (hash(uv*uOut+uT*60.0)-0.5)*0.12*I + bar*0.10*I; }
#endif
#if FX == 5
  {                                                                     // shake
    float t = uT*9.0; vec2 o = vec2(noise(vec2(t,1.0)),noise(vec2(t,7.0)))-0.5; float r = (noise(vec2(t,13.0))-0.5)*0.08*I;
    vec2 q = vec2(c.x*asp,c.y); q = mat2(cos(r),-sin(r),sin(r),cos(r))*q; q.x /= asp; return src(mirror(q/(1.0+0.10*I)+0.5+o*0.07*I)); }
#endif
#if FX == 6
  { float b = pow(1.0-fract(uT*2.0),3.0); return src(c/(1.0+0.16*I*b)+0.5); }             // beat zoom
#endif
#if FX == 7
  { vec2 d = vec2(0.012*I,0.004*I)*(0.8+0.4*sin(uT*3.0)); return vec3(src(mirror(uv+d)).r, src(uv).g, src(mirror(uv-d)).b); }
#endif
#if FX == 8
  return src(vec2(0.5-abs(c.x), uv.y));                                 // mirror
#endif
#if FX == 9
  { float n = mix(160.0,26.0,I); vec2 g = vec2(n, n/asp); return src((floor(uv*g)+0.5)/g); } // mosaic
#endif
#if FX == 10
  return src(fract(uv*2.0));                                           // four screens
#endif
#if FX == 11
  { vec2 u = vec2(uv.x, uv.y*3.0); return src(vec2(u.x, fract(u.y)/3.0+1.0/3.0)); }       // three screens
#endif
#if FX == 12
  { float a = atan(c.y, c.x*asp)+uT*0.15; float r = length(vec2(c.x*asp,c.y)); float n = 6.283/8.0; a = abs(mod(a,n)-n*0.5);
    vec2 q = vec2(cos(a),sin(a))*r*1.1; q.x /= asp; return src(mirror(q+0.5)); }                      // kaleidoscope
#endif
#if FX == 13
  { return src(mirror(uv+vec2(sin(uv.y*14.0+uT*4.0),cos(uv.x*12.0+uT*3.0))*0.012*I)); } // wave
#endif
#if FX == 14
  { float r = length(c)*1.414; return src(mirror(c*(1.0-0.55*I*(1.0-r*r))+0.5)); }      // lens
#endif
#if FX == 15
  { vec3 b = src(uv); vec3 g = blurred(uv, 0.07); g = max(g-0.35,0.0)*1.6; return 1.0-(1.0-b)*(1.0-g*I); } // glow
#endif
#if FX == 16
  { vec2 d = 1.4/uOut*max(uOut.x,uOut.y)/1000.0*1.4; float x = luma(src(uv+vec2(d.x,0.)))-luma(src(uv-vec2(d.x,0.))); float y = luma(src(uv+vec2(0.,d.y)))-luma(src(uv-vec2(0.,d.y)));
    float e = clamp(length(vec2(x,y))*5.0,0.0,1.0); vec3 n = 0.5+0.5*cos(6.283*(uv.x*0.6+uv.y*0.4+uT*0.25+vec3(0.0,0.33,0.67))); return mix(src(uv), src(uv)*0.12+n*e*1.5, I); } // neon
#endif
#if FX == 17
  { vec3 s = vec3(0.0); float j = hash(uv*uOut); for(int i=0;i<18;i++){ float k=(float(i)+j)/18.0; s+=src(c*(1.0-0.22*I*k*(0.6+0.4*sin(uT*4.0)))+0.5);} return s/18.0; } // zoom blur
#endif
  return src(uv);
}
#if FX > 24
#define CELLS(N,A,B) for(int i=0;i<N;i++){ float z = float(i)+1.0; vec2 g = q*(A+z*B);
#define CELL vec2 id = floor(g); vec2 f = fract(g)-0.5; float h = hash(id+z*31.0), h2 = hash(id+z*57.0), h3 = hash(id+z*11.0); vec2 o = (vec2(h2,h3)-0.5)*0.55; vec2 d = f-o;
vec2 turn(vec2 v, float a){ return vec2(cos(a)*v.x-sin(a)*v.y, sin(a)*v.x+cos(a)*v.y); }
float fbm(vec2 p){ float s = 0.0, a = 0.5; for(int i=0;i<5;i++){ s += a*noise(p); p = turn(p*2.03,0.5)+7.1; a *= 0.5; } return s; }
vec3 scr(vec3 k, vec3 l){ return 1.0-(1.0-k)*(1.0-clamp(l,0.0,1.0)); }
#endif
vec3 overFx(vec2 uv, vec3 k){
  float I = uFxI; float asp = uOut.x/uOut.y;
#if FX == 4
  { float g = hash(floor(uv*uOut/max(uOut.y/900.0,1.0))+floor(uT*24.0)*17.0)-0.5; return k+g*0.28*I*(1.0-0.5*luma(k)); } // grain
#endif
#if FX == 18
  { float g = hash(floor(uv*uOut/max(uOut.y/700.0,1.0))+floor(uT*18.0)*17.0)-0.5; float t = floor(uT*12.0);        // old film
    float sc = smoothstep(0.0016,0.0,abs(uv.x-hash(vec2(t,2.0))))*step(0.5,hash(vec2(t,4.0))); float f = 0.93+0.12*hash(vec2(t,8.0));
    vec3 s = luma(k)*vec3(1.12,0.96,0.74); k = mix(k,s,0.85*I)*mix(1.0,f,I)+g*0.18*I+sc*0.35*I; return k*(1.0-0.55*I*smoothstep(0.35,0.85,length(uv-0.5))); }
#endif
#if FX == 19
  { float a = noise(vec2(uT*0.6,1.0)), b = noise(vec2(uT*0.5,5.0)); vec2 p = vec2(a*1.6-0.3,b*0.8+0.1);           // light leak
    float d = length((uv-p)*vec2(asp,1.0)); vec3 l = vec3(1.0,0.42,0.12)*exp(-d*d*4.0)+vec3(1.0,0.15,0.35)*exp(-pow(length((uv-vec2(1.0-p.x,1.0-p.y))*vec2(asp,1.0)),2.0)*5.0)*0.7; return 1.0-(1.0-k)*(1.0-clamp(l*I*0.9,0.0,1.0)); }
#endif
#if FX == 20
  { return k + pow(1.0-fract(uT*2.0),4.0)*0.75*I; }                    // strobe
#endif
#if FX == 21
  { vec3 s = vec3(0.0);                                                // snow
    for(int i=0;i<5;i++){ float z = float(i)+1.0; vec2 g = vec2(uv.x*asp,uv.y)*(4.0+z*3.0); g.y += uT*(1.6+z*0.35); g.x += sin(uT*0.7+z)*0.5; vec2 id = floor(g); vec2 f = fract(g)-0.5;
      float h = hash(id+z*31.0); vec2 o = (vec2(h,hash(id+z*57.0))-0.5)*0.7; float r = 0.05+0.09*hash(id+z*11.0); s += smoothstep(r,r*0.25,length(f-o))*step(0.45,h)*(1.0-z*0.12); } return k+s*0.9*I; }
#endif
#if FX == 22
  { vec3 s = vec3(0.0);                                                // bokeh
    for(int i=0;i<3;i++){ float z = float(i)+1.0; vec2 g = vec2(uv.x*asp,uv.y)*(1.8+z*1.1); g.y -= uT*(0.10+z*0.04); vec2 id = floor(g); vec2 f = fract(g)-0.5; float h = hash(id+z*31.0);
      vec2 o = (vec2(h,hash(id+z*57.0))-0.5)*0.4; float r = 0.10+0.16*hash(id+z*11.0); float d = length(f-o); float m = smoothstep(r,r-0.03,d)*(0.35+0.65*smoothstep(r*0.6,r,d));
      s += m*step(0.4,h)*mix(vec3(1.0,0.72,0.35),vec3(1.0,0.45,0.6),hash(id+3.0))*(0.6+0.4*sin(uT*2.0+h*20.0)); } return 1.0-(1.0-k)*(1.0-clamp(s*0.6*I,0.0,1.0)); }
#endif
#if FX == 23
  { vec2 q = vec2(uv.x*asp,uv.y); float s = 0.0;                      // rain
    for(int i=0;i<3;i++){ float z = float(i)+1.0; vec2 g = (q+vec2(q.y*0.12,0.0))*vec2(34.0+z*16.0,1.6+z*0.5); float col = floor(g.x); g.y += uT*(5.0+z)+hash(vec2(col,z))*9.0; float h = hash(vec2(col,floor(g.y))+z*9.0);
      s += smoothstep(0.35,0.0,abs(fract(g.x)-0.5))*smoothstep(0.0,0.5,fract(g.y))*smoothstep(1.0,0.75,fract(g.y))*step(0.62,h)*0.42; } return k*(1.0-0.15*I)+s*I*vec3(0.75,0.85,1.0); }
#endif
#if FX == 24
  { float b = 0.105*I; return (uv.y<b||uv.y>1.0-b) ? vec3(0.0) : k; }  // cinema bars
#endif
#if FX == 25
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 c = k; CELLS(3,2.2,1.1) g.y -= uT*(0.55+z*0.16); g.x += sin(uT*0.9+z*2.0+g.y)*0.16; CELL float r = 0.13+0.12*h3; vec2 p = turn(d,sin(uT+h*9.0)*0.35)/r; p.y += 0.12; float y = p.y-0.62*sqrt(abs(p.x)); float m = smoothstep(1.0,0.90,sqrt(p.x*p.x+y*y))*step(0.52,h);
    vec3 col = mix(vec3(1.0,0.12,0.30),vec3(1.0,0.45,0.62),h2)*(0.80+0.5*smoothstep(0.9,0.0,length(p-vec2(-0.35,0.4)))); c = mix(c,col,m*I*(1.0-z*0.13)); } return c; }
#endif
#if FX == 26
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 c = k; CELLS(4,3.0,1.6) g.y += uT*(1.3+z*0.35); g.x += sin(uT*1.3+z*3.0+floor(g.y))*0.22; CELL float w = uT*(3.0+h2*5.0)+h*20.0; vec2 p = turn(d,w*0.45); p.y /= 0.25+0.75*abs(cos(w)); float m = step(abs(p.x),0.075)*step(abs(p.y),0.125)*step(0.42,h);
    vec3 col = 0.55+0.45*cos(6.283*(h3+vec3(0.0,0.33,0.67))); col = mix(col,vec3(1.0,0.82,0.25),step(0.7,h2)); c = mix(c,col*(0.65+0.45*abs(cos(w))),m*I); } return c; }
#endif
#if FX == 27
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); CELLS(3,2.6,1.7) g += z*3.7; CELL float tw = pow(max(0.0,sin(uT*(1.5+h2*2.5)+h*40.0)),6.0)*step(0.45,h); float r = length(d); float st = exp(-abs(d.x)*70.0)*exp(-abs(d.y)*9.0)+exp(-abs(d.y)*70.0)*exp(-abs(d.x)*9.0); s += (st*1.3+exp(-r*r*900.0)*1.6+exp(-r*18.0)*0.35)*tw*smoothstep(0.5,0.25,max(abs(f.x),abs(f.y)))*mix(vec3(1.0,0.92,0.70),vec3(0.85,0.93,1.0),h3); } return scr(k,s*I*1.2); }
#endif
#if FX == 28
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); for(int i=0;i<5;i++){ float z = float(i); float T = uT*0.62+z*0.37; float n = floor(T), a = fract(T); vec2 c = vec2(0.15+0.7*hash(vec2(n,z)), 0.58+0.32*hash(vec2(z,n+4.0))); vec2 p = (uv-c)*vec2(asp,1.0);
      vec3 col = 0.6+0.4*cos(6.283*(hash(vec2(n+7.0,z))+vec3(0.0,0.33,0.67))); float e = 1.0-pow(1.0-a,3.0);
      for(int j=0;j<26;j++){ float an = float(j)*0.24166+hash(vec2(n,float(j)))*0.18; float R = e*0.24*(0.72+0.28*hash(vec2(float(j),n+z))); vec2 q = p-vec2(cos(an),sin(an))*R+vec2(0.0,a*a*0.10); float l = length(q); s += col*(0.0000105/(l*l+0.0000075)+0.0007/(l+0.004))*pow(1.0-a,1.4)*(0.75+0.25*sin(uT*40.0+float(j)))*0.62; }
      s += col*exp(-dot(p,p)*260.0)*exp(-a*16.0)*1.5; } return scr(k*(1.0-0.30*I),s*I); }
#endif
#if FX == 29
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); CELLS(5,3.5,2.4) g.y -= uT*(0.16+z*0.05); g.x += sin(uT*0.4+z*2.0+g.y*0.7)*0.35; CELL float r = 0.016+0.055*h3*h3; float tw = 0.45+0.55*sin(uT*(2.0+h2*4.0)+h*30.0); float l = length(d); s += (smoothstep(r,r*0.2,l)+exp(-l*26.0)*0.35)*step(0.35,h)*tw*mix(vec3(1.0,0.72,0.25),vec3(1.0,0.90,0.62),h2); }
    s += vec3(1.0,0.62,0.2)*0.12*fbm(q*1.6+vec2(uT*0.05,-uT*0.07)); return scr(k,s*I); }
#endif
#if FX == 30
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 c = k; CELLS(4,2.6,1.3) g.y += uT*(0.55+z*0.16); g.x += sin(uT*0.7+z*2.0+g.y*0.8)*0.45+uT*0.14; CELL float w = uT*(0.9+h2)+h*20.0; vec2 p = turn(d,w); p.x /= 0.45+0.55*abs(sin(w*0.8)); p /= 0.15+0.06*h3; p.x += 0.25*p.y*p.y; float m = smoothstep(1.0,0.86,length(vec2(p.x*1.75,p.y)))*step(0.40,h);
    vec3 col = mix(vec3(0.96,0.28,0.42),vec3(1.0,0.72,0.78),clamp(p.y*0.5+0.5,0.0,1.0))*(0.78+0.3*abs(sin(w*0.8))); c = mix(c,col,m*I); } return c; }
#endif
#if FX == 31
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 c = k; CELLS(3,1.9,1.2) g.y -= uT*(0.35+z*0.12); g.x += sin(uT*0.8+z*2.0+g.y)*0.12; CELL float r = 0.10+0.16*h3; float l = length(d)/r; float m = step(0.42,h)*smoothstep(1.0,0.965,l); vec3 rim = 0.65+0.35*cos(6.283*(atan(d.y,d.x)*0.16+uT*0.1+h+vec3(0.0,0.33,0.67)));
    float hi = smoothstep(0.22,0.05,length(d/r-vec2(-0.42,0.45)))+0.5*smoothstep(0.12,0.02,length(d/r-vec2(0.45,-0.45))); c = scr(c,(rim*pow(l,6.0)*0.75+rim*0.07+hi)*m*I); } return c; }
#endif
#if FX == 32
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); CELLS(5,3.0,2.2) g.y -= uT*(0.85+z*0.22); g.x += (noise(vec2(uT*0.8+z*5.0,g.y*0.6))-0.5)*1.5; CELL float r = 0.018+0.05*h3*h3; float l = length(d*vec2(1.0,0.75)); float fl = 0.5+0.5*noise(vec2(uT*9.0,h*70.0)); s += (smoothstep(r,0.0,l)*1.5+exp(-l*24.0)*0.42)*step(0.45,h)*fl*mix(vec3(1.0,0.25,0.03),vec3(1.0,0.66,0.18),h2); }
    s += vec3(1.0,0.28,0.05)*0.35*pow(1.0-uv.y,2.5)*(0.7+0.5*noise(vec2(uT*2.0,uv.x*3.0))); return scr(k,s*I); }
#endif
#if FX == 33
  vec2 q = vec2(uv.x*asp,uv.y);
  { float T = uT*0.55; float n = floor(T), a = fract(T); float x = 0.2+0.6*hash(vec2(n,2.0)); float s = 0.0; float on = step(a,0.30)*(0.45+0.55*step(0.35,hash(vec2(floor(uT*26.0),n))))*(1.0-a/0.34);
      for(int j=0;j<3;j++){ float jj = float(j); float off = (fbm(vec2(uv.y*4.0+jj*9.0,n*3.0+jj))-0.48)*0.55+(noise(vec2(uv.y*26.0,n+jj*4.0))-0.5)*0.045+jj*0.13*(1.0-uv.y)*(hash(vec2(n,jj))-0.5)*3.0; float l = abs((uv.x-x-off)*asp); float len = j==0?1.0:smoothstep(0.25,0.55,uv.y); s += (0.0016/(l+0.0012)+0.012/(l+0.05))*len*(j==0?1.0:0.45); }
      return scr(k*(1.0-0.38*I),(s*vec3(0.72,0.80,1.0)+vec3(0.35,0.42,0.62)*0.55)*on*I*1.1); }
#endif
#if FX == 34
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec2 p = q*1.7; float n = fbm(p+vec2(uT*0.12,uT*0.02)+fbm(p*1.4-uT*0.07)*1.1); float m = smoothstep(0.30,0.82,n)*(0.45+0.65*smoothstep(1.0,0.0,uv.y)); return mix(k,vec3(0.90,0.93,0.97),clamp(m*I*0.95,0.0,0.92)); }
#endif
#if FX == 35
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec2 p = abs((uv-0.5)*vec2(asp,1.0)); vec2 b = vec2(0.5*asp,0.5)-0.055*min(asp,1.0); float r = 0.05*min(asp,1.0); vec2 e = p-b+r; float l = abs(length(max(e,0.0))+min(max(e.x,e.y),0.0)-r); float an = atan(uv.y-0.5,uv.x-0.5)/6.283; vec3 col = 0.5+0.5*cos(6.283*(an*1.0-uT*0.35+vec3(0.0,0.33,0.67)));
    float run = 0.65+0.6*pow(0.5+0.5*sin(6.283*(an*2.0-uT*0.8)),6.0); return scr(k,(col*(0.0040/(l+0.0016)+0.010/(l+0.03))+smoothstep(0.0030,0.0,l)*0.8)*run*I); }
#endif
#if FX == 36
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); CELLS(6,2.6,2.6) g += vec2(uT*(0.10+z*0.02),uT*0.06*sin(z*2.0))+vec2(noise(vec2(uT*0.25,z*7.0)),noise(vec2(z*3.0,uT*0.22)))*0.8; CELL float r = 0.012+0.10*h3*h3*h3; float l = length(d); s += smoothstep(r,r*0.35,l)*step(0.40,h)*(0.30+0.45*sin(uT*0.8+h*40.0)*0.5+0.2)*mix(0.85,0.30,smoothstep(0.02,0.10,r)); }
    float beam = pow(max(0.0,1.0-abs((q.x*0.75+uv.y)-0.95)*1.3),3.0); return scr(k,(s*vec3(1.0,0.95,0.86)*(0.65+beam)+beam*vec3(1.0,0.9,0.7)*0.16)*I*1.15); }
#endif
#if FX == 37
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec2 p = vec2(q.x*2.2,uv.y*1.5-uT*0.32); float w = fbm(p*0.9+vec2(0.0,-uT*0.12)); float n = fbm(p+vec2(w*1.5,w*0.7)); float side = smoothstep(0.62,0.12,abs(uv.x-0.5+(w-0.5)*0.35)); float m = smoothstep(0.34,0.80,n)*side*smoothstep(1.05,0.15,uv.y)*1.35+smoothstep(0.35,0.8,n)*pow(1.0-uv.y,3.0)*0.9; return mix(k,mix(vec3(0.50,0.53,0.58),vec3(0.94,0.95,0.97),n*1.25),clamp(m*I,0.0,0.94)); }
#endif
#if FX == 38
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); CELLS(4,4.0,3.2) g += z*5.3; CELL float tw = 0.35+0.65*pow(0.5+0.5*sin(uT*(1.0+h2*3.0)+h*50.0),3.0); float l = length(d); float b = h3*h3; s += (exp(-l*l*(2600.0-1900.0*b))*1.3+b*(exp(-abs(d.x)*110.0-abs(d.y)*13.0)+exp(-abs(d.y)*110.0-abs(d.x)*13.0)))*tw*step(0.38,h)*mix(vec3(0.78,0.86,1.0),vec3(1.0,0.90,0.75),h2); } return scr(k*(1.0-0.22*I),s*I); }
#endif
#if FX == 39
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec2 p = q*1.5; float a = fbm(p+vec2(uT*0.10,-uT*0.13)); float b = fbm(p*1.3+vec2(-uT*0.12,uT*0.05)+a*1.6); vec3 col = mix(vec3(0.98,0.16,0.55),vec3(0.15,0.55,1.0),smoothstep(0.3,0.7,b)); col = mix(col,vec3(1.0,0.72,0.18),smoothstep(0.55,0.8,a)*0.8); float e = smoothstep(0.20,0.62,length((uv-0.5)*vec2(1.0,0.95))); return scr(k,col*smoothstep(0.30,0.78,b)*(0.30+0.95*e)*I); }
#endif
#if FX == 40
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec2 p = (uv-vec2(0.18,1.12))*vec2(asp,1.0); float an = atan(p.x,-p.y); float r = noise(vec2(an*9.0+uT*0.12,1.0))*0.6+noise(vec2(an*23.0-uT*0.17,5.0))*0.4; float m = smoothstep(0.42,0.95,r)*exp(-length(p)*0.75)*1.6; return scr(k,(m*vec3(1.0,0.86,0.58)+exp(-dot(p,p)*3.0)*vec3(1.0,0.72,0.38)*0.55)*I); }
#endif
#if FX == 41
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 s = vec3(0.0); vec2 p = (uv-0.5)*vec2(asp,1.0); float an = atan(p.y,p.x), l = length(p); for(int i=0;i<3;i++){ float z = float(i)+1.0; float N = 46.0+z*30.0; float id = floor(an/6.283*N); float h = hash(vec2(id,z*7.0)); float a = fract(h*9.0+uT*(0.35+0.5*hash(vec2(id,z)))); float R = a*a*1.1; float w = abs(fract(an/6.283*N)-0.5)/N*6.283*l; s += step(0.45,h)*smoothstep(0.0022+0.002*a,0.0,w)*smoothstep(R*0.22+0.01,0.0,abs(l-R))*a*1.8*mix(vec3(0.7,0.82,1.0),vec3(1.0),h); } return scr(k,s*I); }
#endif
#if FX == 42
  vec2 q = vec2(uv.x*asp,uv.y);
  { vec3 c = k; CELLS(3,2.3,1.2) g.y += uT*(0.55+z*0.14); g.x += sin(uT*0.6+z*2.0+g.y*0.7)*0.30; CELL float R = 0.15+0.08*h3; vec2 p = turn(d,uT*(0.5+h2)+h*20.0)/R; float l = length(p), an = atan(p.y,p.x); float e = 0.86+0.13*sin(an*13.0); float m = smoothstep(e,e-0.06,l)*step(0.46,h); float ring = 0.62+0.38*abs(sin(an*6.5+floor(l*4.0)*1.6))*(0.6+0.4*fract(l*4.0));
    c = mix(c,mix(vec3(1.0,0.42,0.04),vec3(1.0,0.76,0.10),step(0.5,h2))*ring*(1.05-0.35*smoothstep(0.35,0.0,l)),m*I); } return c; }
#endif
  return k;
}
vec3 satc(vec3 c, float s){ return mix(vec3(luma(c)), c, s); }
vec3 hueRot(vec3 c, float a){ vec3 k = vec3(0.57735); return c*cos(a)+cross(k,c)*sin(a)+k*dot(k,c)*(1.0-cos(a)); }
#if HSL
vec3 oneHsl(vec3 k, float h, float s, float centre, float wide, float dh, float ds, float dl){
  float d = abs(h-centre); d = min(d, 360.0-d); float w = (1.0-smoothstep(wide*0.45, wide, d))*smoothstep(0.03, 0.22, s);
  if (w < 0.001) return vec3(0.0);
  vec3 q = hueRot(k, -dh*0.6); float l = luma(k); q += l-luma(q);
  q = satc(q, 1.0+(ds > 0.0 ? ds*1.2 : ds)); q *= 1.0+dl*0.75;
  return (q-k)*w;
}
vec3 hsl(vec3 k){
  float mx = max(k.r,max(k.g,k.b)), mn = min(k.r,min(k.g,k.b)), c = mx-mn; if (c < 0.004) return k;
  float h = mx == k.r ? mod((k.g-k.b)/c, 6.0) : (mx == k.g ? (k.b-k.r)/c+2.0 : (k.r-k.g)/c+4.0); h *= 60.0; float s = c/mx;
  vec3 o = k;
  o += oneHsl(k,h,s,0.0,30.0,uA[18],uA[19],uA[20]); o += oneHsl(k,h,s,30.0,30.0,uA[21],uA[22],uA[23]);
  o += oneHsl(k,h,s,58.0,32.0,uA[24],uA[25],uA[26]); o += oneHsl(k,h,s,115.0,55.0,uA[27],uA[28],uA[29]);
  o += oneHsl(k,h,s,180.0,35.0,uA[30],uA[31],uA[32]); o += oneHsl(k,h,s,222.0,38.0,uA[33],uA[34],uA[35]);
  o += oneHsl(k,h,s,272.0,32.0,uA[36],uA[37],uA[38]); o += oneHsl(k,h,s,318.0,36.0,uA[39],uA[40],uA[41]);
  return clamp(o,0.0,1.0);
}
#endif
vec3 hueCol(float h){ vec3 c = clamp(abs(mod(h*6.0+vec3(0.0,4.0,2.0),6.0)-3.0)-1.0,0.0,1.0); return c-luma(c); }
vec3 hat(vec3 x, float c){ vec3 t = clamp(1.0-abs(x-c)*4.0,0.0,1.0); return t*t*(3.0-2.0*t); }
vec3 adjust(vec3 k){
#if HSL
  k = hsl(k);
#endif
  k *= exp2(uA[3]*1.1);
  k += uA[0]*0.35;
  k += vec3(0.13,0.02,-0.13)*uA[4] + vec3(0.06,-0.08,0.06)*uA[5];
  float l = clamp(luma(k),0.0,1.0);
  k += uA[6]*0.35*smoothstep(0.45,1.0,l)*(uA[6]>0.0?1.0-l*0.55:1.0) + uA[7]*0.35*(1.0-smoothstep(0.0,0.55,l))*(uA[7]<0.0?1.0:0.35+l);
  l = clamp(luma(k),0.0,1.0);
  k += uA[12]*0.42*(1.0-l)*smoothstep(0.0,0.35,l)*(1.0-smoothstep(0.55,1.0,l));
  k += uA[13]*0.22*l*l*l + uA[14]*0.20*(1.0-l)*(1.0-l)*(1.0-l);
  k = (k-0.5)*(1.0+(uA[1]>0.0?uA[1]*0.9:uA[1]*0.7))+0.5;
  k = satc(k, 1.0+(uA[2]>0.0?uA[2]*1.2:uA[2]));
  if (abs(uA[17])>0.001) { float v = max(k.r,max(k.g,k.b))-min(k.r,min(k.g,k.b)); k = satc(k, 1.0+uA[17]*(uA[17]>0.0?1.3:0.9)*(1.0-smoothstep(0.1,0.7,v))); }
  if (abs(uA[11])>0.001) k = hueRot(k, uA[11]*PI);
  k = clamp(k,0.0,1.0);
  k += (hat(k,0.0)*uA[48]+hat(k,0.25)*uA[49]+hat(k,0.5)*uA[50]+hat(k,0.75)*uA[51]+hat(k,1.0)*uA[52])*0.25;
  l = clamp(luma(k),0.0,1.0);
  k += hueCol(uA[44])*uA[45]*0.30*(1.0-l)*(1.0-l) + hueCol(uA[46])*uA[47]*0.26*l*l;
  k = mix(k, k*0.72+0.17, uA[10]);
  return clamp(k,0.0,1.0);
}
#if LUT
float skinOf(vec3 c){ float a = max(c.r,max(c.g,c.b)), b = min(c.r,min(c.g,c.b)), d = a-b; if (d < 0.0001) return 0.0;
  float h = a == c.r ? (c.g-c.b)/d : (a == c.g ? (c.b-c.r)/d+2.0 : (c.r-c.g)/d+4.0); h *= 60.0; float s = d/max(a,0.001);
  return smoothstep(-6.0,8.0,h)*(1.0-smoothstep(33.0,44.0,h))*smoothstep(0.10,0.22,s)*(1.0-smoothstep(0.66,0.84,s))*smoothstep(0.10,0.22,a); }
// soft skin (uF[0]), clear detail (uF[2]) and a glow of the light (uF[1]), before the colours
vec3 beauty(vec3 k, vec2 uv){
  float u = min(uOut.x,uOut.y)/1080.0; float y = luma(k), s = 0.0, w = 0.0;
  if (uF[0]+uF[2] > 0.001) {
    for (int i=0;i<6;i++){ float f = (float(i)+0.5)/6.0, a = float(i)*2.39996; float v = luma(src(uv+vec2(cos(a),sin(a))*sqrt(f)*7.0*u/uOut)); float g = exp(-abs(v-y)*9.0); s += v*g; w += g; }
    float d = y-(s+y)/(w+1.0); float sk = skinOf(k); k += clamp(d,-0.10,0.10)*(uF[2]*1.6*(1.0-sk)-min(1.0,uF[0]*4.0)*0.85*sk); }
  if (uF[1] > 0.001) { vec3 g = vec3(0.0); for (int i=0;i<12;i++){ float f = (float(i)+0.5)/12.0, a = float(i)*2.39996; g += max(texture2D(uSmall,uv+vec2(cos(a),sin(a))*sqrt(f)*46.0*u/uOut).rgb-0.30,0.0)*(1.2-f); } k = 1.0-(1.0-clamp(k,0.0,1.0))*(1.0-g/8.4*uF[1]*0.55); }
  return clamp(k,0.0,1.0);
}
#endif
vec3 filt(vec3 k, vec2 uv){
  vec3 o = k;
#if LUT
  k = table(k);
  k *= 1.0-uF[13]*0.9*smoothstep(0.30,0.82,length(uv-0.5));
  k += (hash(floor(uv*uOut/max(min(uOut.x,uOut.y)/900.0,1.0))+floor(uT*24.0)*17.0)-0.5)*0.30*uF[14];
  return mix(o, clamp(k,0.0,1.0), uFi);
#endif
  k += vec3(0.13,0.02,-0.13)*uF[3] + vec3(0.06,-0.08,0.06)*uF[4] + uF[2];
  k = pow(clamp(k,0.0,1.0), vec3(uF[6]));
  k = (k-0.5)*uF[1]+0.5;
  k = satc(k, uF[0]);
  float l = clamp(luma(k),0.0,1.0);
  k += vec3(uF[7],uF[8],uF[9])*(1.0-l)*(1.0-l) + vec3(uF[10],uF[11],uF[12])*l*l;
  k = k*(1.0-uF[5])+uF[5]*0.55;
  k *= 1.0-uF[13]*smoothstep(0.35,0.85,length(uv-0.5));
  k += (hash(uv*uOut+uT*31.0)-0.5)*uF[14];
  return mix(o, clamp(k,0.0,1.0), uFi);
}
void main(){
  vec3 k = withFx(vUv);
  
#if FX == 0
  if (uA[8] > 0.001) { vec2 d = 1.0/uOut*max(1.0, max(uOut.x,uOut.y)/1600.0);
    vec3 b = (src(vUv+vec2(d.x,0.))+src(vUv-vec2(d.x,0.))+src(vUv+vec2(0.,d.y))+src(vUv-vec2(0.,d.y)))*0.25; k = clamp(k+(k-b)*uA[8]*2.2,0.0,1.0); }
  if (abs(uA[43]) > 0.001) { vec2 d = vec2(min(uOut.x,uOut.y)*0.0042)/uOut;
    float b = luma(src(vUv+d))+luma(src(vUv-d))+luma(src(vUv+vec2(d.x,-d.y)))+luma(src(vUv+vec2(-d.x,d.y))); k = clamp(k+(luma(k)-b*0.25)*uA[43]*1.5,0.0,1.0); }
  if (abs(uA[15])+abs(uA[42]) > 0.001) { vec3 b = vec3(0.0); float r = min(uOut.x,uOut.y)*0.022; float dark = 0.0;
    for (int i=0;i<12;i++){ float a = float(i)*2.39996; vec3 c = src(vUv+vec2(cos(a),sin(a))*r*sqrt((float(i)+0.5)/12.0)/uOut); b += c; dark += min(c.r,min(c.g,c.b)); }
    float m = luma(k); m = 1.0-abs(m*2.0-1.0)*0.6; k = clamp(k+(luma(k)-luma(b/12.0))*uA[15]*1.1*m,0.0,1.0);
    float hz = clamp(dark/12.0,0.0,1.0)*uA[42]*0.62; k = uA[42] > 0.0 ? clamp((k-hz)/(1.0-hz),0.0,1.0) : mix(k,vec3(0.88),-uA[42]*0.42); }
#endif
#if LUT && FX == 0
  if (uFi > 0.001) k = mix(k, beauty(k, vUv), uFi);
#endif
  k = adjust(k);
  if (uFi > 0.001) k = filt(k, vUv);
  k = overFx(vUv, k);
  k *= 1.0-uA[9]*0.9*smoothstep(0.30,0.82,length(vUv-0.5));
  if (uA[16] > 0.001) k += (hash(floor(vUv*uOut/max(min(uOut.x,uOut.y)/900.0,1.0))+floor(uT*24.0)*17.0)-0.5)*0.30*uA[16];
#if KEY && LAYER
  gl_FragColor = vec4(clamp(k,0.0,1.0), gN > 0.0 ? gA/gN : 1.0);
#else
  gl_FragColor = vec4(clamp(k,0.0,1.0)*uAlpha, 1.0);
#endif
}
