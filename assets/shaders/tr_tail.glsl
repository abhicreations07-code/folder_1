
void main(){ vec4 c = transition(vUv); gl_FragColor = vec4(c.rgb*c.a, 1.0); }
