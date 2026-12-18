#version 440
// koi-pond.frag — the Koi pond wallpaper drawn on the GPU (KoiGpuView.qml). Port of ASCII Koi by pursurer
// (https://github.com/pursurer/ascii-koi, MIT; see LICENSE-ascii-koi), technique informed by stackedlol/ascii-sharks (MIT).
// The worker (KoiWorker.mjs + KoiGpu.mjs) only simulates and sends each koi's spine; every character cell is worked
// out here, the same way KoiRaster.mjs does it on the CPU for the software-renderer fallback: the nearest point on the
// spine, classify() into body / fin / eye / ridge / barbel, the markings from a lookup table, light from the upper left,
// a glint where the caustic net crosses a koi's back, a shadow on the pond floor. Under them the water: the caustic
// net and sparks (KoiScene.waterStep), rings spreading from a dip (KoiRaster.ringAt). Wake and drops come per cell in the
// overlay texture (KoiScene.encode).
// Build: /usr/lib/qt6/bin/qsb --glsl "300 es,150,330" --hlsl 50 --msl 12 -o koi-pond.frag.qsb koi-pond.frag
// (GLSL 150+: the hash needs unsigned integers; tools/pen-wall-check.mjs checks the .qsb is fresh).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 view;      // pond w, h (px), cell w, h (px)
    vec4 grid;      // cols, rows, koi count, simulation time (s)
    vec4 look;      // dark (0 / 1), tile inset (px), LUT rows per koi, LUT rows in all
    vec4 waterC;    // colours as rgb 0..1
    vec4 inkC;
    vec4 shadeC;
    vec4 eyeC;
    mat4 sc0; mat4 sc1; mat4 sc2; mat4 sc3;   // colour schemes, rows: red, white, black, fin
    mat4 r0; mat4 r1; mat4 r2; mat4 r3;       // ring echoes, rows: x, y, radius, alpha (< 0: dots; 0: none)
    mat4 k0a; mat4 k0b;
    mat4 k1a; mat4 k1b;
    mat4 k2a; mat4 k2b;
    mat4 k3a; mat4 k3b;
    mat4 k4a; mat4 k4b;
    mat4 k5a; mat4 k5b;
    mat4 k6a; mat4 k6b;
    mat4 k7a; mat4 k7b;
    mat4 k8a; mat4 k8b;
    mat4 k9a; mat4 k9b;
    mat4 k10a; mat4 k10b;
    mat4 k11a; mat4 k11b;
    mat4 k12a; mat4 k12b;
    mat4 k13a; mat4 k13b;
    mat4 k14a; mat4 k14b;
    mat4 k15a; mat4 k15b;
    mat4 k16a; mat4 k16b;
    mat4 k17a; mat4 k17b;
    mat4 k18a; mat4 k18b;
    mat4 k19a; mat4 k19b;
    mat4 k20a; mat4 k20b;
    mat4 k21a; mat4 k21b;
    mat4 k22a; mat4 k22b;
    mat4 k23a; mat4 k23b;
};
layout(binding = 1) uniform sampler2D atlas;     // the 16 glyphs (KoiPaint.GLYPHS), white, one row of cells
layout(binding = 2) uniform sampler2D skinLut;   // markings per koi: r = red, g = black (KoiGpu.lut)
layout(binding = 3) uniform sampler2D overlay;   // per cell: r = glyph × 8 (+128 over a koi), g = alpha × 10, b = shade × 10

