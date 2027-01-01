#version 440
#extension GL_GOOGLE_include_directive : require
// inkline-line.vert — the line of ink along a bar's edge (modules/inkline/InklineLine.qml). One draw, nothing stored per grain:
// a grain's place on the line comes from its number, and everything that moves the line is a uniform. The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 segA;         // up to twelve pieces of edge, a column each: x0, y0, x1, y1
    mat4 segB;
    mat4 segC;
    mat4 specA;        // the sound, bins 0..15
    mat4 specB;        // bins 16..31
    vec4 pulse;        // a swell running along the line: x, height, width; w = the pointer's x
    vec4 inkA;         // the lit part, left to right
    vec4 inkB;
    vec4 restCol;      // the part that is not lit
    vec4 textCol;
    vec4 warnCol;
    vec4 skip;         // x .. y: a panel covers the line there
    float qt_Opacity;
    float cols;
    float count;
    float total;       // length of all pieces, px
    float outward;     // +1 the desktop is below the bar, -1 above
    float lit;         // 0..1 of the length
    float amp;         // how much the sound moves it
    float ptrK;        // the pointer's swell
    float fault;       // 1: warning stripes
    float grain;
    float bead;        // 1: a drop marks where the lit part ends
};

out gl_PerVertex { vec4 gl_Position; };

float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
vec4 piece(int i) { return i < 4 ? segA[i] : i < 8 ? segB[i - 4] : segC[i - 8]; }
float bin(float i) {
    i = clamp(floor(i + 0.5), 0.0, 31.0);
    int k = int(i), c = k - (k / 4) * 4, r = (k - (k / 16) * 16) / 4;
    return i < 16.0 ? specA[c][r] : specB[c][r];
}

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5);
    float q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vColor = vec4(0.0); vDot = vec3(0.0);
    if (q >= count || total < 1.0) { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); return; }

    float s1 = h(q, 1.0), s2 = h(q, 2.0), s3 = h(q, 3.0), s4 = h(q, 4.0);
    // golden-ratio order: the grains that carry colour and height are spread evenly along the line
    float u = fract(q * 0.61803398875), s = u * total;
    vec2 p = segA[0].xy;
    for (int i = 0; i < 12; i++) {
        vec4 e = piece(i);
        float l = length(e.zw - e.xy);
        if (l < 0.01) continue;
        p = mix(e.xy, e.zw, clamp(s / l, 0.0, 1.0));
        if (s <= l) break;
        s -= l;
    }

    // ── height: the sound from the middle outwards, the pointer, a passing swell ──
    float f = abs(u - 0.5) * 2.0 * 26.0, a = floor(f), v = mix(bin(a), bin(a + 1.0), smoothstep(0.0, 1.0, f - a));
    float d1 = (p.x - pulse.w) / 34.0, d2 = (p.x - pulse.x) / max(8.0, pulse.z);
    float z = v * amp * 10.0 + ptrK * 9.0 * exp(-d1 * d1) + pulse.y * exp(-d2 * d2);
    float j = (s2 + s3 + s4 - 1.5) * 0.2;
    // beside an open panel the ink thins out into the panel's own fine line
    float thin = 1.0 - skip.z * (1.0 - smoothstep(0.0, 72.0, max(skip.x - p.x, p.x - skip.y)));
    z *= thin; j *= mix(0.12, 1.0, thin);
    p.y += outward * (z * (0.45 + 0.15 * s1)) + j;

    float at = (lit - u) * total, on = step(s2 * 5.0, at + 0.001);
    vec3 ink = mix(inkA.rgb, inkB.rgb, smoothstep(0.15, 1.0, u));
    ink = mix(ink, textCol.rgb, step(0.8, s3) * 0.35);
    vec4 c = mix(vec4(restCol.rgb, 0.55), vec4(ink, 1.0), on);
    float size = grain * (0.9 + s4 * 0.25);
    size *= mix(0.62, 1.0, thin);
    float near = at / 3.5;
    size *= 1.0 + bead * 0.85 * exp(-near * near) * (1.0 - fault);
    // stripes lean, like every warning in this shell
    float k = step(1.0, mod((p.x + j * 2.0) / 8.0, 2.0));
    c = mix(c, vec4(warnCol.rgb, k), fault);
    c.a *= 1.0 - 0.35 * clamp(z / 12.0, 0.0, 1.0) * s1;

    c.a *= 1.0 - skip.z * smoothstep(skip.x - 6.0, skip.x + 2.0, p.x) * (1.0 - smoothstep(skip.y - 2.0, skip.y + 6.0, p.x));
    if (c.a < 0.012) { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); return; }
    float rd = size * 0.5;
    vColor = vec4(c.rgb, c.a * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(p + corner * (rd + 1.0), 0.0, 1.0);
}
