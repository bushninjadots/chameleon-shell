#version 440
#extension GL_GOOGLE_include_directive : require
// games-ink.vert — a game's cover on its way to another place, grain by grain (modules/widgets/games/GamesFlow.qml): out of
// one rectangle, into another, from one picture of it into the next. At both ends the grains lie side by side and are the picture.
// The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 from;         // x, y, w, h
    vec4 into;
    vec2 grid;         // how many grains across and down
    float qt_Opacity;
    float first;       // the first grain of this mesh in its block (a block is two meshes)
    float block;
    float q;           // 0..1
    float time;
    float amp;
    float fade;        // 1: it leaves for good; -1: it comes out of nothing; 0: it moves
};
layout(binding = 1) uniform sampler2D was;
layout(binding = 2) uniform sampler2D next;
#include "sleeper.glsl"

#include "grain.glsl"

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, 8000.0), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0); vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    float n = i + block * 16000.0, row = floor((n + 0.5) / grid.x);
    if (row >= grid.y) return;
    vec2 u = (vec2(n - row * grid.x, row) + 0.5) / grid;
    float r = rnd3(i, block + 40.0).z, t = clamp((q - 0.22 * r - 0.16 * (1.0 - u.y)) / 0.62, 0.0, 1.0), m = t * t * (3.0 - 2.0 * t), s = sin(m * 3.1416);
    vec4 c = mix(texture(was, u), texture(next, u), m);
    c *= fade > 0.5 ? 1.0 - smoothstep(0.1, 0.8, t) : fade < -0.5 ? smoothstep(0.2, 0.9, t) : 1.0;
    if (c.a < 0.01) return;
    vec2 a = from.xy + u * from.zw, b = into.xy + u * into.zw, p = mix(a, b, m);
    p += wave(a * 1.4 + vec2(r * 30.0, 0.0), time) * amp * s * (0.4 + 1.1 * r) - vec2(0.0, amp * 0.6 * s);
    vec2 size = mix(from.zw, into.zw, m) / grid * mix(1.0, 0.62, s) + 0.5;      // a little over, so no seams show at rest
    vColor = vec4(c.rgb / c.a, c.a * qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + (grainCorner(col, qt_MultiTexCoord0.y) - 0.5) * size, 0.0, 1.0);
}
