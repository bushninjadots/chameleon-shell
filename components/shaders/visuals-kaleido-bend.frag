#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-kaleido-bend.frag — Kaleidoscope of the visualiser screen (modules/visuals): rings and a sound line drift and leave trails; visuals-kaleido.frag folds them.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    vec2 v = curl(p*2.6+time*0.07);
    vec2 q = rot(0.009+0.012*low)*(p-v*0.0028)*(1.006);
    vec3 c = past(q)*0.978, n = vec3(0);
    c = max(c-0.002, 0.0);
    for (int i = 0; i<4; i++) {
        float k = float(i);
        vec2 e = vec2(cos(time*(0.31+k*0.07)+k*1.7), sin(time*(0.37-k*0.05)+k*2.3))*0.30;
        float b = band(i*3);
        vec2 d = p-e;
        float an = atan(d.y, d.x);
        float r = length(d)-(0.025+0.07*b)*(1.0+0.35*sin(an*5.0+time*2.0));
        n += ink(k*0.27+time*0.03)*glowLine(r, 0.006)*(0.12+1.1*b);
    }
    n += ink(time*0.05+0.5)*glowLine(p.y-0.22*wave(p.x*3.0, 1.0), 0.004)*0.7*loud;
    fragColor = vec4(max(c, n), 1);
}