mat4 ka(int i) { switch (i) { case 0: return k0a; case 1: return k1a; case 2: return k2a; case 3: return k3a; case 4: return k4a; case 5: return k5a; case 6: return k6a; case 7: return k7a; case 8: return k8a; case 9: return k9a; case 10: return k10a; case 11: return k11a; case 12: return k12a; case 13: return k13a; case 14: return k14a; case 15: return k15a; case 16: return k16a; case 17: return k17a; case 18: return k18a; case 19: return k19a; case 20: return k20a; case 21: return k21a; case 22: return k22a; case 23: return k23a; } return k0a; }
mat4 kb(int i) { switch (i) { case 0: return k0b; case 1: return k1b; case 2: return k2b; case 3: return k3b; case 4: return k4b; case 5: return k5b; case 6: return k6b; case 7: return k7b; case 8: return k8b; case 9: return k9b; case 10: return k10b; case 11: return k11b; case 12: return k12b; case 13: return k13b; case 14: return k14b; case 15: return k15b; case 16: return k16b; case 17: return k17b; case 18: return k18b; case 19: return k19b; case 20: return k20b; case 21: return k21b; case 22: return k22b; case 23: return k23b; } return k0b; }
mat4 ringSet(int i) { return i == 0 ? r0 : i == 1 ? r1 : i == 2 ? r2 : r3; }
mat4 scheme(int i) { return i == 0 ? sc0 : i == 1 ? sc1 : i == 2 ? sc2 : sc3; }

const float BODY_END = 0.76;
float sstep(float a, float b, float x) { float k = clamp((x - a) / (b - a), 0.0, 1.0); return k * k * (3.0 - 2.0 * k); }
float halfW(float s) {
    s = clamp(s, 0.0, 1.0);
    return s < 0.1 ? 0.118 * pow(max(sin(s / 0.1 * 1.5707963), 1e-6), 0.6)
         : s < 0.3 ? 0.118 + 0.02 * sstep(0.1, 0.3, s)
         : 0.03 + 0.108 * (1.0 - sstep(0.3, BODY_END, s));
}
float tailW(float s) { return 0.028 + 0.165 * pow(max(sstep(0.72, 1.0, clamp(s, 0.0, 1.0)), 1e-6), 0.85); }

// KoiMath.h2 and the caustic net (two drifting 128-lattice noise fields)
float h2(int a, int b) {
    uint x = (uint(a) * 0x27d4eb2du) ^ (uint(b) * 0x165667b1u);
    x = (x ^ (x >> 15u)) * 0x85ebca6bu; x ^= x >> 13u; x *= 0xc2b2ae35u;
    return float(x ^ (x >> 16u)) / 4294967296.0;
}
float lat(int seed, int x, int y) { return h2((x & 127) + seed * 131, y & 127); }
float noise(int seed, vec2 p) {
    vec2 i = floor(p), f = p - i, u = f * f * (3.0 - 2.0 * f);
    int x = int(i.x), y = int(i.y);
    float a = lat(seed, x, y), b = lat(seed, x + 1, y), c = lat(seed, x, y + 1), d = lat(seed, x + 1, y + 1);
    float top = a + (b - a) * u.x;
    return top + (c + (d - c) * u.x - top) * u.y;
}
float caus(vec2 p, float t) {
    return 1.0 - min(1.0, abs(noise(7, vec2(p.x / 46.0 + t * 0.21, p.y / 46.0 - t * 0.13))
                            - noise(11, vec2(p.x / 39.0 - t * 0.17, p.y / 52.0 + t * 0.19))) * 5.5);
}
float aq(float a) { return floor(clamp(a, 0.0, 1.0) * 24.0 + 0.5) / 24.0; }

// glyph columns in the atlas
const int G_DOT = 14, G_O = 9, G_STAR = 5, G_DASH = 2, G_TILDE = 10;
int lineGlyph(vec2 d) {
    float l = max(length(d), 1e-6);
    return abs(d.y) < 0.38 * l ? 2 : abs(d.x) < 0.38 * l ? 11 : d.x * d.y > 0.0 ? 13 : 12;
}

