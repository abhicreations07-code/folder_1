// Small, cover-cropped, softened copy of the clip for the blurred background.
precision highp float;
varying vec2 vUv;
uniform sampler2D uTex;
uniform vec2 uOut;
uniform vec2 uSrc;
uniform float uFlipY;
uniform float uAng;
uniform vec2 uMir;
uniform float uRot;
void main(){
  vec2 s = uRot > 0.5 ? uSrc.yx : uSrc;
  float k = max(uOut.x/s.x, uOut.y/s.y)*1.12;
  vec3 a = vec3(0.0); float w = 0.0;
  for(int i=0;i<49;i++){ float x = mod(float(i),7.0)-3.0; float y = floor(float(i)/7.0)-3.0; float g = exp(-(x*x+y*y)/9.0);
    vec2 p = (vUv-0.5+vec2(x,y)*0.022)*uOut; float c = cos(uAng), n = sin(uAng); p = vec2(c*p.x-n*p.y, n*p.x+c*p.y)/k; vec2 q = p/uSrc*uMir+0.5;
    q = clamp(q,0.0,1.0); q.y = mix(q.y,1.0-q.y,uFlipY); a += texture2D(uTex,q).rgb*g; w += g; }
  gl_FragColor = vec4(a/w,1.0);
}
