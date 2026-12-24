#version 440
#extension GL_GOOGLE_include_directive : require
// inkwell-turn.frag — the parts of both pictures that lie still while the others fly (inkwell-turn.vert), and the eye that
// looks out of the empty cover between two songs.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 win;          // when the first picture begins to go and has gone, when the second begins to come and has come
    vec2 res;
    vec2 origin;
    vec2 offset;       // where this block's grains start in the spread
    float qt_Opacity;
    float first;       // the first grain of this mesh in its block (a block is two meshes)
    float block;
    float q;           // 0..1
    float far;
    float amp;
    float spin;
    float grain;       // px
    float time;
    float disc;        // 1: the pictures are round
    float eye;         // how open the eye in the middle is, 0..1
    float lit;         // sparks: 1 on a dark theme, 0 on a light one
};
layout(binding = 1) uniform sampler2D was;
layout(binding = 2) uniform sampler2D next;
#include "inkwell-turn.glsl"

float hash(vec2 p) { vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973)); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }

void main() {
    vec2 p = qt_TexCoord0 * res;
    float r = hash(floor(p / 1.1));
    vec4 c = vec4(0.0);
    if (leaves(p, r) <= 0.0) c = show(was, qt_TexCoord0);
    else if (lands(p, r) >= 1.0) c = show(next, qt_TexCoord0);
    else if (disc > 0.5) {
        vec2 d = (p - origin) / (res.x * 0.5);
        float l = length(d), a = 1.0 - smoothstep(0.93, 1.0, l), e = length(d - vec2(0.10 * sin(time * 0.9), 0.04));
        float o = eye * (smoothstep(0.105, 0.055, e) + 0.34 * exp(-e * 7.0)) + 0.10 * r * smoothstep(0.5, 1.0, l);
        c = vec4(vec3(0.93, 0.985, 1.0) * o * a, a);
    }
    fragColor = c * qt_Opacity;
}
