#version 440
#extension GL_GOOGLE_include_directive : require
// inkwell-stir.frag — the round cover while the pointer stirs it: the grains that still lie in place. The loose ones are
// drawn by inkwell-stir.vert.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 m0;           // where the pointer has been, newest or not: x, y (px), how strongly it still shows, which way it went
    vec4 m1;
    vec4 m2;
    vec4 m3;
    vec4 m4;
    vec4 m5;
    vec2 res;
    float qt_Opacity;
    float cell;        // px between grains
    float per;         // grains in a row
    float first;       // the first grain of this mesh
    float reach;       // px around the pointer
    float time;
    float lit;         // sparks: 1 on a dark theme, 0 on a light one
};
layout(binding = 1) uniform sampler2D cover;
#include "inkwell-stir.glsl"

void main() {
    vec2 p = qt_TexCoord0 * res, g = floor(p / cell);
    float a = clamp((0.5 - length(qt_TexCoord0 - 0.5)) * res.x + 0.5, 0.0, 1.0) * qt_Opacity;
    if (lift((g + 0.5) * cell, hash(g)) > 0.0) a = 0.0;
    fragColor = vec4(texture(cover, qt_TexCoord0).rgb * a, a);
}
