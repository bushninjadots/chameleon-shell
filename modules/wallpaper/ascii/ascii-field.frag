#version 440
// ascii-field.frag — pass 1 of the ASCII wallpaper (modules/wallpaper/ascii/AsciiField.qml): one fragment per character
// cell (the item is cols x rows px), writing what that cell shows: r = ink 0..1, g = (glyph code + 1) / 255 when the look
// picks its own glyph (0 = from the ramp), b = position on the colour stops 0..1, a = background glow 0..1. ascii-glyph.frag draws the glyphs.
// Looks (grid.z): 0 perlin, 1 rain, 2 static — after ASCIIGround by Eoic (https://github.com/Eoic/ASCIIGround, MIT; see
// LICENSE-asciiground); 3 sea, 4 plasma, 5 aurora, 6 embers (flames), 8 galaxy, 10 matrix, 11 lava — after the
// ascii.rest kit looks by bas3line (https://github.com/bas3line/ascii, MIT; see LICENSE-ascii-rest), re-written as
// stateless GLSL; 7 snow over hills and 9 warp are written for this shell. Rain and particles are stateless: every
// column hashes its own drops, so no CPU simulation runs. The pointer (lens) pushes the field aside and lifts it; a
// workspace switch (pulse) sweeps a bright front across.
// Build: /usr/lib/qt6/bin/qsb --glsl "300 es,150,330" --hlsl 50 --msl 12 -o ascii-field.frag.qsb ascii-field.frag
// (GLSL 150+: the hash uses unsigned integers; tools/build-shaders.sh builds it, tools/pen-wall-check.mjs checks it).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 screen;      // screen w, h (px), cell w, h (px)
    vec4 grid;      // cols, rows, look id, time (s)
    vec4 knobs;     // seed, density, scale, ramp length
    vec4 lens;      // pointer x, y (0..1 of the screen), strength 0..1, 0
    vec4 pulse;     // ripple front 0..1 across the screen, strength 0..1, 0, 0
};

const float TAU = 6.28318531;
// glyph codes past the ramp (atlas cells 16..63; AsciiField.qml SPECIAL / KANA keep the same order)
const float G_BAR = 16.0, G_SLASH = 17.0, G_BACK = 18.0, G_DASH = 19.0, G_DOT = 20.0, G_MID = 21.0, G_PLUS = 22.0;
const float G_STAR = 23.0, G_SPARK = 24.0, G_TILDE = 25.0, G_COLON = 28.0, G_CARET = 31.0, G_KANA = 32.0;
const vec4 NONE = vec4(0.0, -1.0, 0.0, 0.0);

float S, D, K, NR, R, XW, YH, HP;   // seed, density, scale, ramp length, rows, half width / height (field units), half px

// integer hash (lowbias32 mixer), three keys -> 0..1
uint mixu(uint x) { x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16; return x; }
uint hashi(ivec3 c) { return mixu(uint(c.x) + mixu(uint(c.y) + mixu(uint(c.z) + 0x9e3779b9u))); }
float h3(vec3 p) { return float(hashi(ivec3(floor(p))) >> 8) / 16777216.0; }

