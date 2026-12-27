#version 440
#extension GL_GOOGLE_include_directive : require
// inkform-field.vert — the Inkform launcher's whole field in one draw (InkformGpuField): the C-ring's 64 drifting
// arcs, the tendrils to the result rows with their travelling dots, the 1450 ink particles (wallpaper dust pulled
// into the ring; ring / typed-word / icon grains morphing between shapes) and the dust's motion trails.
// GridMesh (cols x 1): quad q owns vertex columns 2q and 2q+1; the cell between two quads is a connector the
// fragment shader discards. Everything is a closed-form function of the clock and the pointer, so the CPU only
// writes uniforms per frame; per-particle data (seeds, morph origin / target, icon colour) comes from a small
// texture InkformGpuField writes once per morph (5 texels per particle, 32 particles per row).
// The pointer push is a displacement field (the cursor plus a slower wake), evaluated every frame at the panel's rate.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;     // rgb + straight alpha
layout(location = 2) out vec2 vAA;        // lines: px across the line, half its width
layout(location = 3) out vec4 vShape;     // grains: px along / across the grain, its half-axes (lines: 0)

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    vec2 ringC;
    float ringR;
    float t;           // the field's living time, s (0 when still)
    float live;
    float reduced;
    float formed;      // a typed word holds the grains
    float hasIcon;     // the active item's icon holds some of them
    float elapsed;     // ms since the last morph
    float dropDust;    // on battery: half the dust sits out
    float mStr;        // pointer strength 0..1
    float wakeStr;     // the wake's strength
    float hasBg;
    float cols;
    vec2 mouse;
    vec2 wake;         // a slower follower of the pointer
    vec2 mvel;         // pointer velocity, px per 1/60 s
    vec2 streamFrom;   // where the tendrils start
    vec4 rowsA;        // row centres 0..3
    vec4 rowsB;        // row centres 4, 5, row count, selected row
    float focusY;
    float rowStartX;
    vec4 textCol;
    vec4 primary;
    vec4 secondary;
    vec4 tertiary;
    vec4 accent;
    vec4 idleCol;
    float soak;        // 1: bgTex is the screen behind the launcher, and the ink is made from it
    float slow;        // 1: the grains gather from all over the screen, as it opens
};
layout(binding = 1) uniform sampler2D pdata;
layout(binding = 2) uniform sampler2D bgTex;

out gl_PerVertex { vec4 gl_Position; };

const float PI = 3.14159265;
const float Q_TEND = 1024.0;    // 64 arcs x 16 segments
const float Q_TDOT = 1984.0;    // + 48 tendril slots x 20 segments
const float Q_PART = 2032.0;    // + 48 tendril dots
const float Q_TRAIL = 3482.0;   // + 1450 particles; then 363 dust trails
const float DW = 160.0;
const float DH = 46.0;