// one koi, loaded per use
vec2 PT[10];
float ARC[10];
float arcTotal;
// the last nearest(): arc position, distance, sign, tangent, beyond the tail / ahead of the snout, sideways
float nS, nD, nSign, nPast, nAhead, nLat;
vec2 nT;
void nearest(vec2 P) {
    float best = 1e20;
    for (int n = 0; n < 9; n++) {
        vec2 a = PT[n], s = PT[n + 1] - a;
        float len2 = dot(s, s);
        if (len2 <= 0.0) len2 = 1.0;
        float raw = dot(P - a, s) / len2, u = clamp(raw, 0.0, 1.0);
        vec2 e = P - a - s * u;
        float d2 = dot(e, e);
        if (d2 < best) {
            float len = sqrt(len2), cr = s.x * (P.y - a.y) - s.y * (P.x - a.x);
            best = d2; nS = (ARC[n] + u * len) / arcTotal; nSign = cr >= 0.0 ? 1.0 : -1.0;
            nPast = n == 8 ? max(0.0, raw - 1.0) * len : 0.0;
            nAhead = n == 0 ? max(0.0, -raw) * len : 0.0;
            nLat = abs(cr) / len; nT = s / len;
        }
    }
    nD = sqrt(best);
}
// KoiMath.classify: kind 0 none, 1 body, 2 fin, 3 eye, 4 ridge, 5 barbel
int hKind; float hAcross, hRs, hRa;
bool fin(float s, float a, float root, float ra, float ca, float sa, float reach, float width) {
    float ds = s - root, da = a - ra;
    float along = ds * ca + da * sa - reach, perp = -ds * sa + da * ca;
    if ((along / reach) * (along / reach) + (perp / width) * (perp / width) > 1.0) return false;
    hKind = 2; hRs = ds; hRa = da;
    return true;
}
bool classify(float s, float a, float past, float flare, float ahead, float lateral) {
    hKind = 0; hAcross = 1.0; hRs = 1.0; hRa = 0.0;
    if (ahead > 0.0) {
        if (ahead < 0.05 && abs(lateral - (0.042 + ahead * 0.75)) < 0.015) { hKind = 5; return true; }
        return false;
    }
    float w = halfW(s);
    if (s <= BODY_END && a <= w) {
        hAcross = a / w;
        hKind = s > 0.056 && s < 0.084 && hAcross > 0.5 && hAcross < 0.78 ? 3 : s > 0.3 && s < 0.6 && hAcross < 0.13 ? 4 : 1;
        return true;
    }
    if (s > 0.7 && past <= 0.0) {
        float tw = tailW(s) * flare;
        if (a <= tw && s <= 0.88 + 0.12 * (a / tw)) { hKind = 2; hRs = 1.0; hRa = (a / tw) * 0.8; return true; }
    }
    float ang = 0.9 + 0.45 * (flare - 1.0);
    return fin(s, a, 0.2, 0.1088, cos(ang), sin(ang), 0.07 * flare, 0.038)
        || fin(s, a, 0.47, halfW(0.47) * 0.85, 0.7316889, 0.6816388, 0.038, 0.019);
}
// sample the koi at P: kind, how much of the cell it covers (false = not on this koi)
bool sampleKoi(vec2 P, float L, float flareL, float flareR, float halfCell, out int kind, out float across, out float cover) {
    nearest(P);
    bool got = classify(nS, nD / L, nPast / L, nSign > 0.0 ? flareL : flareR, nAhead / L, nLat / L);
    kind = hKind; across = hAcross; cover = 1.0;
    if (got) {
        if (kind == 1 || kind == 4) cover = clamp(0.5 + (halfW(nS) * L - nD) / (halfCell * 2.0), 0.2, 1.0);
        else if (kind == 2) cover = 0.8;
    } else {
        // just outside the body: a faint edge cell
        float o = nD - halfW(nS) * L;
        if (nS <= BODY_END && nS > 0.02 && o < halfCell) { got = true; kind = 1; across = 1.0; cover = clamp(0.45 - o / (halfCell * 2.2), 0.2, 0.45); }
    }
    return got;
}
void load(mat4 A, mat4 B) {
    A = transpose(A); B = transpose(B);
    PT[0] = A[0].xy; PT[1] = A[0].zw; PT[2] = A[1].xy; PT[3] = A[1].zw;
    PT[4] = A[2].xy; PT[5] = A[2].zw; PT[6] = A[3].xy; PT[7] = A[3].zw;
    PT[8] = B[0].xy; PT[9] = B[0].zw;
    ARC[0] = 0.0;
    for (int n = 1; n < 10; n++) ARC[n] = ARC[n - 1] + length(PT[n] - PT[n - 1]);
    arcTotal = ARC[9] > 0.0 ? ARC[9] : 1.0;
}
bool inBox(vec4 b, vec2 p) { return p.x >= b.x && p.y >= b.y && p.x <= b.z && p.y <= b.w; }

