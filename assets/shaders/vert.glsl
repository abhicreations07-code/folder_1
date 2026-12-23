attribute vec4 aPos;
varying vec2 vUv;
void main(){ vUv = aPos.xy*0.5+0.5; gl_Position = aPos; }
