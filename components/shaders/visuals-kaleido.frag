#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-kaleido.frag — Kaleidoscope of the visualiser screen (modules/visuals): eight mirrors, and two folds inside each.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    p *= 0.92-0.05*low;
    float r = length(p), n = 8.0, s = 6.2832/n;
    float a = atan(p.y, p.x)+time*0.05;
    a = abs(mod(a, s)-s*0.5);
    vec2 q = r*vec2(cos(a), sin(a));
    vec2 z = q;
    for (int i = 0; i<2; i++) {
        z = abs(z-vec2(0.26, 0.10));
        z = rot(0.55+0.12*sin(time*0.09))*z;
    }
    vec3 c = past(q*0.95-0.05)*0.9+past(z)*0.9;
    float edge = glowLine(a*r, 0.0016)+glowLine((s*0.5-a)*r, 0.0016);
    c += ink(r*1.6-time*0.12)*edge*(0.05+0.5*level(r*1.3));
    c *= 1.15-0.45*r;
    c += vec3(1.0, 0.96, 0.93)*pow(clamp(light(c)-0.6, 0.0, 1.0), 2.0)*0.6;
    fragColor = vec4(tone(c*1.25), 1.0)*qt_Opacity;
}
