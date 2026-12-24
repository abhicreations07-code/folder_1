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
uniform float uA[42];
uniform float uF[16];   // filter
uniform float uFi;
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
vec3 src(vec2 uv){
  vec2 p = (uv - 0.5 - uOff) * uOut;
  float c = cos(uAng), s = sin(uAng);
  p = vec2(c*p.x - s*p.y, s*p.x + c*p.y) / uPx;
  vec2 q = p / uSrc * uMir + 0.5;
  vec2 e = (0.5 - abs(q - 0.5)) * uSrc * uPx;   // px inside the edge
  float a = clamp(min(e.x, e.y) + 0.5, 0.0, 1.0);
  if (a >= 1.0) { q.y = mix(q.y, 1.0-q.y, uFlipY); return texture2D(uTex, q).rgb; }
  vec3 b = back(uv);
  if (a <= 0.0) return b;
  q = clamp(q, 0.0, 1.0); q.y = mix(q.y, 1.0-q.y, uFlipY);
  return mix(b, texture2D(uTex, q).rgb, a);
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
  k = mix(k, k*0.72+0.17, uA[10]);
  return clamp(k,0.0,1.0);
}
vec3 filt(vec3 k, vec2 uv){
  vec3 o = k;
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
  if (abs(uA[15]) > 0.001) { vec3 b = vec3(0.0); float r = min(uOut.x,uOut.y)*0.022;
    for (int i=0;i<12;i++){ float a = float(i)*2.39996; b += src(vUv+vec2(cos(a),sin(a))*r*sqrt((float(i)+0.5)/12.0)/uOut); }
    float m = luma(k); m = 1.0-abs(m*2.0-1.0)*0.6; k = clamp(k+(luma(k)-luma(b/12.0))*uA[15]*1.1*m,0.0,1.0); }
#endif
  k = adjust(k);
  if (uFi > 0.001) k = filt(k, vUv);
  k = overFx(vUv, k);
  k *= 1.0-uA[9]*0.9*smoothstep(0.30,0.82,length(vUv-0.5));
  if (uA[16] > 0.001) k += (hash(floor(vUv*uOut/max(min(uOut.x,uOut.y)/900.0,1.0))+floor(uT*24.0)*17.0)-0.5)*0.30*uA[16];
  gl_FragColor = vec4(clamp(k,0.0,1.0)*uAlpha, 1.0);
}
