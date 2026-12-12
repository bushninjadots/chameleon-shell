#version 440
// ink-grains.vert — the Inkform grains on the GPU (the Canvas port of modules/inkfx/InkFx.js paint()).
// GridMesh (cols x 1): quad q owns vertex columns 2q and 2q+1; the cell between two quads is a connector the
// fragment shader discards. Every position is a closed-form function of the quad index and ms, so the CPU only
// updates ms/time per frame. Quads: 360 dust slots, 256 icon dots (16x16), 1200 rim grain slots, 128 splash
// (unused slots fold to nothing). Shared by WindowInk and DropInk.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;     // rgb + alpha (straight)
layout(location = 1) out vec2 vIconUV;    // icon texel for icon-coloured quads
layout(location = 2) out float vUseIcon;  // 1: colour from the icon texture
layout(location = 3) out float vCol;      // column, for the connector discard

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 rect;         // the window, item px
    vec4 area;         // where the dust starts
    vec2 orb;          // the orb / icon centre
    float orbR;
    float ms;          // elapsed ms
    float dur;         // effect length, ms
    float openFx;      // 1 open, 0 close
    float time;        // the orbs' living time, s
    float nHalf;       // rim grains per side
    float step_;       // rim spacing, px
    float nDust;
    float hasIcon;
    float original;    // the icon's own colours
    float cols;        // GridMesh columns (2 per quad)
    vec4 iconBox;      // the icon's opaque bounds in its 32 px texture: centre x, y, span (IconSampler)
    vec4 primary;
    vec4 secondary;
    vec4 textCol;
};

out gl_PerVertex { vec4 gl_Position; };

const float PI = 3.14159265;
const float DUST_MAX = 360.0;
const float ICON_N = 256.0;
const float GRAIN_MAX = 1200.0;
const float SPLASH_N = 128.0;

float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
// the engine's particle fields (InkformEngine.createParticles), hashed instead of a seeded stream
struct P { float a; float lane; float j; float s; float o; float spread; };
P particle(float n, float seed) {
    P p;
    p.a = h(n, seed + 1.0); p.lane = h(n, seed + 2.0) * 2.0 - 1.0;
    p.j = h(n, seed + 3.0) + h(n, seed + 4.0) + h(n, seed + 5.0) - 1.5;
    p.s = h(n, seed + 6.0); p.o = h(n, seed + 7.0);
    p.spread = mod(n, 7.0) < 0.5 ? 0.15 : 0.016;
    return p;
}
float contour(float a, float l, float t) {
    return 1.0 + 0.008 * sin(t * 0.24) + 0.024 * sin(3.0 * a + 0.8 + t * 0.13) + 0.020 * sin(5.0 * a + 2.0 - t * 0.10)
        + 0.011 * cos(9.0 * a + t * 0.18) + (0.016 + 0.009 * sin(4.0 * a)) * sin(7.0 * a + l * 3.0 + t * 0.28)
        + 0.009 * sin(13.0 * a + l * 4.0 - t * 0.15);
}
vec2 ringHome(P p, float R) {
    float a = 0.22 + p.a * 5.84 + 0.028 * sin(time * 0.24 + p.a * 7.0) + 0.014 * cos(time * 0.16 - p.lane * 2.5);
    float density = 0.62 + 0.34 * sin(a * 3.0 + 1.0) + 0.10 * sin(a * 11.0 - time * 0.14);
    float radius = R * (contour(a, p.lane, time) + p.lane * (0.07 + 0.13 * density) + p.j * p.spread);
    return orb + vec2(cos(a) * radius, sin(a) * radius * 0.94);
}
vec2 iconPx(float i) { float d = mod(i, ICON_N); return vec2(mod(d, 16.0), floor(d / 16.0)) * 2.0; }   // IconSampler's grid
vec2 iconUV(float i) { return (iconPx(i) + 0.5) / 32.0; }
vec2 iconPoint(float i, float bloom) {
    float d = mod(i, ICON_N), S = floor(orbR * 1.8 + 0.5);
    vec2 n = (iconPx(d) - iconBox.xy) / max(iconBox.z, 1.0);          // the icon's box fills -0.5..0.5
    float ang = d * 2.399963, far = 26.0 + mod(d * 7919.0, 37.0);
    float ea = 1.0 - pow(1.0 - bloom, 3.0), sc = 0.6 + 0.4 * ea;
    return orb + n * S * sc + vec2(cos(ang), sin(ang)) * far * (1.0 - ea) + vec2(0.5 * sin(time * 2.2 + d), 0.0);
}
float orbScale(float u) {
    if (u >= 1.0) return 0.0;
    if (openFx > 0.5) return u < 0.15 ? 1.0 - pow(1.0 - u / 0.15, 3.0) : u > 0.78 ? max(0.0, 1.0 - (u - 0.78) / 0.22) : 1.0;
    return u < 0.1 ? u / 0.1 : u > 0.7 ? max(0.0, 1.0 - (u - 0.7) / 0.3) : 1.0;
}
vec2 fly(vec2 o, vec2 tg, float v, float bend) {
    vec2 d = tg - o; float ln = max(length(d), 1.0);
    return o + d * v + vec2(-d.y, d.x) / ln * sin(PI * v) * bend;
}
vec2 rimPoint(float d, float dir) {
    float hw = rect.z / 2.0 + 1.0, cx = rect.x + rect.z / 2.0;
    if (d <= hw) return vec2(cx + dir * d, rect.y - 1.0);
    if (d <= hw + rect.w + 2.0) return vec2(cx + dir * hw, rect.y - 1.0 + (d - hw));
    return vec2(cx + dir * (hw - (d - hw - rect.w - 2.0)), rect.y + rect.w + 1.0);
}

