#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-nova.frag — Supernova of the visualiser screen (modules/visuals): the sparks with their tails and a glow round the star.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    float r = length(p);
    vec3 c = past(p);
    vec3 b = vec3(0);
    for (int i = 1; i<9; i++) b += past(p*(1.0-0.022*float(i)));
    c = pow(c, vec3(1.2))*1.5+b*b*0.012;
    c += ink(time*0.04+r)*exp(-r*5.5)*(0.10+0.5*low);
    c *= smoothstep(0.070, 0.092, r-0.01*low);
    fragColor = vec4(tone(c*1.35), 1.0)*qt_Opacity;
}
