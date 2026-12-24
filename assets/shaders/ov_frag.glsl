precision highp float;
varying vec2 vUv;
uniform sampler2D uTex;
uniform float uAlpha;
uniform vec2 uShow;   // part shown from the left, from the top
uniform vec2 uBlur;
uniform float uShine; // place of the bright band
uniform float uBand;
void main(){
  vec4 c;
  if (uBlur.x + uBlur.y > 0.0005) {
    c = vec4(0.0); float w = 0.0;
    for (int i=0;i<24;i++){ float r = sqrt((float(i)+0.5)/24.0); float a = float(i)*2.39996; float g = exp(-r*r*2.0); c += texture2D(uTex, vUv+vec2(cos(a),sin(a))*r*uBlur)*g; w += g; }
    c /= w;
  } else c = texture2D(uTex, vUv);
  if (uShow.x < 0.998) c *= 1.0-smoothstep(uShow.x-0.02, uShow.x, vUv.x);
  if (uShow.y < 0.998) c *= 1.0-smoothstep(uShow.y-0.02, uShow.y, vUv.y);
  if (uShine > -5.0) { float b = (vUv.x+(vUv.y-0.5)*0.12-uShine)/uBand; c.rgb = mix(c.rgb, vec3(c.a), exp(-b*b*3.0)*0.88); }
  gl_FragColor = c*uAlpha;
}