// 3D gradient noise, about -1..1
vec3 gradAt(ivec3 c) {
    uint h = hashi(c);
    float a = float(h & 65535u) * (TAU / 65536.0), z = float(h >> 16) / 32768.0 - 1.0, r = sqrt(max(0.0, 1.0 - z * z));
    return vec3(r * cos(a), r * sin(a), z);
}
float gnoise(vec3 p) {
    ivec3 i = ivec3(floor(p));
    vec3 f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float a = dot(gradAt(i), f), b = dot(gradAt(i + ivec3(1, 0, 0)), f - vec3(1, 0, 0));
    float c = dot(gradAt(i + ivec3(0, 1, 0)), f - vec3(0, 1, 0)), d = dot(gradAt(i + ivec3(1, 1, 0)), f - vec3(1, 1, 0));
    float e = dot(gradAt(i + ivec3(0, 0, 1)), f - vec3(0, 0, 1)), g = dot(gradAt(i + ivec3(1, 0, 1)), f - vec3(1, 0, 1));
    float k = dot(gradAt(i + ivec3(0, 1, 1)), f - vec3(0, 1, 1)), l = dot(gradAt(i + ivec3(1, 1, 1)), f - vec3(1, 1, 1));
    return 1.4 * mix(mix(mix(a, b, u.x), mix(c, d, u.x), u.y), mix(mix(e, g, u.x), mix(k, l, u.x), u.y), u.z);
}
// fractal sum (persistence 0.5, lacunarity 2, as ASCIIGround's defaults)
float fbm(vec3 p, int oct) {
    float s = 0.0, a = 0.5, w = 0.0;
    for (int o = 0; o < 5; o++) {
        if (o >= oct) break;
        s += a * gnoise(p);
        w += a;
        p = p * 2.0 + vec3(17.3, 9.1, 4.7);
        a *= 0.5;
    }
    return s / w;
}
float n01(vec3 p, int oct) { return clamp(0.5 + 0.75 * fbm(p, oct), 0.0, 1.0); }

// a twinkling star in a sparse share of cells
vec4 starAt(vec2 c, float t, float share) {
    float h = h3(vec3(c, S + 11.0));
    if (h >= share) return NONE;
    float size = h3(vec3(c, S + 12.0));
    float tw = 0.6 + 0.4 * sin(TAU * (t / (3.0 + 5.0 * size) + h3(vec3(c, S + 13.0))));
    float v = clamp((0.2 + 0.7 * size * size) * tw + 0.05, 0.0, 1.0);
    return vec4(v, v < 0.3 ? G_DOT : v < 0.5 ? G_MID : v < 0.72 ? G_PLUS : G_STAR, 0.4 + 0.6 * v, 0.0);
}
// a ridge line through the cell: '^' at a peak, '/' and '\' on the slopes, '-' when flat (y down)
float ridgeGlyph(float slope) { return abs(slope) < 0.12 ? G_DASH : slope < 0.0 ? G_SLASH : G_BACK; }

// ── ASCIIGround ──
// perlin: fractal noise in the ramp, drifting
vec4 lookPerlin(vec2 p, float t) {
    float n = n01(vec3(p * 1.5 / K + vec2(t * 0.025, 0.0), t * 0.06 + S * 0.013), 4);
    float v = smoothstep(0.3, 0.85, n);
    return vec4(v * 0.75, -1.0, v, 0.0);
}
// rain: streams of ramp characters falling down columns, a bright head, characters changing now and then
vec4 lookRain(vec2 c, float t) {
    vec4 o = NONE;
    for (int i = 0; i < 2; i++) {
        float fi = float(i);
        if (h3(vec3(c.x, fi, S)) >= 0.42 * D) continue;
        float sp = mix(4.0, 12.0, h3(vec3(c.x, fi, S + 1.0)));
        float len = floor(mix(8.0, 25.0, h3(vec3(c.x, fi, S + 2.0))));
        float span = R + len + 6.0;
        float head = floor(fract(h3(vec3(c.x, fi, S + 3.0)) + t * sp / span) * span) - 3.0;
        float d = head - c.y;
        if (d < 0.0 || d >= len) continue;
        float f = 1.0 - d / len, v = d < 1.0 ? 1.0 : 0.1 + 0.55 * f * f;
        if (v <= o.x) continue;
        float tick = floor(t * 0.7 + h3(vec3(c, S + 4.0)) * 9.0);
        o = vec4(v, 1.0 + floor(h3(vec3(c, S + 5.0 + tick * 3.0)) * (NR - 1.0)), d < 1.0 ? 1.0 : 0.2 + 0.45 * f, 0.0);
    }
    return o;
}
// static: random characters re-dealt ~8x a second, faint, a slow noise gathering them into patches
vec4 lookStatic(vec2 p, vec2 c, float t) {
    float ep = floor(t * 8.0), r = h3(vec3(c, S + ep * 7.0));
    float m = smoothstep(0.35, 0.85, n01(vec3(p * 1.2 / K, t * 0.04 + S * 0.01), 2));
    float keep = 0.82 - 0.3 * m;
    if (r < keep) return NONE;
    float v = (0.06 + 0.3 * m) * (0.5 + 0.5 * (r - keep) / (1.0 - keep));
    return vec4(v, 1.0 + floor(h3(vec3(c, S + ep * 7.0 + 1.0)) * (NR - 1.0)), 0.15 + 0.55 * m, 0.0);
}

