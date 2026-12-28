#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-tunnel-bend.frag — Deep tunnel of the visualiser screen (modules/visuals): the ring in the middle leaves its shape behind, and everything flies outwards and turns.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    float r = length(p), a = atan(p.y, p.x);
    vec2 q = p*(0.972-0.020*low-0.010*r);
    q *= 1.0+0.014*sin(a*6.0+time*0.7)*smoothstep(0.0, 0.3, r);
    q = rot(0.011*sin(time*0.23)+0.010*sin(time*0.11+r*5.0))*q;
    vec3 c = past(q)*(0.980-0.014*r);
    c = max(c-0.003, 0.0);
    vec3 n = vec3(0);
    float w = wave(a, 0.0), w2 = wave(-a, 2.0);
    float rr = 0.085+0.035*low;
    n += ink(time*0.21)*glowLine(r-rr-0.05*w, 0.0035+0.003*low)*(0.10+0.9*pow(0.5+0.5*sin(time*7.0), 6.0)+0.9*low);
    n += ink(time*0.21+0.4)*glowLine(r-rr*1.5-0.07*w2, 0.003)*(0.05+0.9*level(0.7));
    fragColor = vec4(max(c, n), 1);
}
