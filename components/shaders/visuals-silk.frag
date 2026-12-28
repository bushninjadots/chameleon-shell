#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-silk.frag — Silk smoke of the visualiser screen (modules/visuals): the smoke lit from above, like silk.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    vec3 c = past(p);
    float d = 0.004;
    vec2 g = vec2(light(past(p+vec2(d, 0)))-light(past(p-vec2(d, 0))), light(past(p+vec2(0, d)))-light(past(p-vec2(0, d))));
    vec3 n = normalize(vec3(-g*5.0, 1.0));
    float sp = pow(max(0.0, dot(n, normalize(vec3(-0.45, 0.6, 0.62)))), 26.0);
    c = c*(0.75+0.9*max(0.0, dot(n, normalize(vec3(-0.4, 0.7, 0.6)))))+vec3(1.0, 0.97, 0.94)*sp*min(light(c)*1.4, 0.55);
    fragColor = vec4(tone(c*1.35), 1.0)*qt_Opacity;
}