vec4 tx(float i, float k) {
    float c = mod(i, 32.0) * 5.0 + k, r = floor(i / 32.0);
    return textureLod(pdata, vec2((c + 0.5) / DW, (r + 0.5) / DH), 0.0);
}
struct P { float a; float lane; float j; float s; float o; float spread; };
P params(float i) {
    vec4 x = tx(i, 0.0), y = tx(i, 1.0);
    P p;
    p.a = x.r; p.lane = x.g * 2.0 - 1.0; p.j = x.b * 3.0 - 1.5;
    p.s = y.r; p.o = y.g; p.spread = y.b > 0.5 ? 0.15 : 0.016;
    return p;
}
vec2 unpackXY(vec4 c) {
    vec3 b = floor(c.rgb * 255.0 + 0.5);
    return vec2(b.r * 16.0 + floor(b.g / 16.0), mod(b.g, 16.0) * 256.0 + b.b) - 512.0;
}
float contour(float a, float l) {
    return 1.0 + 0.008 * sin(t * 0.24) + 0.024 * sin(3.0 * a + 0.8 + t * 0.13) + 0.020 * sin(5.0 * a + 2.0 - t * 0.10)
        + 0.011 * cos(9.0 * a + t * 0.18) + (0.016 + 0.009 * sin(4.0 * a)) * sin(7.0 * a + l * 3.0 + t * 0.28)
        + 0.009 * sin(13.0 * a + l * 4.0 - t * 0.15);
}
vec2 ringHome(P p) {
    float a = 0.22 + p.a * 5.84 + 0.028 * sin(t * 0.24 + p.a * 7.0) + 0.014 * cos(t * 0.16 - p.lane * 2.5);
    float density = 0.62 + 0.34 * sin(a * 3.0 + 1.0) + 0.10 * sin(a * 11.0 - t * 0.14);
    float radius = ringR * (contour(a, p.lane) + p.lane * (0.07 + 0.13 * density) + p.j * p.spread);
    return ringC + vec2(cos(a) * radius, sin(a) * radius * 0.94);
}
// dust pulled in from the wallpaper (InkformEngine.pullFromBackground): xy now, zw a moment ago
vec4 pullDust(P p, out float fade) {
    float maxR = max(ringR * 1.6, length(res) * 0.56);
    float startR = ringR * 1.35 + p.s * (maxR - ringR * 1.35), endR = ringR * (0.94 + p.lane * 0.08);
    float prog = fract(p.o + t * (0.042 + p.s * 0.042)), prev = max(0.0, prog - 0.042);
    float e = prog * prog, ep = prev * prev;
    float ang = p.a * 6.283185 + (1.0 - e) * 0.42 * p.lane, angP = p.a * 6.283185 + (1.0 - ep) * 0.42 * p.lane;
    float rad = startR + (endR - startR) * e, radP = startR + (endR - startR) * ep;
    fade = clamp(min(prog * 4.5, (1.0 - prog) * 3.8 + 0.25), 0.0, 1.0);
    return vec4(ringC + vec2(cos(ang), sin(ang) * 0.94) * rad, ringC + vec2(cos(angP), sin(angP) * 0.94) * radP);
}
// the pointer parts the grains (the old per-grain springs at rest: ~40 px at the centre, swirling by seed, plus a
// shove along the pointer's motion); the wake, a slower follower, leaves a softer parting that closes up behind it
vec2 pushAt(vec2 q, vec2 m, float str, float a, float withVel) {
    if (str <= 0.001) return vec2(0.0);
    vec2 d = q - m;
    float dist = length(d);
    if (dist >= 118.0) return vec2(0.0);
    float u = 1.0 - dist / 118.0, f = u * u;
    vec2 n = dist > 0.5 ? d / dist : vec2(cos(a * 2.0 * PI), sin(a * 2.0 * PI));
    float sw = (a - 0.5) * 0.45;
    float vl = length(mvel);                                   // clamp the shove by speed, not per axis (no diagonal bias)
    vec2 v = vl > 28.0 ? mvel * (28.0 / vl) : mvel;
    return ((vec2(n.x - n.y * sw, n.y + n.x * sw) * 40.0) + v * 1.6 * withVel) * f * str;
}
vec2 repel(vec2 q, float a) { return pushAt(q, mouse, mStr, a, 1.0) + pushAt(q, wake, wakeStr, a, 0.0) * 0.55; }
vec2 arcPoint(P p, float k, float j) {
    float a0 = 0.24 + fract(p.a + t * (0.003 + p.s * 0.004)) * 4.95, len = 0.24 + p.o * 1.25;
    float a = min(6.10, a0 + len * j / 16.0);
    float rr = ringR * (contour(a, p.lane) + p.lane * (0.09 + 0.05 * sin(a * 3.0 + 1.0)) + 0.008 * sin(19.0 * a + k));
    vec2 q = ringC + vec2(cos(a) * rr, sin(a) * rr * 0.94);
    vec2 d = q - mouse; float dist = length(d);
    if (mStr > 0.01 && dist < 118.0 && dist > 0.5) q += d / dist * pow(1.0 - dist / 118.0, 2.0) * 30.0 * mStr;
    return q;
}
float rowY(float r) { return r < 0.5 ? rowsA.x : r < 1.5 ? rowsA.y : r < 2.5 ? rowsA.z : r < 3.5 ? rowsA.w : r < 4.5 ? rowsB.x : rowsB.y; }
// tendril slot c (6 rows x 8): its bezier, or false when the slot is unused
bool curve(float c, out vec2 p0, out vec2 p1, out vec2 p2, out vec2 p3, out bool isActive, out float lj, out float flatIdx) {
    float row = floor(c / 8.0); lj = mod(c, 8.0);
    float sel = rowsB.w;
    isActive = abs(row - sel) < 0.5;
    if (row >= rowsB.z - 0.5 || lj >= (isActive ? 8.0 : 3.0)) return false;
    float endY = isActive ? focusY : rowY(row);
    p0 = streamFrom + vec2(0.0, lj);
    p1 = vec2(p0.x + ringR * 0.62 + 8.0 * cos(lj * 0.5 + t * 0.68), p0.y + ringR * 0.32 * sin(lj * 0.38 + t * 0.92));
    p2 = vec2(rowStartX - ringR * 0.58 - 7.0 * sin(lj * 0.6 + t * 0.74), endY + 10.0 * sin(lj * 0.8 + t * 1.12));
    p3 = vec2(rowStartX, endY);
    flatIdx = (row <= sel ? row * 3.0 : sel * 3.0 + 8.0 + (row - sel - 1.0) * 3.0) + lj;   // its index in the drawn list
    return true;
}
// a grain's silhouette from its seeds: most are round dots, some oval ink grains, a few short dashes (raw ink, not
// uniform pixels); motion and the pointer then stretch and turn it
void grainShape(P p, out vec2 dir, out float stretch, out float thin) {
    float k = fract(p.a * 7.31 + p.s * 3.17), ang = fract(p.a * 5.0 + p.lane * 0.37) * PI;
    dir = vec2(cos(ang), sin(ang));
    stretch = k < 0.55 ? 1.0 : (k < 0.86 ? 1.6 : 2.6);
    thin = k < 0.55 ? 1.0 : (k < 0.86 ? 0.72 : 0.5);
}
// grains near a moving pointer comb around it (tangent to the push), longer the harder they are pushed; a resting
// pointer still parts them (the push) but leaves them round, so a shape it rests on stays readable
void comb(vec2 r, inout vec2 dir, inout float stretch, inout float thin) {
    float rl = length(r), mf = clamp(length(mvel) / 5.0, 0.0, 1.0);
    if (rl < 1.5 || mf < 0.05) return;
    dir = normalize(mix(dir, vec2(-r.y, r.x) / rl, mf));
    stretch = max(stretch, 1.0 + min(rl / 10.0, 2.2) * mf);
    thin = min(thin, mix(1.0, 0.62, mf));
}
vec2 bez(vec2 a, vec2 b, vec2 c, vec2 d, float u) {
    float m = 1.0 - u;
    return m * m * m * a + 3.0 * m * m * u * b + 3.0 * m * u * u * c + u * u * u * d;
}

