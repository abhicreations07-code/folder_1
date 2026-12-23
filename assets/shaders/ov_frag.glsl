precision highp float;
varying vec2 vUv;
uniform sampler2D uTex;
uniform float uAlpha;
void main(){ gl_FragColor = texture2D(uTex, vUv)*uAlpha; }
