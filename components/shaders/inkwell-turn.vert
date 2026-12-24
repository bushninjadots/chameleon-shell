#version 440
#extension GL_GOOGLE_include_directive : require
// inkwell-turn.vert — the player's big moments (modules/inkwell/InkwellTurn.qml): one picture goes grain by grain into a
// point, turning as it goes, and the next comes out of it. The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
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
#include "sleeper.glsl"
#include "inkwell-turn.glsl"

#include "grain.glsl"

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, 8000.0), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0); vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    vec3 rr = rnd3(i, block + 40.0);
    vec2 u = fract(vec2(i * 0.7548776662, i * 0.5698402910) + offset + (rr.xy - 0.5) * 0.002), h = u * res, p;
    float a = leaves(h, rr.z), b = lands(h, rr.z), spark = fract(rr.z * 37.0), e;
    vec4 c;
    if (a > 0.0 && a < 1.0) {
        e = a; p = mix(h, origin, pow(a, 1.9)); c = show(was, u);
        c.rgb *= 1.0 - 0.75 * a;
        c.rgb += c.a * lit * vec3(0.20, 0.21, 0.22) * smoothstep(0.80, 0.97, a) * step(0.95, spark);
        c *= 1.0 - smoothstep(0.80, 1.0, a) * 0.7;
    } else if (a >= 1.0 && b > 0.0 && b < 1.0) {
        e = 1.0 - b; p = mix(origin, h, 1.0 - pow(1.0 - b, 2.6)); c = show(next, u);
        c.rgb *= mix(0.25, 1.0, b);
        c.rgb += c.a * lit * vec3(0.24, 0.25, 0.26) * (1.0 - smoothstep(0.02, 0.35, b)) * step(0.90, spark);
    } else return;
    if (c.a < 0.02) return;
    float s = spin * e * (1.0 - 0.6 * e);
    p = origin + mat2(cos(s), -sin(s), sin(s), cos(s)) * (p - origin) + wave(h * 1.2 + rr.z * 90.0, time) * amp * sin(e * 3.1416);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    vColor = vec4(c.rgb / c.a, c.a * qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + corner * grain * mix(1.0, 0.62, sin(e * 3.1416)), 0.0, 1.0);
}
