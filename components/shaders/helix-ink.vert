#version 440
#extension GL_GOOGLE_include_directive : require
// helix-ink.vert — the loose ink of Inkhelix (VisHelixFace.qml): drops the cymbals throw off, grains a kick shakes out of the
// strands, and the body of ink that winds between the helix and one still line. The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec4 vDot;     // corner px, radius, 1: a ring

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 specA;        // the sound, bins 0..15
    mat4 specB;        // bins 16..31
    mat4 beatA;        // the kick over the last second and a half, newest first
    mat4 beatB;
    vec4 axis;         // centre x, y and the direction the helix runs in
    vec4 ink0;         // colours around the helix
    vec4 ink1;
    vec4 ink2;
    vec4 ink3;
    vec4 ink4;
    vec4 inkHi;        // the side turned to you
    vec4 thread;
    vec2 box;          // the item, px
    float qt_Opacity;
    float cols;        // helix-ink: mesh columns
    float first;       // helix-ink: the first grain of this mesh
    float len;         // along the axis, px
    float rad;         // px
    float spin;
    float spin2;       // the thread turns a little slower
    float time;
    float form;        // 0 one still line .. 1 the helix
    float mid;
    float treble;
    float beatK;       // how far the kick history has moved to the next step
    float px;          // line weight
    float glow;
};

out gl_PerVertex { vec4 gl_Position; };

const float PI = 3.14159265;
const float T = 2.6;    // turns

float bin(float i) {
    i = clamp(floor(i + 0.5), 0.0, 31.0);
    int k = int(i), c = k - (k / 4) * 4, r = (k - (k / 16) * 16) / 4;
    return i < 16.0 ? specA[c][r] : specB[c][r];
}
float beatAt(float i) {
    i = clamp(floor(i + 0.5), 0.0, 31.0);
    int k = int(i), c = k - (k / 4) * 4, r = (k - (k / 16) * 16) / 4;
    return i < 16.0 ? beatA[c][r] : beatB[c][r];
}
float band(float f) { f = clamp(f, 0.0, 1.0) * 31.0; float a = floor(f); return mix(bin(a), bin(a + 1.0), f - a); }
float beat(float f) { f = clamp(clamp(f, 0.0, 1.0) * 30.0 - beatK + 1.0, 0.0, 31.0); float a = floor(f); return mix(beatAt(a), beatAt(a + 1.0), f - a); }
float h1(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
float wob(float x, float s) { return 0.5 * sin(x * 3.1 + s * 7.7) + 0.3 * sin(x * 7.3 + s * 3.1) + 0.2 * sin(x * 15.7 + s * 12.9); }
float ang(float v, float s) { return v * 2.0 * PI + spin + s * PI; }
// a strand at v: x across the axis, y along it, z towards you; u is the place across its own width
vec3 strand(float v, float s, float u, float h) {
    float a = ang(v, s), R = rad * (1.0 + 0.13 * h), z = sin(a);
    float dx = -z * 2.0 * PI * R / (len / T), L = sqrt(1.0 + dx * dx), w = rad * (0.075 + 0.235 * abs(z)) * (1.0 + 0.5 * h);
    return vec3(R * cos(a) * (1.0 + 0.05 * z) + u * w / L, (v / T - 0.5) * len - u * w * dx / L, z);
}
vec2 place(vec2 p) { return axis.xy + axis.zw * p.y + vec2(-axis.w, axis.z) * p.x; }
vec3 ink(float h) {
    h = fract(h) * 5.0;
    float f = smoothstep(0.0, 1.0, fract(h));
    return h < 1.0 ? mix(ink0.rgb, ink1.rgb, f) : h < 2.0 ? mix(ink1.rgb, ink2.rgb, f) : h < 3.0 ? mix(ink2.rgb, ink3.rgb, f)
         : h < 4.0 ? mix(ink3.rgb, ink4.rgb, f) : mix(ink4.rgb, ink0.rgb, f);
}
vec3 strandInk(float v, float s) {
    float a = ang(v, s), z = sin(a);
    vec3 c = mix(ink(0.12 + cos(a) * 0.2 + v * 0.31 + s * 0.37), inkHi.rgb, 0.8 * smoothstep(0.25, 1.0, z) * (0.75 + 0.25 * sin(v * 9.0 + s * 2.0)));
    return mix(ink3.rgb, c, smoothstep(-1.1, 0.1, z));
}
// how far a place on the axis has wound up; the high end lets go first
float wound(float f, float r) { float d = (1.0 - f) * 0.45 + r * 0.2; return smoothstep(d, d + 0.35, form); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5), q = floor(col / 3.0) + first;
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vColor = vec4(0.0); vDot = vec4(0.0);
    float r1 = h1(q, 1.0), r2 = h1(q, 2.0), r3 = h1(q, 3.0), r4 = h1(q, 4.0), s = step(0.5, h1(q, 5.0));
    float f = fract(q * 0.61803398875), v = f * T, h = beat(f), g = wound(f, r1), z, al, size = 1.6;
    vec3 p, c = strandInk(v, s);
    if (q < 1800.0) {
        float t = fract(time * (0.16 + 0.3 * r1) + r2), d = r4 * 6.2832;
        p = strand(v, s, r3 < 0.5 ? -1.0 : 1.0, h); z = p.z;
        p.xy += vec2(sign(p.x) * 0.35 * abs(cos(ang(v, s))) + cos(d) * 0.45, sin(d) * 0.4) * rad * t * (0.5 + treble * 1.3);
        size = r1 > 0.93 ? 5.0 : r1 > 0.75 ? 3.0 : 1.8;
        vDot.w = step(4.0, size);
        al = step(r3, 0.12 + treble * 1.3) * sin(t * PI) * (0.6 + treble) * mix(0.3, 1.0, smoothstep(-0.6, 0.4, z)) * g;
    } else {
        p = strand(v, s, (floor(r3 * 9.0) / 4.0 - 1.0) * 0.94, h); z = p.z;
        float loose = step(q, 3751.5);                         // 16 in 100; the others are only seen while it winds (VisHelixFace)
        p.xy += vec2(cos(r2 * 40.0), sin(r2 * 40.0)) * h * rad * 0.34 * r1 * r1 * loose;
        float w = sin(g * PI);
        vec2 rest = vec2((r2 - 0.5) * 3.0 * px + sin(f * 9.0 + time * 0.7) * rad * 0.025, (f - 0.5) * len + (r1 - 0.5) * rad * 0.2);
        p.xy = mix(rest, p.xy, g) + vec2(sin(r1 * 30.0 + g * 5.0), cos(r2 * 30.0 + g * 4.0)) * w * rad * 0.45 * r2;
        al = mix(mix(0.22, 0.0, smoothstep(0.0, 0.3, g)), loose * min(1.0, h * 1.6) * 0.8, smoothstep(0.85, 1.0, g)) + 0.75 * w * mix(0.35, 1.0, smoothstep(-0.75, 0.45, z));
    }
    vec2 at = place(p.xy), in_ = min(at, box - at);
    al *= smoothstep(0.0, 14.0, min(in_.x, in_.y));
    if (al < 0.012) { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); return; }
    float rd = size * px * 0.5;
    vColor = vec4(c, min(al, 1.0) * qt_Opacity);
    vDot.xyz = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(at + corner * (rd + 1.0), 0.0, 1.0);
}
