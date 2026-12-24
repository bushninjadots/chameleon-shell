#version 440
// helix.vert — Inkhelix, the DNA helix visualiser (modules/widgets/vis/VisHelixFace.qml): the drawing itself. One GridMesh,
// its ribbons end to end, painted back to front: two strands (their far half), 26 rungs, 5 curls, the strands' near half,
// the red thread. Everything is a closed form of the column, the side and the uniforms; helix.frag draws the lines on it.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vA;      // place along the ribbon, across it, spare, kind
layout(location = 1) out vec4 vB;      // position x, along, depth, how far it has wound up
layout(location = 2) out vec4 vC;      // colour, strength
layout(location = 3) out vec4 vD;      // sound here, kick here, half width px, px per step along
layout(location = 4) out vec4 vL0;     // where the lines of a strand run across its width
layout(location = 5) out vec4 vL1;
layout(location = 6) out vec4 vS;      // ribbon number, ninth line, x of the ribbon's middle, spare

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

vec2 knot(float i, float s) { return vec2((i + 0.25 + 0.5 * h1(i, 3.0 + s)) * 0.27, (h1(i, 5.0 + s) - 0.5) * 0.95); }
float lineAt(float l, float v, float s) {
    float b = l / 4.0 - 1.0, u = b * 0.94 + wob(v * 4.0 + l * 0.23, s + 1.0) * 0.15 + wob(v * 8.0, l * 0.6 + s * 20.0) * 0.085;
    float c = floor(v / 0.27);
    for (int j = -1; j < 2; j++) {
        float i = c + float(j);
        vec2 k = knot(i, s);
        float d = (v - k.x) / 0.075, du = u - k.y;
        u += (du < 0.0 ? -1.0 : 1.0) * (0.13 + 0.13 * h1(i, 7.0 + s)) * 1.25 * exp(-d * d) * exp(-abs(du) * 2.2);
    }
    return u;
}

void main() {
    // 443 columns a ribbon: the first and the last have both their ends at one point, so nothing is filled between two ribbons
    float col = floor(qt_MultiTexCoord0.x * 15947.0 + 0.5), n = floor(col / 443.0), at = col - n * 443.0;
    float e = at < 0.5 || at > 441.5 ? -1.0 : qt_MultiTexCoord0.y * 2.0 - 1.0, t = clamp((at - 1.0) / 440.0, 0.0, 1.0);
    float v = t * T, f = t, s = 0.0, kind = 0.0, half_ = 1.0, g = 1.0, k = 1.0, step_ = 1.0, u = e;
    vec3 p = vec3(0.0), c = vec3(0.0);
    float h = 0.0, L = 0.0;
    vL0 = vec4(0.0); vL1 = vec4(0.0); vS = vec4(n, 0.0, 0.0, 0.0);
    if (n < 2.0 || (n > 32.5 && n < 34.5)) {            // strands; kind 0 far half, 1 near half
        kind = n < 2.0 ? 0.0 : 1.0; s = kind < 0.5 ? n : n - 33.0;
        h = beat(f); L = band(f); u = e * 1.8;
        p = strand(v, s, u, h);
        half_ = rad * (0.075 + 0.235 * abs(p.z)) * (1.0 + 0.5 * h) * 1.8;
        c = strandInk(v, s);
        k = mix(0.2, 1.0, smoothstep(-0.75, 0.45, p.z)) * (0.62 + 0.85 * L + 0.6 * h);
        vL0 = vec4(lineAt(0.0, v, s), lineAt(1.0, v, s), lineAt(2.0, v, s), lineAt(3.0, v, s));
        vL1 = vec4(lineAt(4.0, v, s), lineAt(5.0, v, s), lineAt(6.0, v, s), lineAt(7.0, v, s));
        vS.y = lineAt(8.0, v, s); vS.w = s;
    } else if (n < 28.0) {                               // rungs: a twig between the strands, its place is its pitch
        kind = 2.0; v = (n - 2.0 + 0.5) / 26.0 * T; f = v / T;
        h = beat(f); L = band(f);
        float a = ang(v, 0.0), x = 1.0 - 2.0 * mix(0.05, 0.95, t);
        half_ = rad * 0.5;
        p = vec3(rad * (1.0 + 0.13 * h) * cos(a) * x, (f - 0.5) * len + e * half_, sin(a) * x);
        c = mix(ink(0.62 + v * 0.23), ink(0.02 + v * 0.17), smoothstep(-1.0, 1.0, cos(a) * x));
        k = (0.3 + 1.25 * L) * mix(0.65, 1.0, smoothstep(-1.0, 0.6, p.z)) * smoothstep(0.02, 0.22, abs(cos(a)));
        step_ = 2.0 * rad * abs(cos(a));
    } else if (n < 33.0) {                               // curls: they unroll with the melody
        kind = 3.0; float i = n - 28.0;
        v = 0.18 + i * 0.56; f = v / T; s = 0.0;
        h = beat(f); p = strand(v, s, 0.0, h);
        float a = ang(v, s), open = clamp(mid, 0.0, 1.0), r0 = rad * (0.17 + 0.15 * open), dir = mod(i, 2.0) < 0.5 ? 1.0 : -1.0;
        half_ = rad * 0.026 * (1.0 - t) * (1.0 + open) + 3.0;
        float r = r0 * pow(max(0.0, 1.0 - t), 0.8), ps = PI * 0.85 + mix(2.15, 1.15, open) * 2.0 * PI * t;
        vec2 o = -vec2(cos(PI * 0.85), sin(PI * 0.85) * dir) * r0 + vec2(cos(ps), sin(ps) * dir) * (r + e * half_);
        p.xy += vec2(o.x * cos(a), o.y);
        c = ink(0.1 + cos(a) * 0.2 + v * 0.3);
        k = (0.5 + 0.8 * open) * mix(0.25, 1.0, smoothstep(-0.8, 0.4, p.z)) * smoothstep(0.1, 0.35, abs(cos(a)));
        L = rad * 0.02 * (1.0 - t) * (1.0 + open);
    } else {                                             // the thread: the beat runs along it
        kind = 4.0; h = beat(f);
        float a = v * 2.0 * PI / 1.35 + spin2 + 2.2, R = rad * 1.2, dx = -sin(a) * 2.0 * PI / 1.35 * R, dy = len / T, l = sqrt(dx * dx + dy * dy);
        half_ = rad * 0.17;
        p = vec3(R * cos(a) + e * half_ * dy / l, (f - 0.5) * len - e * half_ * dx / l, sin(a));
        c = thread.rgb; k = smoothstep(-0.75, 0.1, p.z); step_ = l;
    }
    g = wound(f, 0.5);
    vA = vec4(kind > 1.5 && kind < 2.5 ? t : kind == 3.0 ? t : v, u, 0.0, kind);
    vB = vec4(p.xy, p.z, g); vC = vec4(c, k); vD = vec4(L, h, half_, step_);
    gl_Position = qt_Matrix * vec4(place(p.xy), 0.0, 1.0);
}
