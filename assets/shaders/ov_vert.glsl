attribute vec4 aPos;
uniform mat4 uM;
varying vec2 vUv;
void main(){ vUv = vec2(aPos.x*0.5+0.5, 0.5-aPos.y*0.5); gl_Position = uM*aPos; }
