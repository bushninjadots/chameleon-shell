#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-nova-bend.frag — Supernova of the visualiser screen (modules/visuals): sparks leave the rim of a dark star, each direction as busy as its band.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    float r = length(p), a = atan(p.y, p.x);
    vec2 q = rot(0.020*exp(-r*4.0)+0.002)*p*(0.970-0.022*low*exp(-beat*2.0));
    vec3 c = past(q)*(0.982-0.022*smoothstep(0.1, 0.9, r)), n0 = vec3(0);
    c = max(c-0.003, 0.0);
    float s = (a/6.2832+0.5);
    float n = floor(s*170.0);
    float l = level(abs(fract(s*2.0)*2.0-1.0));
    float on = step(0.93-0.36*l, hash2(vec2(n, floor(time*13.0+hash1(n)*9.0))));
    float at = 0.10+0.07*hash1(n+floor(time*9.0));
    n0 += mix(ink(s*2.0+time*0.03), vec3(1.0, 0.95, 0.9), 0.25)*on*glowLine(r-at, 0.007)*glowLine((fract(s*170.0)-0.5)*r*0.037, 0.0011)*(0.8+2.6*l);
    n0 += ink(time*0.04+0.2)*glowLine(r-0.080-0.010*wave(a, 0.0), 0.002)*(0.05+0.5*exp(-beat*9.0)*low);
    fragColor = vec4(max(c, n0), 1);
}
