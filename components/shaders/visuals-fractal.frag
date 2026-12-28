#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-fractal.frag — Fractal echo of the visualiser screen (modules/visuals): the echoes, and light on their edges.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    p *= rot(time*0.03);
    p *= 0.66;
    vec3 c = past(p);
    float d = 0.002;
    vec3 g = abs(past(p+vec2(d, 0))-past(p-vec2(d, 0)))+abs(past(p+vec2(0, d))-past(p-vec2(0, d)));
    c = c*1.0+g*0.9;
    c += vec3(1.0, 0.96, 0.92)*pow(clamp(light(c)-0.6, 0.0, 1.0), 2.0)*0.6;
    fragColor = vec4(tone(c*1.3), 1.0)*qt_Opacity;
}