void main() {
    float col = floor(qt_MultiTexCoord0.x * cols + 0.5);
    float q = floor(col / 2.0);
    vec2 corner = vec2(mod(col, 2.0), qt_MultiTexCoord0.y);
    vCol = col; vUseIcon = 0.0; vIconUV = vec2(0.0);

    float u = ms / max(dur, 1.0), t = ms * 1000.0 / max(dur, 1.0);
    float os = orbScale(u), R = orbR * max(0.2, os);
    bool icon = hasIcon > 0.5;
    vec2 pos = vec2(-100.0); float sz = 0.0; vec4 c = vec4(0.0);
    bool centred = true;

    if (q < DUST_MAX) {                                   // 1. ink dust pulled into the orb
        if (q < nDust && u < 1.0) {
            P p = particle(q, 11.0);
            vec2 start = area.xy + vec2(p.a, p.s) * area.zw;
            float v = (t - p.o * 260.0) / (360.0 + p.s * 220.0);
            if (v > 0.0 && v < 1.0) {
                if (openFx < 0.5) v = 1.0 - v;
                vec2 hm = icon ? iconPoint(q * 13.0, os) : ringHome(p, R);
                pos = fly(start, hm, v * v, (p.o - 0.5) * 160.0);
                float a = min(v * 4.0, (1.0 - v) * 3.0 + 0.2);
                c = p.o > 0.65 ? vec4(primary.rgb, 0.55 * a) : vec4(textCol.rgb, 0.42 * a);
                sz = 0.9 + p.s * 1.1; centred = false;
            }
        }
    } else if (q < DUST_MAX + ICON_N) {                   // 1b. the icon's dots
        float m = q - DUST_MAX;
        if (icon && os > 0.01) {
            pos = iconPoint(m, os); sz = 2.0;
            c = vec4(1.0, 1.0, 1.0, min(1.0, os * 1.2)); vUseIcon = 1.0; vIconUV = iconUV(m);
        }
    } else if (q < DUST_MAX + ICON_N + GRAIN_MAX) {       // 2. the rim's grains
        float g = q - DUST_MAX - ICON_N;
        if (g < nHalf * 2.0 && u < 1.0) {
            float i = floor(g / 2.0), dir = mod(g, 2.0) < 0.5 ? -1.0 : 1.0, order = i / max(nHalf, 1.0);
            P p = particle(g, 23.0);
            float delay = 140.0 + order * 430.0 + p.s * 40.0, flight = 230.0 + order * 120.0 + p.o * 60.0;
            float w = openFx > 0.5 ? clamp((t - delay) / flight, 0.0, 1.0) : 1.0 - clamp((t - (1.0 - order) * 260.0) / flight, 0.0, 1.0);
            if (w > 0.0) {
                float settle = openFx > 0.5 ? max(0.0, (u - 0.8) / 0.2) : 0.0;
                float ee = w * w * (3.0 - 2.0 * w);
                vec2 hm = icon ? iconPoint(g, os) : ringHome(p, R);
                pos = fly(hm, rimPoint(i * step_, dir), ee, (p.o - 0.5) * 120.0);
                bool landed = w >= 1.0;
                float al = (landed ? 0.95 : 0.3 + 0.65 * ee) * (1.0 - settle);
                if (icon && !landed) { vUseIcon = 2.0; vIconUV = iconUV(g); c = vec4(primary.rgb, al); }
                else c = vec4((landed || p.o > 0.7) ? primary.rgb : textCol.rgb, al);
                sz = landed ? 1.3 : 1.1 + p.s * 0.9;
            }
        }
    } else {                                              // 3. the bloom's splash: 56 drops + a dotted ring
        float k = q - DUST_MAX - ICON_N - GRAIN_MAX;
        float sp = openFx > 0.5 ? u / 0.3 : -1.0;
        if (sp > 0.0 && sp < 1.0) {
            float es = 1.0 - pow(1.0 - sp, 3.0);
            if (k < 56.0) {
                float ang = k / 56.0 * 2.0 * PI + mod(k, 3.0) * 0.11;
                float r = orbR * 0.85 + (0.55 + mod(k * 37.0, 10.0) / 10.0) * es * orbR * 2.4;
                pos = orb + vec2(cos(ang), sin(ang)) * r; sz = 2.2; centred = false;
                c = vec4(primary.rgb, (1.0 - sp) * 0.9);
            } else {
                float ang = (k - 56.0) / 72.0 * 2.0 * PI, r = orbR * (0.9 + 2.4 * es);
                pos = orb + vec2(cos(ang), sin(ang)) * r; sz = 1.2;
                c = vec4(primary.rgb, (1.0 - sp) * 0.5);
            }
        }
    }
    vColor = c;
    vec2 at = centred ? pos + (corner - 0.5) * sz : pos + corner * sz;
    gl_Position = qt_Matrix * vec4(at, 0.0, 1.0);
}
