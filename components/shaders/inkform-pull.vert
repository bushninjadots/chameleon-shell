#version 440
#extension GL_GOOGLE_include_directive : require
// inkform-pull.vert — words and lines torn off the screen behind the Inkform launcher (modules/launcher/InkformPull.qml).
// 96 pieces in 8 waves; each is a patch of the picture of the screen, found where something is written or drawn, and has two
// quads: the first covers the place it was taken from, the second is the piece on its way into the ring. It is upright and
// readable as it lifts, then is stretched along its path and becomes ink; one in four circles in the ring for a while, still
// to be read. When the launcher closes they go back the way they came, or gather and pour into the window of a started app.
// All of it follows from the clock, the waves' starts and `going`.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 vUv;        // in the picture
layout(location = 1) out vec2 vIn;        // in the patch, 0..1
layout(location = 2) out vec4 vPaper;     // what lies behind the writing; a: how much of the quad shows
layout(location = 3) out vec2 vInk;       // 0 as on the screen .. 1 ink; 1 for the cover of the place it left
layout(location = 4) out vec2 vAt;        // px in the window

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // s
    vec2 res;           // the window, px
    vec4 view;          // the window in the picture: origin, size (0..1)
    vec2 ringC;
    float ringR;
    float holes;        // 1: cover the places the pieces were taken from (nothing dims the screen)
    vec4 startsA;       // when each wave began, s (-100: never)
    vec4 startsB;
    vec4 keep;          // x, y, w, h, px: the results; no piece starts there, and they fade over it
    vec4 quiet;         // the query: the pieces in the ring fade there
    vec4 nearby;        // the window in use (w 0: none): most pieces are taken there
    vec4 goal;          // the window they pour into
    vec4 going;         // 0..1 each: back home, gathered in the ring, poured into goal, dried up
    vec4 ink;
    vec4 tint;
    float cols;
};
layout(binding = 1) uniform sampler2D shot;
out gl_PerVertex { vec4 gl_Position; };
#include "grain.glsl"

const float PI = 3.14159265;
float hash(float n) { return fract(sin(n * 127.1 + 11.7) * 43758.5453); }
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec2 uvOf(vec2 px) { return view.xy + clamp(px / res, 0.0, 1.0) * view.zw; }
vec3 look(vec2 px, float lod) { return textureLod(shot, uvOf(px), lod).rgb; }

// turn a patch from upright towards its path, the short way round, so writing is never upside down
vec2 rotateTo(vec2 p, vec2 dir, float k) {
    float a = atan(dir.y, dir.x);
    if (a > PI * 0.5) a -= PI; else if (a < -PI * 0.5) a += PI;
    a *= k;
    return vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
}
// how much is written in a patch: contrast along its middle, less what its upper and lower edge would cut through
float detail(vec2 c, vec2 half_) {
    float lo = 1.0, hi = 0.0, el = 1.0, eh = 0.0;
    for (int i = 0; i < 9; i++) {
        float x = (float(i) / 4.0 - 1.0) * half_.x * 0.86;
        float m = luma(look(c + vec2(x, (mod(float(i), 3.0) - 1.0) * half_.y * 0.22), 0.0));
        lo = min(lo, m); hi = max(hi, m);
        float e = luma(look(c + vec2(x, mod(float(i), 2.0) < 0.5 ? half_.y : -half_.y), 0.0));
        el = min(el, e); eh = max(eh, e);
    }
    return (hi - lo) - 0.55 * (eh - el);
}

