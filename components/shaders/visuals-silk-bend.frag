#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-silk-bend.frag — Silk smoke of the visualiser screen (modules/visuals): three sound lines give off smoke that rises and curls.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    vec2 v = curl(p*1.9+vec2(time*0.06, -time*0.09))+0.5*curl(p*4.6-vec2(time*0.13, time*0.05));
    vec2 q = p-v*(0.0016+0.0026*low)-vec2(0.0, 0.0006);
    q *= 0.9985;
    vec3 c = past(q)*0.986;
    c = max(c-0.0012, 0.0);
    float asp = box.x/min(box.x, box.y);
    for (int i = 0; i<3; i++) {
        float k = float(i);
        float x = p.x*2.0/max(asp, 1.0);
        float y = (k-1.0)*0.17+0.20*wave(p.x*2.4+k*1.9, k*2.0)+0.10*sin(p.x*2.0+time*0.5+k*2.1);
        float l = level(fract(abs(x)*0.6+k*0.33));
        c += ink(k/3.0+time*0.02)*glowLine(p.y-y, 0.0030+0.0035*l)*(0.10+0.55*l)*smoothstep(1.02, 0.6, abs(x));
    }
    fragColor = vec4(min(c, vec3(3)), 1);
}