// ── ascii.rest looks ──
// sea: swell to the horizon under a moon, its path glittering on the water, a few stars
vec4 lookSea(vec2 p, vec2 c, float t) {
    float hz = -0.18 * YH;
    vec2 moon = vec2(0.52 * XW, -0.62 * YH);
    if (p.y < hz) {
        float dm = length(p - moon);
        if (dm < 0.12) return vec4(0.72 + 0.28 * smoothstep(0.12, 0.03, dm) - 0.35 * smoothstep(0.55, 0.8, n01(vec3(p * 9.0, S), 2)), -1.0, 1.0, 0.0);
        float halo = 0.25 * exp(-(dm - 0.12) * 14.0);
        vec4 s = starAt(c, t, 0.012 * D);
        return s.x > halo ? s : halo > 0.1 ? vec4(halo, G_DOT, 0.8, 0.0) : NONE;
    }
    float z = 0.5 / (p.y - hz + 0.05);
    float n = n01(vec3(p.x * z / (1.1 * K), z / (0.22 * K) + t * 0.32, t * 0.05 + S * 0.01), 3);
    float near = clamp(1.1 - z / 8.0, 0.0, 1.0);
    float v = smoothstep(0.32, 0.85, n) * (0.45 + 0.55 * near) + 0.1 * near;
    float glint = exp(-pow(p.x - moon.x, 2.0) / (0.002 + 0.05 * near)) * smoothstep(0.45, 0.8, n);
    v = clamp(v * smoothstep(0.0, 0.05, p.y - hz) + 0.6 * glint, 0.0, 1.0);
    return vec4(v, -1.0, clamp(0.15 + 0.5 * v + 0.6 * glint, 0.0, 1.0), 0.0);
}
// plasma: the demo-scene interference blobs, slowed right down
vec4 lookPlasma(vec2 p, float t) {
    float a = TAU * t / 24.0, x = p.x / K, y = p.y / K;
    float s = sin(x * 3.0 + a) + sin(y * 4.0 - 2.0 * a) + sin((x + y) * 2.5 + 3.0 * a) + sin(length(vec2(x - sin(a), y - 0.5 * cos(2.0 * a))) * 6.0 - 4.0 * a);
    float v = 0.5 + 0.5 * sin(s * 1.3);
    return vec4(0.05 + 0.5 * v * v, -1.0, v, 0.0);
}
// aurora: two curtains, each a bright rippling lower edge with fine rays rising off it, fading soft at both ends and
// shifting colour up its length, stars behind, over a fjord's peaks
vec4 lookAurora(vec2 p, vec2 c, float t) {
    float cwp = screen.z / HP, chp = screen.w / HP;
    // the mountains: a ridge across the lower third, peaks from folded noise
    float ridgeAt0 = 0.55 * YH - 0.42 * pow(1.0 - abs(gnoise(vec3(p.x * 0.9 / K, S * 0.1, 3.0))), 2.0) - 0.06 * gnoise(vec3(p.x * 4.0, S * 0.1, 7.0));
    float ridgeAt1 = 0.55 * YH - 0.42 * pow(1.0 - abs(gnoise(vec3((p.x + cwp) * 0.9 / K, S * 0.1, 3.0))), 2.0) - 0.06 * gnoise(vec3((p.x + cwp) * 4.0, S * 0.1, 7.0));
    float below = p.y - ridgeAt0;
    if (below >= 0.0) {
        if (below < chp + abs(ridgeAt1 - ridgeAt0)) return vec4(0.55, ridgeGlyph((ridgeAt1 - ridgeAt0) / cwp), 0.6, 0.0);
        float snow = smoothstep(0.18, 0.0, below) * (0.5 + 0.5 * n01(vec3(p * 7.0, S), 2));
        if (snow < 0.15 && h3(vec3(c, S + 60.0)) > 0.45) return NONE;
        float v = 0.16 + 0.4 * snow;
        return vec4(v, v < 0.26 ? G_DOT : snow > 0.7 ? G_COLON : G_MID, 0.3 + 0.4 * snow, 0.0);
    }
    float v = 0.0, b = 0.0;
    for (int i = 0; i < 2; i++) {
        float fi = float(i);
        float xs = p.x / K + 0.22 * sin(p.x * 1.4 / K + t * 0.06 + fi * 2.3);              // the folds
        float edge = (0.08 - 0.36 * fi + 0.16 * sin(xs * 1.7 + fi * 2.0 + t * 0.03) + 0.7 * gnoise(vec3(xs * 0.8, fi * 7.0, t * 0.04 + S * 0.01))) * YH;
        float len = 0.3 + 0.5 * n01(vec3(xs * 1.2, 5.0 + fi, t * 0.05), 2);
        float h = (edge - p.y) / len;                                                    // 0 at the edge, 1 at the top
        float fade = h < 0.0 ? exp(h * len / 0.07) : exp(-1.6 * h) * smoothstep(1.1, 0.25, h);
        float rays = n01(vec3(xs * 26.0 + 0.5 * sin(p.y * 4.0 + t * 0.4), fi * 3.0, t * 0.18), 2);
        float glowx = n01(vec3(xs * 2.2, 9.0 + fi, t * 0.08), 2);
        float w = 1.5 * fade * (0.22 + 0.95 * smoothstep(0.3, 0.8, rays)) * (0.45 + 0.75 * glowx) * (1.0 - 0.3 * fi);
        if (w > v) { v = w; b = clamp(0.95 - 0.8 * clamp(h, 0.0, 1.0) + 0.3 * (glowx - 0.5), 0.0, 1.0); }
    }
    v = clamp(v, 0.0, 1.0);
    vec4 s = starAt(c, t, 0.012 * D);
    if (v < 0.12 && s.x > v) return s;
    return vec4(v, -1.0, b, 0.6 * v);
}
// embers: a fire across the bottom third, flickering tongues licking up, sparks curling up across the screen out of
// it, a faint heat glow over the lot
vec4 lookEmbers(vec2 p, vec2 c, float t) {
    float up = (YH - p.y) / (2.0 * YH);
    float reach = 0.2 + 0.26 * n01(vec3(p.x * 4.5 / K, 0.0, t * 0.5 + S * 0.01), 2);         // the tongues' heights
    float n = fbm(vec3(p.x * 7.0 / K, p.y * 3.2 / K + t * 1.6, t * 0.3), 3);              // turbulence rising
    float body = 1.0 - up / reach + 0.55 * n;
    float v = clamp(smoothstep(0.0, 0.9, body) * (0.75 + 0.4 * n), 0.0, 1.0) * 0.95;
    n = 0.5 + 0.5 * n;
    float heat = 0.75 * exp(-up * 3.2) * (0.75 + 0.25 * n);
    vec4 o = vec4(v, -1.0, clamp(0.1 + 0.95 * v, 0.0, 1.0), heat);
    for (int l = 0; l < 2; l++) {
        float fl = float(l), sp = 3.0 + 3.5 * fl;
        float k = floor(c.y + t * sp);                                  // a spark's row key: it rises sp rows a second
        float lane = c.x - floor(2.4 * sin(TAU * t * (0.11 + 0.05 * fl) + k * 0.37 + fl * 2.0) + 0.5);
        float hk = h3(vec3(lane, k, S + 20.0 + fl));
        if (hk >= 0.014 * D || up > 0.25 + 0.85 * h3(vec3(lane, k, S + 22.0))) continue;
        float sv = clamp(0.95 - 0.7 * up, 0.0, 1.0) * (0.6 + 0.4 * fl);
        if (sv > o.x) o = vec4(sv, up < 0.3 ? G_STAR : up < 0.55 ? G_PLUS : up < 0.75 ? G_MID : G_DOT, 0.95 - 0.55 * up, heat);
    }
    return o;
}