void main() {
    float col = floor(qt_MultiTexCoord0.x * cols + 0.5), q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y);
    float id = floor(q / 2.0);
    bool cover = mod(q, 2.0) < 0.5;
    int w = int(mod(id, 8.0));
    float start = w < 4 ? startsA[w] : startsB[w - 4];
    float seed = id * 3.17 + fract(start * 0.731) * 91.0;
    float life = 1.9 + 1.0 * hash(seed + 1.0), age = t - start - 0.55 * hash(seed + 2.0), u = min(1.0, age / life);
    float round_ = max(0.0, age - life), rounds = 2.0 + 1.3 * hash(seed + 8.0);     // s in the ring, and how long it stays
    bool landed = u >= 1.0, trace = mod(floor(id / 8.0), 4.0) < 0.5, stays = w < 4;
    float hold = going.y, back = clamp((going.x - 0.20 * hash(seed + 9.0)) / 0.80, 0.0, 1.0);

    vUv = vec2(0.0); vIn = corner; vPaper = vec4(0.0); vInk = vec2(0.0); vAt = vec2(-9999.0);
    gl_Position = qt_Matrix * vec4(-9999.0, -9999.0, 0.0, 1.0);
    if (start < -50.0 || age <= 0.0) return;
    if (cover && (holes < 0.5 || (landed && !stays) || hold >= 1.0)) return;
    if (!cover && landed && going.x <= 0.0 && hold <= 0.0 && (!trace || round_ > rounds)) return;

    // look at a few places around the ring, first in the window in use, and take the one with the most on it
    vec2 half_ = vec2(20.0 + 34.0 * hash(seed + 3.0), 10.0 + 3.0 * hash(seed + 4.0)), from = vec2(0.0);
    float best = -1.0;
    for (int i = 0; i < 14; i++) {
        float k = seed + 10.0 + float(i) * 2.3;
        float a = 2.0 * PI * hash(k), d = ringR * mix(1.45, 4.6, hash(k + 0.7));
        vec2 c = ringC + vec2(cos(a) * d, sin(a) * d * 0.72);
        bool near = i < 10 && nearby.z > 1.0;
        if (near) c = nearby.xy + vec2(hash(k), hash(k + 0.7)) * nearby.zw;
        if (c.x < half_.x + 4.0 || c.y < half_.y + 4.0 || c.x > res.x - half_.x - 4.0 || c.y > res.y - half_.y - 4.0) continue;
        if (c.x > keep.x - half_.x && c.x < keep.x + keep.z + half_.x && c.y > keep.y - half_.y && c.y < keep.y + keep.w + half_.y) continue;
        if (length((c - ringC) * vec2(1.0, 1.06)) < ringR * 1.35 + half_.x) continue;
        float s = detail(c, half_);
        if (near) s *= 1.7;
        if (s > best) { best = s; from = c; }
    }
    if (best < 0.10) return;                                          // nothing there: the dust does the plain places

    // the paper: of sixteen places in the patch, the colour that is closest to all the others
    vec3 taps[16]; vec3 paper = vec3(0.0); float least = 1e9, fine = 0.0;
    for (int i = 0; i < 16; i++) {
        vec2 p = from + vec2(hash(float(i) + 0.3) * 2.0 - 1.0, hash(float(i) + 7.9) * 2.0 - 1.0) * half_;
        taps[i] = look(p, 0.0); fine += distance(taps[i], look(p, 2.0));
    }
    for (int i = 0; i < 16; i++) {
        float sum = 0.0;
        for (int j = 0; j < 16; j++) sum += min(distance(taps[i], taps[j]), 0.14);
        if (sum < least) { least = sum; paper = taps[i]; }
    }

    vec2 local = (corner * 2.0 - 1.0) * half_, at;
    vUv = uvOf(from + local);
    if (cover) {
        // the place of a word stays empty until it is given back; that of a bit of a picture fills again, or it would be a blot
        float stay = stays ? smoothstep(0.02, 0.05, fine / 16.0) : 0.0;
        at = from + local;
        vPaper = vec4(paper, smoothstep(0.02, 0.09, u) * mix(1.0 - smoothstep(0.80, 1.0, u), 1.0, stay) * (1.0 - smoothstep(0.0, 0.4, hold)));
        vInk = vec2(0.0, 1.0);
    } else {
        // it peels off, hangs for a moment, then falls inwards on a curve, faster and faster, and comes to rest in the ring
        float go = clamp((u - 0.16) / 0.84, 0.0, 1.0), home = 1.0 - back * back * (3.0 - 2.0 * back);
        float e = smoothstep(0.0, 1.0, pow(go, 1.45)) * home, e2 = min(1.0, e + 0.012);
        vec2 r0 = from - ringC;
        float len0 = length(r0), turn = (hash(seed + 5.0) < 0.5 ? -1.0 : 1.0) * (0.35 + 0.65 * hash(seed + 6.0));
        float a0 = atan(r0.y, r0.x), end = ringR * (trace ? 1.18 + 0.20 * hash(seed + 7.0) : 0.98), rest = smoothstep(0.86, 1.0, e);
        float spin = 0.30 * round_ * home;
        float a1 = a0 + turn * e + spin, a2 = a0 + turn * e2 + spin, l1 = mix(len0, end, e), l2 = mix(len0, end, e2);
        vec2 p1 = ringC + vec2(cos(a1), sin(a1)) * l1, p2 = ringC + vec2(cos(a2), sin(a2)) * l2;
        vec2 round2 = vec2(-sin(a1), cos(a1)) * sign(turn), way = normalize(p2 - p1 + vec2(1e-4, 0.0));
        float pullT = smoothstep(0.10, 0.85, e), drawn = pullT * (1.0 - (trace ? 0.90 : 0.55) * rest), inkT = smoothstep(0.12, 0.80, e);
        vec2 dir = normalize(mix(way, round2, rest) + vec2(0.0, 1e-4));
        float size = mix(1.0, mix(0.42, trace ? 0.74 : 0.42, rest), pullT);
        float show = landed ? max(trace ? 1.0 - smoothstep(0.55, 1.0, round_ / rounds) : 0.0, max(hold, smoothstep(0.0, 0.10, going.x)))
                            : smoothstep(0.0, 0.05, u) * (trace ? 1.0 : 1.0 - smoothstep(0.94, 1.0, e) * (1.0 - max(hold, step(0.0001, going.x))));
        if (trace) inkT *= 1.0 - 0.45 * rest * (1.0 - hold);
        if (going.z > 0.0) {                                          // into the new window, each to a place of its own
            float g = clamp((going.z - 0.30 * hash(seed + 11.0)) / 0.70, 0.0, 1.0), f = g * g * (3.0 - 2.0 * g);
            vec2 to = goal.xy + (0.08 + 0.84 * vec2(hash(seed + 12.0), hash(seed + 13.0))) * goal.zw, d = to - p1;
            vec2 side = vec2(-d.y, d.x) * 0.22 * (hash(seed + 14.0) - 0.5);
            dir = normalize(mix(dir, normalize(d + side * cos(PI * f) * PI + 1e-3), smoothstep(0.0, 0.25, g)) + 1e-4);
            p1 += d * f + side * sin(PI * f);
            drawn = max(drawn, sin(PI * min(1.0, f * 1.15)) * 1.5 * step(f, 0.87));
            show *= 1.0 - smoothstep(0.62, 1.0, g);
        }
        float lift = smoothstep(0.0, 0.14, u) * (1.0 - e) * (1.0 - smoothstep(0.75, 1.0, back));
        vec2 s = local * (1.0 + 0.10 * lift) * size;
        // in the ring the writing follows the curve, but stays upright at its sides, where it would flip over
        s = rotateTo(s, dir, pullT * mix(1.0, smoothstep(0.0, 0.55, abs(dir.x)), rest * (1.0 - step(0.0001, going.z))));
        s += dir * dot(s, dir) * 1.9 * drawn;                         // drawn out along the way
        s -= vec2(-dir.y, dir.x) * dot(s, vec2(-dir.y, dir.x)) * 0.35 * drawn;
        // the near end is drawn in first
        s += dir * max(0.0, dot(normalize(local + 1e-4), dir)) * 26.0 * smoothstep(0.0, 0.35, go) * (1.0 - pullT) * home * step(back, 0.0);
        at = p1 + s + vec2(0.0, -5.0 * lift);
        vPaper = vec4(paper, show);
        vInk = vec2(inkT, 0.0);
    }
    vAt = at;
    gl_Position = qt_Matrix * vec4(at, 0.0, 1.0);
}
