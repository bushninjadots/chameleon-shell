#version 440
#extension GL_GOOGLE_include_directive : require
// inkwell-stir.vert — the grains the pointer has loosened from the round cover (modules/inkwell/InkwellGrains.qml): pushed
// away from it and along with it, adrift for a moment, then back in place. The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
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
#include "sleeper.glsl"

vec2 push(vec2 h, vec4 m) {
    vec2 d = h - m.xy, u = d / max(length(d), 0.001);
    return mark(h, m) * (u + 0.55 * vec2(-u.y, u.x) + 0.8 * vec2(cos(m.w), sin(m.w)));
}

#include "grain.glsl"

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, 8000.0), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0); vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    vec2 g = vec2(mod(i, per), floor(i / per)), h = (g + 0.5) * cell;
    if (i >= per * per || length(h - res * 0.5) > res.x * 0.5 - 0.5) return;
    float r = hash(g), e = lift(h, r);
    if (e <= 0.0) return;
    vec3 rr = rnd3(i, 7.0);
    vec2 far = push(h, m0) + push(h, m1) + push(h, m2) + push(h, m3) + push(h, m4) + push(h, m5);
    far *= 1.0 / max(1.0, length(far) / 1.6);
    vec2 p = h + far * e * reach * (0.25 + 0.95 * rr.x * rr.x) + (wave(h * 2.0 + rr.y * 60.0, time * 1.6) + (rr.yz - 0.5)) * e * reach * 0.16;
    vec4 c = textureLod(cover, h / res, 0.0);
    c.rgb += lit * vec3(0.22, 0.23, 0.24) * e * step(0.82, rr.z);
    float size = cell * mix(1.35, 0.95 + 0.5 * rr.y, e);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    if (size > 2.0) vDot = vec3(corner * (size + 1.0), size * 0.5);
    vColor = vec4(c.rgb, (1.0 - 0.35 * e * rr.x) * qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + corner * (size > 2.0 ? size + 1.0 : size), 0.0, 1.0);
}