// ── written for this shell ──
// snow: flakes at three depths drifting down and swaying (far '.', near '*' and brighter) under a faint night-sky
// glow, over two hills with snow caps (flakes as in ascii.rest's snowfall)
float hill(float x, float base, float amp, float f, float s) {
    return base - amp * (0.6 * sin(x * f + s) + 0.4 * sin(x * f * 2.3 + s * 1.7)) - 0.03 * gnoise(vec3(x * 5.0, s, 1.0));
}
vec4 hillAt(vec2 p, vec2 c, float top, float slope, float near) {
    float b = p.y - top, chp = screen.w / HP;
    if (b < chp + abs(slope)) return vec4(0.5 + 0.3 * near, ridgeGlyph(slope / (screen.z / HP)), 0.6 + 0.35 * near, 0.0);
    float cap = smoothstep(0.16, 0.02, b) * (0.6 + 0.4 * n01(vec3(p * 9.0, S + near), 2));
    if (cap < 0.2 && h3(vec3(c, S + 61.0 + near)) > 0.35 + 0.3 * near) return NONE;
    float v = 0.14 + 0.08 * near + 0.45 * cap;
    return vec4(v, cap > 0.6 ? G_COLON : v < 0.24 ? G_DOT : G_MID, 0.3 + 0.3 * near + 0.3 * cap, 0.0);
}
vec4 lookSnow(vec2 p, vec2 c, float t) {
    float cwp = screen.z / HP;
    float far0 = hill(p.x, 0.3 * YH, 0.16, 1.3 / K, S * 0.37), near0 = hill(p.x, 0.62 * YH, 0.13, 0.8 / K, S * 0.61 + 2.0);
    vec4 o = vec4(0.0, -1.0, 0.2, 0.55 * smoothstep(-YH, 0.5 * YH, p.y));
    if (p.y >= near0) o = hillAt(p, c, near0, hill(p.x + cwp, 0.62 * YH, 0.13, 0.8 / K, S * 0.61 + 2.0) - near0, 1.0);
    else if (p.y >= far0) o = hillAt(p, c, far0, hill(p.x + cwp, 0.3 * YH, 0.16, 1.3 / K, S * 0.37) - far0, 0.0);
    for (int l = 0; l < 3; l++) {
        float fl = float(l), sp = 1.4 + 1.9 * fl;
        if (l < 2 && p.y >= (l == 0 ? far0 : near0)) continue;            // far flakes fall behind the hills
        float k = floor(c.y - t * sp);
        float lane = c.x - floor((0.8 + fl) * sin(TAU * t * (0.05 + 0.02 * fl) + k * 0.43 + fl * 1.7) + 0.5);
        if (h3(vec3(lane, k, S + 31.0 + fl)) >= (0.03 - 0.009 * fl) * D) continue;
        float v = 0.3 + 0.3 * fl + 0.1 * h3(vec3(lane, k, S + 35.0));
        if (v > o.x) o = vec4(v, l == 0 ? G_DOT : l == 1 ? (v > 0.66 ? G_PLUS : G_MID) : (v > 0.95 ? G_SPARK : G_STAR), 0.45 + 0.27 * fl, o.w);
    }
    return o;
}
// galaxy: a wide two-armed spiral across most of the screen, tilted towards you, turning slowly round a bright core,
// dark dust lanes trailing each arm, many stars behind (ascii.rest)
vec4 lookGalaxy(vec2 p, vec2 c, float t) {
    float x = p.x / (1.45 * K), y = p.y / (1.45 * K) * 1.6, r = length(vec2(x, y)) + 1e-4;
    float a = atan(y, x) - TAU * t / 300.0, sw = 2.0 * a - log(r) * 3.4;
    float arm = pow(0.5 + 0.5 * cos(sw), 2.5), lane = pow(0.5 + 0.5 * cos(sw + 0.9), 12.0);
    float mott = n01(vec3(x * 5.0, y * 5.0, S * 0.01 + t * 0.01), 3);
    float disc = exp(-r * 1.1) * smoothstep(1.3, 0.7, r), core = exp(-r * r * 45.0), bulge = exp(-r * r * 9.0);
    float v = disc * (0.08 + 1.5 * arm * (0.4 + 0.9 * mott)) * (1.0 - 0.85 * lane) + 0.95 * core + 0.3 * bulge;
    v = clamp(v * 1.1, 0.0, 1.0);
    vec4 s = starAt(c, t, 0.03 * D);
    float glow = 0.9 * core + 0.45 * bulge + 0.3 * disc * arm;
    if (v < 0.1 && s.x > v) return vec4(s.xyz, glow);
    return vec4(v, -1.0, clamp(0.15 + 0.55 * v + core, 0.0, 1.0), glow);
}
// warp: a dense starfield streaming out from a faint glow in the middle, dots far off and longer, brighter streaks as
// they near the edges, each drawn in the character that points its way
vec4 lookWarp(vec2 p, float t) {
    float r = length(p), th = atan(p.y, p.x);
    const float NS = 360.0;
    float sec = floor((th / TAU + 0.5) * NS);
    vec4 o = vec4(0.0, -1.0, 0.3, 0.7 * exp(-r * r * 9.0));
    for (int k = -1; k <= 1; k++) {
        float s = mod(sec + float(k) + NS, NS);
        for (int i = 0; i < 3; i++) {
            float fi = float(i);
            if (h3(vec3(s, fi, S + 40.0)) >= 0.7 * D) continue;
            float life = fract(h3(vec3(s, fi, S + 42.0)) + t * mix(0.045, 0.1, h3(vec3(s, fi, S + 41.0))));
            float rs = 0.03 * exp(life * 4.6);
            float ang = ((s + h3(vec3(s, fi, S + 43.0))) / NS - 0.5) * TAU;
            vec2 dir = vec2(cos(ang), sin(ang)), head = dir * rs;
            float trail = rs * (0.04 + 0.3 * life);
            float along = clamp(dot(p - head, -dir), 0.0, trail);
            if (length(p - (head - dir * along)) * HP > 0.45 * screen.z) continue;
            vec2 dh = abs(p - head) * HP;
            bool isHead = dh.x < 0.5 * screen.z && dh.y < 0.5 * screen.w;
            float v = smoothstep(0.0, 0.2, rs) * (0.35 + 0.65 * (1.0 - along / max(trail, 1e-3))) * (0.35 + 0.9 * life);
            if (v <= o.x) continue;
            float g;
            if (isHead) g = life < 0.3 ? G_DOT : life < 0.55 ? G_MID : G_STAR;
            else if (along * HP < 0.7 * screen.w) continue;
            else {
                float q = mod(ang + TAU, 3.14159265);
                g = q < 0.3927 || q > 2.7489 ? G_DASH : q < 1.1781 ? G_BACK : q < 1.9635 ? G_BAR : G_SLASH;
            }
            o = vec4(min(1.3 * v, 1.0), g, 0.35 + 0.65 * life, o.w);
        }
    }
    return o;
}
// matrix: columns of changing glyphs falling, each led by a bright head (ascii.rest's digital rain)
vec4 lookMatrix(vec2 c, float t) {
    if (h3(vec3(c.x, S, 50.0)) >= 0.35 * D) return NONE;
    float sp = mix(3.0, 9.0, h3(vec3(c.x, S, 51.0))), len = floor(6.0 + 14.0 * h3(vec3(c.x, S, 52.0)));
    float span = R + len;
    float head = floor(fract(h3(vec3(c.x, S, 53.0)) + t * sp / span) * span) - 1.0;
    float d = head - c.y;
    if (d < 0.0 || d >= len) return NONE;
    float g = G_KANA + floor(h3(vec3(c, S + floor(t * 1.5 + h3(vec3(c, S + 54.0)) * 5.0))) * 32.0);
    float f = 1.0 - d / len;
    return d < 1.0 ? vec4(0.95, g, 1.0, 0.0) : vec4(0.1 + 0.65 * f, g, 0.2 + 0.5 * f, 0.0);
}
// lava: a lamp's blobs rising, merging and sinking across the screen (ascii.rest's lava lamp, widened)
vec4 lookLava(vec2 p, float t) {
    float sum = 0.0, ph = t / 48.0;
    for (int i = 0; i < 9; i++) {
        float fi = float(i);
        float bx = (h3(vec3(S, fi, 1.0)) - 0.5) * 1.8 * XW, sway = 0.15 + 0.25 * h3(vec3(S, fi, 2.0));
        float rad = (0.16 + 0.14 * h3(vec3(S, fi, 3.0))) * K, beat = 1.0 + floor(h3(vec3(S, fi, 4.0)) * 2.0);
        float a = TAU * (beat * ph + h3(vec3(S, fi, 5.0)));
        float dx = p.x - (bx + sway * sin(a * 2.0)), dy = (p.y - 0.85 * YH * sin(a)) * 0.8;
        sum += rad * rad / (dx * dx + dy * dy + 1e-4);
    }
    float v = smoothstep(0.7, 2.4, sum);
    return vec4(v * 0.85, -1.0, v, 0.0);
}

