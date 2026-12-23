#version 440
// notes-smoke.frag — the black smoke the page of notes lies on (modules/notes/NotesSmoke.qml): solid in the middle, loose grains
// at the edge. It stands still: nothing here depends on time.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 ink;
    vec2 res;
    float qt_Opacity;
    float edge;        // how wide the loose edge is, px
    float fine;        // grains per px
    float lit;         // pale specks: 1 on a dark theme, 0 on a light one
};

float hash(vec2 p) { vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973)); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }

void main() {
    vec2 p = qt_TexCoord0 * res, m = min(p, res - p);
    float r = edge * 1.6, e = m.x < r && m.y < r ? r - length(r - m) : min(m.x, m.y);
    float n = sin(p.x * 0.021 + sin(p.y * 0.017) * 1.7) + sin(p.y * 0.026 + sin(p.x * 0.013 + 2.0) * 1.9) + 0.5 * sin((p.x + p.y) * 0.051 + 1.0);
    e = (e + n * edge * 0.12) / edge;
    float v = smoothstep(0.12, 1.02, e), g = hash(floor(p * fine)), a = 0.985 * smoothstep(0.30, 0.95, e);
    if (v > g * 1.05) a = max(a, mix(0.55, 0.95, v));
    vec3 c = ink.rgb + lit * step(0.93, g) * g * 0.055 * (1.0 - smoothstep(0.8, 1.6, e));
    fragColor = vec4(c, 1.0) * a * qt_Opacity;
}