// the glyph's coverage at this pixel (atlas alpha)
float glyphMask(int g, vec2 inCell) {
    vec2 uv = vec2((float(g) * view.z + inCell.x) / (16.0 * view.z), inCell.y / view.w);
    return texture(atlas, uv).a;
}
// how much of this pixel the inset tile covers
float tileCover(vec2 inCell, float gap, vec2 pw) {
    vec2 lo = max(inCell - pw * 0.5, vec2(gap)), hi = min(inCell + pw * 0.5, view.zw - gap);
    vec2 c = clamp(hi - lo, 0.0, 1.0) / pw;
    return clamp(c.x, 0.0, 1.0) * clamp(c.y, 0.0, 1.0);
}

void main() {
    vec2 px = qt_TexCoord0 * view.xy, cell = view.zw;
    vec2 pw = max(fwidth(px), vec2(1e-3));
    vec2 cr = floor(px / cell), ctr = (cr + 0.5) * cell, inCell = px - cr * cell;
    float t = grid.w, dark = look.x, halfCell = cell.x * 0.45;
    int cnt = int(grid.z + 0.5);

    // the water: caustic net and sparks, in ink
    vec3 col = waterC.rgb;
    float cl = caus(ctr, t), wa = 0.0;
    int wg = G_DOT;
    if (cl > 0.8) { wa = (cl - 0.8) * 1.3; wg = cl > 0.94 ? G_TILDE : cl > 0.87 ? G_DASH : G_DOT; }
    else { float h = h2(int(cr.x), int(cr.y)); if (h < 0.022) wa = 0.1 + 0.12 * (0.5 + 0.5 * sin(t * 0.9 + h * 900.0)); }
    wa = aq(wa);
    if (wa > 0.0) col = mix(col, inkC.rgb, wa * glyphMask(wg, inCell));

    // the koi, deepest first: a shallower one's tile / glyph replaces a deeper one's; shadows take the strongest
    float shade = 0.0, tA = 0.0, gA = 0.0;
    vec3 tileC = vec3(0.0), gC = vec3(0.0);
    int g = 0;
    for (int i = 0; i < 24; i++) {
        if (i >= cnt) break;
        mat4 B = transpose(kb(i));
        vec4 p1 = B[1], box = B[2], m2 = B[3];
        float depth = m2.x;
        vec2 sd = vec2(1.0 + floor(depth * 2.0 + 0.5), 1.0 + floor(depth + 0.5));
        vec2 src = ctr - sd * cell;
        bool here = inBox(box, ctr), under = m2.y > 0.0 && inBox(box, src);
        if (!here && !under) continue;
        load(ka(i), kb(i));
        float L = p1.x, alphaBase = p1.w;
        int kind; float across, cover;
        if (under && sampleKoi(src, L, p1.y, p1.z, halfCell, kind, across, cover) && kind != 2 && kind != 5 && cover >= 0.6)
            shade = max(shade, m2.y);
        if (!here || !sampleKoi(ctr, L, p1.y, p1.z, halfCell, kind, across, cover)) continue;
        mat4 S = transpose(scheme(int(m2.z + 0.5)));
        vec3 white = S[1].rgb, fin = S[3].rgb;
        float side = nSign, tx = nT.x, ty = nT.y;
        if (kind == 5) {
            g = lineGlyph(nT); gC = fin; gA = 0.7 * alphaBase;
        } else if (kind == 2) {
            vec2 fn = vec2(-ty, tx) * side;
            g = lineGlyph(hRs * nT + hRa * fn);
            tileC = fin; tA = (dark > 0.5 ? 0.26 : 0.42) * alphaBase * cover;
            gC = min(fin * (dark > 0.5 ? 1.1 : 0.8), 1.0); gA = (dark > 0.5 ? 0.55 : 0.6) * alphaBase;
        } else {
            float nz = sqrt(1.0 - min(1.0, across * across)), gl = 0.0;
            if (nz > 0.2) {
                float c2 = caus(ctr, t);
                if (c2 > 0.62) { c2 = c2 > 0.96 ? 1.0 : (c2 - 0.62) / 0.34; gl = c2 * c2 * (3.0 - 2.0 * c2) * nz; }
            }
            float lit = clamp(0.76 + 0.26 * nz + 0.2 * across * side * (-ty * -0.6 + tx * -0.8) + 0.3 * gl, 0.62, 1.34);
            // markings: 0 white, 1 red, 2 black, 3 the eye
            int sk = 0;
            if (kind == 3) sk = 3;
            else if (across <= 0.9 && nS <= 0.74) {
                float vn = nD * side / L, row = floor((vn + 0.14) / 0.28 * look.z);
                if (row >= 0.0 && row < look.z) {
                    vec4 m = texture(skinLut, vec2((floor(nS / 0.74 * 128.0) + 0.5) / 128.0, (m2.w * look.z + row + 0.5) / look.w));
                    sk = m.g > 0.5 ? 2 : m.r > 0.5 ? 1 : 0;
                }
            }
            vec3 base = sk == 3 ? eyeC.rgb : sk == 1 ? S[0].rgb : sk == 2 ? S[2].rgb : white;
            float gk = sk == 3 ? 1.0 : sk == 0 ? (dark > 0.5 ? 0.55 : 0.5) : (dark > 0.5 ? 1.35 : 0.5);
            float stp = floor(lit * 16.0 + 0.5);
            tileC = min(base * stp / 16.0, 1.0); tA = (cover >= 0.6 ? 1.0 : cover * 1.4) * alphaBase;
            if (kind == 3) { g = G_O; gC = white; gA = 0.95 * alphaBase; }
            else {
                int idx = clamp(1 + int(floor((1.08 - stp / 16.0) / 0.46 * 6.0 + 0.5)) + (kind == 4 ? 2 : 0), 1, 9);
                g = idx - 1; gC = min(base * gk, 1.0); gA = 0.62 * alphaBase;
                if (gl > 0.5 && kind != 4) { g = G_STAR; gC = mix(base, vec3(1.0), 0.75); gA = (0.45 + 0.4 * gl) * alphaBase; }
            }
        }
    }

    // rings: the strongest echo whose band holds this cell's centre
    float ra = 0.0;
    int rg = G_DOT;
    for (int j = 0; j < 4; j++) {
        mat4 R = transpose(ringSet(j));
        for (int e = 0; e < 4; e++) {
            vec4 q = R[e];
            if (q.w == 0.0) continue;
            vec2 d = ctr - q.xy;
            if (abs(length(d) - q.z) > cell.x * 0.62 || abs(q.w) <= ra) continue;
            ra = abs(q.w); rg = q.w < 0.0 ? G_DOT : lineGlyph(vec2(-d.y, d.x));
        }
    }
    ra = aq(ra);
    // wake and drops (KoiScene.encode): on open water (the stronger of a ring and the wake), a drop also over a koi
    vec4 o = texture(overlay, (cr + 0.5) / grid.xy);
    float code = floor(o.r * 255.0 / 8.0 + 0.5), oa = o.a > 0.0 ? floor(o.g * 255.0 / 10.0 + 0.5) / 24.0 : 0.0;
    if (o.a > 0.0) shade = max(shade, floor(o.b * 255.0 / 10.0 + 0.5) / 24.0);
    if (oa > 0.0 && code >= 16.0) { g = int(mod(code, 16.0)); gC = inkC.rgb; gA = oa; }
    else if (tA <= 0.0 && gA <= 0.0 && max(oa, ra) > 0.0) { g = ra > oa ? rg : int(mod(code, 16.0)); gC = inkC.rgb; gA = max(oa, ra); }

    if (shade > 0.0) col = mix(col, shadeC.rgb, aq(shade));
    if (tA > 0.0) col = mix(col, tileC, aq(tA) * tileCover(inCell, look.y, pw));
    if (gA > 0.0) col = mix(col, gC, aq(gA) * glyphMask(g, inCell));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