#include "grain.glsl"
#include "ink-soak.glsl"

// the ink a grain took up at a place on the screen
vec3 soaked(vec2 at) { return soakInk(textureLod(bgTex, clamp(at / res, 0.005, 0.995), 2.0).rgb, textCol.rgb, primary.rgb); }
// where a grain of dust set out: it keeps that colour all the way in
vec2 dustStart(P p) {
    float maxR = max(ringR * 1.6, length(res) * 0.56), ang = p.a * 6.283185 + 0.42 * p.lane;
    return ringC + vec2(cos(ang), sin(ang) * 0.94) * mix(ringR * 1.35, min(maxR, ringR * 2.6), p.s);
}

void main() {
    float col = floor(qt_MultiTexCoord0.x * cols + 0.5);
    float q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y);
    vAA = vec2(0.0, 100.0);
    vShape = vec4(0.0);
    vec2 sdir = vec2(1.0, 0.0); float stretch = 1.0, thin = 1.0;
    vec4 c = vec4(0.0);
    vec2 at = vec2(-100.0);
    bool line = false; vec2 la = vec2(0.0), lb = vec2(0.0); float lw = 1.0;
    float sz = 0.0; vec2 pos = vec2(-100.0);

    if (q < Q_TEND) {                                          // 1. the C-ring's drifting arcs
        float k = floor(q / 16.0), j = mod(q, 16.0);
        P p = params(k);
        la = arcPoint(p, k, j); lb = arcPoint(p, k, j + 1.0);
        lw = 0.4 + p.s * 0.85; line = true;
        float fadeA = formed > 0.5 ? 0.45 : 1.0;
        c = mod(k, 5.0) < 0.5 ? vec4(primary.rgb, (0.14 + p.o * 0.20) * fadeA)
          : mod(k, 7.0) < 0.5 ? vec4(tertiary.rgb, (0.12 + p.o * 0.16) * fadeA)
          : vec4(textCol.rgb, (0.08 + p.o * 0.18) * fadeA);
        if (soak > 0.5) c = vec4(soaked(ringC + (la - ringC) * (1.3 + 0.7 * p.s)), min(1.0, c.a * 2.4));
    } else if (q < Q_TDOT) {                                   // 2. tendrils to the result rows
        float idx = q - Q_TEND, cs = floor(idx / 20.0), seg = mod(idx, 20.0);
        vec2 p0, p1, p2, p3; bool isAct; float lj, fl;
        if (curve(cs, p0, p1, p2, p3, isAct, lj, fl)) {
            la = bez(p0, p1, p2, p3, seg / 20.0); lb = bez(p0, p1, p2, p3, (seg + 1.0) / 20.0);
            lw = lj < 0.5 ? 1.0 : 0.48; line = true;
            c = isAct ? (lj < 0.5 ? vec4(accent.rgb, 1.0) : vec4(secondary.rgb, 0.28)) : idleCol;
            if (soak > 0.5 && !(isAct && lj < 0.5)) c = vec4(soaked(vec2(la.x, la.y + (lj - 3.0) * 26.0)), isAct ? 0.62 : 0.42);
        }
    } else if (q < Q_PART) {                                   // 2b. the dots travelling the active row's tendrils
        vec2 p0, p1, p2, p3; bool isAct; float lj, fl;
        if (live > 0.5 && curve(q - Q_TDOT, p0, p1, p2, p3, isAct, lj, fl) && isAct) {
            vec2 pt = bez(p0, p1, p2, p3, fract(t * (0.38 + mod(fl, 4.0) * 0.07) + fl * 0.19));
            sz = lj < 0.5 ? 2.4 : 1.7; pos = pt - 1.0;
            c = lj < 0.5 ? vec4(accent.rgb, 1.0) : vec4(secondary.rgb, 0.58);
        }
    } else if (q < Q_TRAIL) {                                  // 3. the particles
        float i = q - Q_PART;
        P p = params(i);
        if (mod(i, 4.0) < 0.5) {                               // wallpaper dust, pulled into the ring
            if (live > 0.5 && !(dropDust > 0.5 && mod(i, 8.0) > 3.5)) {
                float fade; vec4 d = pullDust(p, fade);
                vec3 rgb = textCol.rgb; float ca = 0.34;
                if (hasBg > 0.5) {
                    vec3 b = textureLod(bgTex, clamp(d.xy / res, 0.0, 1.0), 0.0).rgb;
                    float l = dot(b, vec3(0.3, 0.59, 0.11));
                    rgb = mix(b, textCol.rgb, l < 0.196 ? 0.48 : (l < 0.431 ? 0.26 : 0.14)); ca = 1.0;
                    if (soak > 0.5) rgb = soaked(dustStart(p));
                } else if (p.o > 0.72) { rgb = primary.rgb; ca = 1.0; }
                c = vec4(rgb, fade * (0.42 + 0.42 * p.o) * ca);
                vec2 r = repel(d.xy, p.a), mv = d.xy - d.zw; float ml = length(mv);
                grainShape(p, sdir, stretch, thin);
                if (ml > 0.3) { sdir = mv / ml; stretch = max(stretch, 1.0 + min(ml * 0.2, 1.2)); }
                comb(r, sdir, stretch, thin);
                sz = 0.95 + p.s * 1.10; pos = d.xy + r;
            }
        } else {                                               // ring / word / icon grains
            bool icon = hasIcon > 0.5 && p.o < 0.48;
            bool fm = formed > 0.5;
            if (fm || icon || p.o >= 0.42) {
                float u = reduced > 0.5 ? 1.0 : min(1.0, elapsed / (slow > 0.5 ? 1100.0 : (fm && !icon) ? 180.0 : 280.0));
                float ease = 1.0 - pow(1.0 - u, 3.0);
                vec2 org = unpackXY(tx(i, 2.0));
                vec2 tg = (icon || fm) ? unpackXY(tx(i, 3.0)) : ringHome(p);
                if (icon && live > 0.5) tg += vec2(cos(t * (0.42 + p.s * 0.32) + p.a * 6.283), sin(t * (0.38 + p.o * 0.30) + p.s * 6.283)) * 0.38;
                if (fm && !icon && p.o > 0.965 && live > 0.5) {
                    float ph = t * (0.65 + p.s) + p.a * 2.0 * PI, sp = 3.0 + 14.0 * p.s;
                    tg += vec2(cos(ph) * sp, sin(ph) * sp * 0.65 - sp * 0.45);
                }
                float dist = min(ringR, length(tg - org)), bend = sin(PI * u) * (p.a - 0.5) * dist * 0.24;
                vec2 xy = org + (tg - org) * ease + vec2(bend, -bend * 0.6);
                if (!(fm && !icon && p.o <= 0.93 && u >= 0.95)) {
                    vec2 r = repel(xy, p.a);
                    pos = xy + r;
                    grainShape(p, sdir, stretch, thin);
                    if (icon || fm) { stretch = mix(stretch, 1.0, 0.6); thin = mix(thin, 1.0, 0.6); }   // shapes read crisper
                    // in flight: a motion streak along the morph, px per 60 Hz frame from the ease's slope
                    float fl = length(tg - org), v = fl * 3.0 * (1.0 - u) * (1.0 - u) / (slow > 0.5 ? 1100.0 : (fm && !icon) ? 180.0 : 280.0) * 16.7;
                    if (reduced < 0.5 && fl > 1.0 && v > 0.4) {
                        float k = min(v * 0.22, 2.4);
                        sdir = normalize(mix(sdir, (tg - org) / fl, min(1.0, v * 0.5)));
                        stretch = max(stretch, 1.0 + k); thin = min(thin, mix(1.0, 0.55, min(1.0, k)));
                    }
                    comb(r, sdir, stretch, thin);
                    c = icon ? vec4(tx(i, 4.0).rgb, 1.0)
                      : fm ? vec4(textCol.rgb, 0.22 + 0.34 * p.o)
                      : (p.o > 0.84 ? vec4(primary.rgb, 0.35 + 0.35 * p.o) : vec4(textCol.rgb, 0.18 + 0.38 * p.o));
                    if (soak > 0.5 && !icon && !fm) c = vec4(soaked(slow > 0.5 ? org : ringC + (tg - ringC) * (1.35 + 0.8 * p.s)), 0.40 + 0.50 * p.o);
                    sz = icon ? 1.85 : (fm ? 1.1 : 0.75 + p.s * 1.1);
                }
            }
        }
    } else {                                                   // 4. the dust's motion trails
        float i = (q - Q_TRAIL) * 4.0;
        if (live > 0.5 && i < 1450.0 && !(dropDust > 0.5 && mod(i, 8.0) > 3.5)) {
            P p = params(i);
            float fade; vec4 d = pullDust(p, fade);
            vec2 r = repel(d.xy, p.a);
            float len = length(d.xy - d.zw);
            if (len > 0.6 && len <= 14.0) {
                vec3 rgb = textCol.rgb; float ca = 0.34;
                if (hasBg > 0.5) {
                    vec3 b = textureLod(bgTex, clamp(d.xy / res, 0.0, 1.0), 0.0).rgb;
                    float l = dot(b, vec3(0.3, 0.59, 0.11));
                    rgb = mix(b, textCol.rgb, l < 0.196 ? 0.48 : (l < 0.431 ? 0.26 : 0.14)); ca = 1.0;
                    if (soak > 0.5) rgb = soaked(dustStart(p));
                } else if (p.o > 0.72) { rgb = primary.rgb; ca = 1.0; }
                c = vec4(rgb, fade * (0.42 + 0.42 * p.o) * ca);
                la = d.zw + r; lb = d.xy + r; lw = 0.95; line = true;
            }
        }
    }

    if (line) {                                                // a segment as a quad 2 px wider than the line: the fragment
        vec2 dir = lb - la; float ln = max(length(dir), 0.001); dir /= ln;   // shader fades its edges (canvas-like AA)
        vec2 n = vec2(-dir.y, dir.x);
        float w = max(lw, 1.0) + 2.0;                         // the canvas drew sub-pixel strokes as 1 px hairlines
        vAA = vec2((corner.y - 0.5) * w, max(lw, 1.0) * 0.5);
        at = mix(la, lb, corner.x) + n * (corner.y - 0.5) * w;
    } else if (sz > 0.0) {                                     // a grain: an oriented ellipse in a quad 1 px wider each side
        float hx = max(0.55, sz * 0.56 * stretch), hy = max(0.5, sz * 0.56 * thin);   // fragment: analytic coverage (AA)
        vec2 n = vec2(-sdir.y, sdir.x), local = (corner * 2.0 - 1.0) * vec2(hx + 1.0, hy + 1.0);
        at = pos + sz * 0.5 + sdir * local.x + n * local.y;  // pos is the old fillRect's top-left corner
        vShape = vec4(local, hx, hy);
    } else {
        at = pos; c.a = 0.0;
    }
    vColor = c;
    gl_Position = qt_Matrix * vec4(at, 0.0, 1.0);
}
