#version 440
#extension GL_GOOGLE_include_directive : require
// cybergirl-glow.vert — the glow around the burning end of the cigarette: one small quad that follows it.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec3 vGlow;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 hole;         // x, y, r: a round thing in front of her (the music player); no grain is drawn on it
    vec2 res;          // the item
    vec2 at;           // where the bottom middle of the picture is, item px
    float qt_Opacity;
    float zoom;       // item px for one pixel of the picture
    float time;
    float cyc;         // second of the loop
    float since;       // seconds since she began to smoke
    float form;        // 0 ash .. 1 whole
    float gone;        // 0 .. 1: how far all of her has come apart
    float dpr;
    float first;       // the first grain of this mesh
    float count;       // grains in this mesh
    float share;       // of the grains that are drawn: with fewer, each is a little larger
};
layout(binding = 1) uniform sampler2D field;
#include "cybergirl.glsl"

void main() {
    vec2 k = qt_MultiTexCoord0 * 2.0 - 1.0, p = scr(tip(cyc));
    float t = 0.8 + 0.2 * sin(time * 9.0) * sin(time * 5.3);
    vGlow = vec3(k, (0.10 + 0.55 * drag(cyc) * t) * S(0.8, 1.0, form) * (1.0 - fld(p).x) * (1.0 - gone) * step(hole.z, distance(p, hole.xy)) * qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + k * (24.0 + 30.0 * drag(cyc)) * zoom * 1.5, 0.0, 1.0);
}