void main() {
    S = knobs.x; D = knobs.y; K = knobs.z; NR = max(2.0, knobs.w); R = grid.y;
    HP = 0.5 * min(screen.x, screen.y);
    XW = 0.5 * screen.x / HP; YH = 0.5 * screen.y / HP;
    float t = grid.w;
    vec2 c = floor(qt_TexCoord0 * grid.xy);
    vec2 p = ((c + 0.5) * screen.zw - 0.5 * screen.xy) / HP;
    // the pointer pushes the field aside, the ripple front bends it as it passes
    vec2 l = (lens.xy * screen.xy - 0.5 * screen.xy) / HP, dl = p - l;
    float ld = dot(dl, dl), lk = lens.z * exp(-ld / 0.07);
    p += (ld > 1e-6 ? dl * inversesqrt(ld) : vec2(0.0)) * 0.12 * lk;
    float pw = pulse.y * exp(-pow(p.x - mix(-XW, XW, pulse.x), 2.0) / 0.025);
    p.y += 0.06 * pw * sin(p.y * 11.0 + pulse.x * 9.0);
    vec2 cd = floor((p * HP + 0.5 * screen.xy) / screen.zw);    // the moved cell, for the per-column looks
    int id = int(grid.z + 0.5);
    vec4 o;
    switch (id) {
    case 0: o = lookPerlin(p, t); break;
    case 1: o = lookRain(cd, t); break;
    case 2: o = lookStatic(p, cd, t); break;
    case 3: o = lookSea(p, cd, t); break;
    case 4: o = lookPlasma(p, t); break;
    case 5: o = lookAurora(p, cd, t); break;
    case 6: o = lookEmbers(p, cd, t); break;
    case 7: o = lookSnow(p, cd, t); break;
    case 8: o = lookGalaxy(p, cd, t); break;
    case 9: o = lookWarp(p, t); break;
    case 10: o = lookMatrix(cd, t); break;
    default: o = lookLava(p, t); break;
    }
    // the lens and the ripple lift what is there (a faint halo where nothing is)
    float lift = 0.16 * lk + 0.22 * pw;
    o.x = clamp(o.x + lift, 0.0, 1.0);
    o.z = clamp(o.z + 1.5 * lift, 0.0, 1.0);
    fragColor = vec4(o.x, o.y < 0.0 ? 0.0 : (o.y + 1.0) / 255.0, o.z, clamp(o.w, 0.0, 1.0));
}
