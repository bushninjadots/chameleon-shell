#version 440
#extension GL_GOOGLE_include_directive : require
// notes-fly.vert — a line of words on its way, grain by grain (modules/notes/NotesFly.qml): into a point (fold 1: the pen on the
// bar), to another place (fold 0: its row), or apart and down (gone 1: ticked, deleted). The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 box;          // where the words stand: x, y, w, h
    vec4 tint;         // the colour of the words (their picture only gives the shape: its edges may be coloured)
    vec4 hot;          // the colour a few grains take on the way
    vec2 to;           // fold: the point; otherwise how far the line moves
    vec2 grid;         // how many grains across and down: at rest they lie side by side and are the words themselves
    float qt_Opacity;
    float first;       // the first grain of this mesh in its block (a block is two meshes)
    float block;
    float q;           // 0..1
    float time;
    float grain;       // px
    float amp;
    float arc;
    float fold;
    float gone;
};
layout(binding = 1) uniform sampler2D pic;
#include "sleeper.glsl"

#include "grain.glsl"

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, 8000.0), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0); vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    float n = i + block * 16000.0, row = floor((n + 0.5) / grid.x);
    if (row >= grid.y) return;
    vec2 u = (vec2(n - row * grid.x, row) + 0.5) / grid, h = box.xy + u * box.zw;
    vec4 c = vec4(tint.rgb, 1.0) * texture(pic, u).a;
    if (c.a < 0.05) return;
    float r = rnd3(i, block + 40.0).z, t = clamp((q - 0.42 * (0.7 * u.x + 0.3 * r)) / 0.58, 0.0, 1.0), m = t * t * (3.0 - 2.0 * t), s = sin(t * 3.1416);
    vec2 end = mix(h + to * (gone > 0.5 ? 0.4 + 1.2 * r : 1.0), to + (vec2(r, fract(r * 17.0)) - 0.5) * 7.0, fold), l = end - h;
    vec2 p = mix(h, end, mix(m, pow(t, 1.6), gone));
    p += wave(h * 1.5 + vec2(r * 26.0, 0.0), time) * amp * mix(s, t, gone) * (0.35 + 1.1 * r);
    p += vec2(l.y, -l.x) / max(length(l), 1.0) * arc * s * (0.75 + 0.5 * r);
    c.rgb = mix(c.rgb * mix(1.0, 0.5 + 0.35 * r, s), hot.rgb * c.a, s * step(0.90, fract(r * 37.0)));
    c *= (1.0 - fold * smoothstep(0.9, 1.0, t) * 0.9) * (1.0 - gone * smoothstep(0.15, 0.95, t));
    if (c.a < 0.01) return;
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    vColor = vec4(c.rgb / c.a, c.a * qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + corner * grain * mix(1.0, 1.25, s), 0.0, 1.0);
}
