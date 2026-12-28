#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-fractal-bend.frag — Fractal echo of the visualiser screen (modules/visuals): every picture is the last one seen through z*z + c, so the sound ring echoes into a Julia set that slowly changes.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    vec2 z = p*2.7;
    vec2 k = 0.7885*vec2(cos(time*0.045+2.2), sin(time*0.045+2.2))*(1.0+0.05*low);
    vec2 w = vec2(z.x*z.x-z.y*z.y, 2.0*z.x*z.y)+k;
    vec2 q = w/2.7;
    float ins = smoothstep(0.62, 0.40, max(abs(q.x)*min(box.x, box.y)/box.x, abs(q.y)*min(box.x, box.y)/box.y));
    vec3 c = past(q)*ins*0.945;
    c = mix(c, c.gbr, 0.012);
    float a = atan(p.y, p.x), r = length(p);
    c += ink(time*0.05+r)*glowLine(r-0.24-0.09*wave(a, 0.0), 0.010)*(0.22+0.35*loud);
    for (int i = 0; i<3; i++) {
        float f = float(i);
        vec2 e = rot(time*(0.3+0.1*f)+f*2.1)*vec2(0.36, 0.0);
        c += ink(f*0.33+0.15)*glowLine(length(p-e), 0.024+0.016*band(i*4))*(0.12+0.6*band(i*4));
    }
    fragColor = vec4(min(c, vec3(3)), 1);
}
