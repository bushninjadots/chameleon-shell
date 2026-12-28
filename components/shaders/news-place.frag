#version 440
#extension GL_GOOGLE_include_directive : require
// news-place.frag — the place beside a story without a picture (modules/widgets/paper/PaperPlace.qml): a planet, mountains, a
// city, the sea, dunes or a forest, another one for every story. Drawn once, for news-press.frag to print: red is the ink on
// a dark surface, blue the ink on light paper, green what is printed in the accent.
// more: which kind, which one of that kind; 1: only grey, for a screen without the dots.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#include "news-light.glsl"

float seed, wide;
float rnd(float n) { return h2(vec2(n * 1.37 + 0.21, seed * 0.713 + n)); }
float fbm(vec2 p) {
    float s = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.03 + 7.3; a *= 0.5; }
    return s;
}
float relief(vec2 p) { return clamp(0.5 + 3.4 * (fbm(p) - fbm(p + vec2(0.16, -0.10))), 0.0, 1.0); }
vec3 dark(float v) { return vec3(v, 0.0, 1.0 - v); }                    // a thing with light on it
vec3 lit(float v) { return vec3(v, 1.0, v); }                           // light itself, in the accent on both
void over(inout vec3 c, vec3 n, float m) { c = mix(c, n, clamp(m, 0.0, 1.0)); }
float soft(float d) { return smoothstep(1.0, -1.0, d * box.y); }        // inside where d < 0

void stars(inout vec3 c, vec2 p, float much) {
    vec2 i = floor(p * 15.0), f = fract(p * 15.0) - 0.5;
    vec2 at = vec2(h2(i + seed), h2(i + seed + 31.0)) - 0.5;
    float on = step(1.0 - much, h2(i + seed * 0.5 + 7.0));
    over(c, vec3(0.55, 0.0, 0.5), on * step(length(f - at * 0.6), 0.17));
}
void sun(inout vec3 c, vec2 p, vec2 at, float r, float glow) {
    float d = length(p - at), g = glow * exp(-(d - r) * 3.6);
    over(c, lit(g), step(0.05 + 0.13 * h2(floor(p * 160.0)), g) * step(r, d));     // the last dots thin out, no edge
    over(c, lit(1.0), soft(d - r));
}
// a ball of a world with weather on it, lit from the upper left
void world(inout vec3 c, vec2 p, vec2 at, float r, float accent, float bands) {
    vec2 q = (p - at) / r; float d = dot(q, q);
    if (d > 1.06) return;
    float z = sqrt(max(0.0, 1.0 - d)), light = clamp(-0.62 * q.x - 0.5 * q.y + 0.6 * z, 0.0, 1.0);
    vec2 w = mix(q * 2.4 / (0.6 + 0.4 * z), vec2(q.x * 1.3, q.y * 6.0) + 1.6 * fbm(q * 3.0 + seed), bands);
    float skin = smoothstep(0.28, 0.66, fbm(w + 9.0 + seed)), v = (0.10 + 1.0 * light) * (0.42 + 0.62 * skin);
    over(c, accent > 0.5 ? vec3(v, 1.0, 0.10 + 0.95 * smoothstep(0.95, 0.15, v)) : dark(v), soft((sqrt(d) - 1.0) * r));
}
vec3 planet(vec2 p) {
    vec3 c = vec3(0.0); stars(c, p, 0.10);
    float side = rnd(1.0) < 0.5 ? -1.0 : 1.0, r = 0.27 + 0.10 * rnd(2.0), tilt = (rnd(3.0) - 0.5) * 1.1, ring = step(0.42, rnd(4.0));
    vec2 at = vec2(side * wide * (0.02 + 0.16 * rnd(5.0)), -0.02 + 0.08 * rnd(6.0));
    float accent = step(rnd(7.0), 0.72);
    world(c, p, at, r, accent, step(0.5, rnd(8.0)));
    vec2 q = p - at; q = vec2(q.x * cos(tilt) + q.y * sin(tilt), (q.y * cos(tilt) - q.x * sin(tilt)) * (3.2 + 2.0 * rnd(9.0)));
    float d = length(q) / r, on = ring * smoothstep(1.32, 1.36, d) * smoothstep(2.08, 2.02, d) * (1.0 - smoothstep(0.05, 0.03, abs(d - 1.72)));
    float v = 0.62 + 0.34 * sin(d * 26.0);
    over(c, vec3(v, 1.0 - accent, v), on * max(step(0.0, q.y), step(r, length(p - at))));
    vec2 moon = vec2(-side * wide * (0.26 + 0.12 * rnd(10.0)), -0.26 + 0.42 * rnd(11.0));
    world(c, p, moon, 0.05 + 0.06 * rnd(12.0), 1.0 - accent, 0.0);
    return c;
}
vec3 mountains(vec2 p) {
    vec3 c = vec3(0.0); if (rnd(1.0) < 0.5) stars(c, p + 0.02, 0.05);
    sun(c, p, vec2(wide * (rnd(2.0) - 0.5) * 0.62, -0.20 + 0.10 * rnd(3.0)), 0.12 + 0.08 * rnd(4.0), 0.30 + 0.12 * rnd(5.0));
    float mist = step(0.5, rnd(6.0)), peaks = 0.75 + 0.6 * rnd(7.0);
    for (int n = 0; n < 5; n++) {
        float i = float(n), h = -0.03 + 0.115 * i - (0.62 - 0.085 * i) * peaks * (fbm(vec2(p.x * (2.1 + i * 0.45) + i * 13.0 + seed, i * 2.5 + 0.5)) - 0.42);
        float dep = p.y - h, rock = relief(vec2(p.x * (5.0 + i) + i * 9.0 + seed, p.y * (6.0 + i))), snow = exp(-max(dep, 0.0) * 9.0);
        float v = (0.80 - 0.15 * i) * rock * (0.45 + 0.55 * snow) + 0.10 * mist * smoothstep(0.0, 0.3, dep), tint = float(n == 2);
        over(c, vec3(v, tint, mix(1.0 - v, 0.25 + v, tint)), soft(-dep));
    }
    return c;
}
// pines in rows, the near ones dark, with mist between the rows
vec3 forest(vec2 p) {
    vec3 c = vec3(0.0); stars(c, p, 0.05);
    sun(c, p, vec2(wide * (rnd(2.0) - 0.5) * 0.6, -0.20 + 0.12 * rnd(3.0)), 0.14 + 0.10 * rnd(4.0), 0.36);
    for (int n = 0; n < 4; n++) {
        float i = float(n), h = 0.06 + 0.125 * i - (0.42 - 0.06 * i) * (fbm(vec2(p.x * (1.4 + 0.3 * i) + i * 13.0 + seed, i * 2.5 + 0.5)) - 0.46), dep = p.y - h;
        float v = n == 0 ? 0.62 : n == 1 ? 0.40 : n == 2 ? 0.17 : 0.03, on = soft(-dep), shade = 1.0;
        if (n > 0) for (int j = 0; j < 2; j++) {                        // two rows of trees, one between the other
            float s = 0.085 + 0.045 * i, q = p.x / s + 0.5 * float(j) + rnd(20.0 + i), k = floor(q), r = h2(vec2(k + 3.0 * float(j), i + seed));
            float x = fract(q) - 0.5 - 0.16 * (r - 0.5), t = s * (1.5 + 1.3 * r), y = (dep + t) / t, tier = y * 4.0;
            float half_ = 0.02 + 0.055 * floor(tier) + 0.15 * fract(tier);
            float tree = step(0.0, y) * step(y, 1.6) * step(abs(x), half_);
            on = max(on, tree); shade = mix(shade, x < 0.0 ? 1.0 : 0.38, tree);
        }
        float mist = smoothstep(0.02, 0.24, dep), up = (0.14 + 0.22 * i) * shade * (1.0 - 0.78 * smoothstep(-0.08, 0.20, dep));     // on a dark surface the near ones have the light
        v = mix(v, 0.50 - 0.10 * i, mist * step(i, 2.5));
        over(c, vec3(up, float(n == 1), n == 1 ? 0.75 - v : 1.0 - v), on);
    }
    return c;
}
vec3 city(vec2 p) {
    vec3 c = vec3(0.0); if (rnd(1.0) < 0.6) stars(c, p, 0.07);
    vec2 at = vec2(wide * (rnd(2.0) - 0.5) * 0.6, -0.16 + 0.08 * rnd(3.0)); float r = 0.19 + 0.08 * rnd(4.0);
    float bars = p.y > at.y + r * 0.1 ? step(0.32, fract((p.y - at.y) * 13.0)) : 1.0;
    over(c, lit(0.95), soft(length(p - at) - r) * bars);
    for (int n = 0; n < 3; n++) {
        float i = float(n), w = 0.150 + 0.03 * i, x = p.x + i * 0.37 + rnd(20.0 + i) * 5.0 + 20.0, k = floor(x / w), f = fract(x / w);
        float a = h2(vec2(k, i * 7.0 + seed)), b = h2(vec2(k + 5.0, i * 3.0 + seed)), top = -0.22 + 0.17 * i + 0.40 * a * a * (1.2 - 0.2 * i);
        top -= b > 0.72 ? 0.05 * step(abs(f - 0.45), 0.22) : 0.0;
        float mast = b < 0.16 ? step(abs(f - 0.45), 0.035) * step(top - 0.12, p.y) : 0.0;
        float body = step(top, p.y) * step(f, 0.94), side = step(0.66, f);
        float v = (n == 0 ? 0.34 : n == 1 ? 0.62 : 0.13) * (1.0 - 0.55 * side) * (1.0 - 0.5 * (p.y - top));
        over(c, dark(v), max(body, mast));
        vec2 g = vec2(f * w / 0.036, (p.y - top) / 0.052), e = fract(g);
        float lamp = step(h2(floor(g) + vec2(k * 3.0, i + seed)), n == 2 ? 0.5 : 0.26) * step(0.8, g.y) * step(f, 0.62) * step(0.05, f) * step(e.x, 0.66) * step(e.y, 0.62);
        over(c, lit(0.95), lamp * body);
    }
    return c;
}
vec3 sea(vec2 p) {
    vec3 c = vec3(0.0); stars(c, p, 0.06);
    float line = 0.06 + 0.08 * rnd(1.0), r = 0.15 + 0.10 * rnd(3.0); vec2 at = vec2(wide * (rnd(2.0) - 0.5) * 0.5, line - r * (0.35 + 1.0 * rnd(4.0)));
    sun(c, p, at, r, 0.26);
    float cloud = smoothstep(0.52, 0.72, fbm(vec2(p.x * 2.2 + seed, p.y * 13.0))) * smoothstep(-0.45, -0.1, p.y);
    over(c, dark(0.55), cloud * 0.9);
    float isle = line - 0.20 * max(0.0, fbm(vec2(p.x * 2.6 + seed * 1.7, 3.5)) - 0.46) * 2.4;
    over(c, dark(0.42 * relief(vec2(p.x * 9.0 + seed, p.y * 11.0)) + 0.06), soft(isle - p.y));
    float y = p.y - line;
    if (y > 0.0) {
        float far = 1.0 / (y + 0.05), wave = noise(vec2(p.x * (2.0 + far * 0.9) + seed, far * 5.5 + p.x * 0.5)), crest = smoothstep(0.58, 0.74, wave);
        float path = smoothstep(r * (0.75 + 2.2 * y), 0.0, abs(p.x - at.x)), glint = step(0.62 - 0.42 * path, wave) * step(0.08, path);
        c = dark(0.08 + 0.62 * crest);
        over(c, lit(0.9), glint);
        vec2 b = (p - vec2(at.x + (rnd(6.0) < 0.5 ? -1.0 : 1.0) * wide * (0.14 + 0.1 * rnd(5.0)), line + 0.13)) / 0.17;
        over(c, dark(0.95), step(abs(b.x), 0.42 - 0.9 * max(0.0, b.y)) * step(0.0, b.y) * step(b.y, 0.17));
    }
    vec2 b = (p - vec2(at.x + (rnd(6.0) < 0.5 ? -1.0 : 1.0) * wide * (0.14 + 0.1 * rnd(5.0)), line + 0.13)) / 0.17;
    float up = -0.06 - b.y, sail = step(0.0, up) * step(up, 1.0);
    over(c, dark(0.95), sail * step(0.03, b.x) * step(b.x, 0.42 * (1.0 - up)));
    over(c, dark(0.55), sail * step(b.x, -0.03) * step(-0.30 * (1.0 - up * 1.15), b.x));
    return c;
}
vec3 dunes(vec2 p) {
    vec3 c = vec3(0.0); stars(c, p, 0.09);
    float side = rnd(1.0) < 0.5 ? -1.0 : 1.0;
    world(c, p, vec2(side * wide * (0.12 + 0.18 * rnd(2.0)), -0.20 + 0.06 * rnd(3.0)), 0.17 + 0.10 * rnd(4.0), 1.0, step(0.5, rnd(5.0)));
    for (int n = 0; n < 4; n++) {
        float i = float(n), f = 1.5 - 0.22 * i, x = p.x * f + rnd(30.0 + i) * 9.0, k = fract(x), a = 0.55 + 0.45 * h2(vec2(floor(x), i + seed));
        float s = k < 0.62 ? smoothstep(0.0, 1.0, k / 0.62) * 0.5 + 0.5 * k / 0.62 : 1.0 - smoothstep(0.0, 1.0, (k - 0.62) / 0.38);
        float h = 0.13 + 0.12 * i - (0.13 + 0.035 * i) * s * a, dep = p.y - h;
        float edge = 0.62 + 0.55 * dep + 0.05 * sin(dep * 34.0 + i), sunny = max(smoothstep(edge + 0.015, edge - 0.015, k), smoothstep(0.84, 1.0, k));
        float ripple = 0.86 + 0.14 * sin((dep * 95.0 / (1.0 + 2.0 * dep)) + 5.0 * noise(vec2(p.x * 4.0, dep * 6.0) + seed));
        float v = mix(0.07, (0.40 + 0.13 * i) * ripple * exp(-dep * 1.1), sunny);
        over(c, dark(v), soft(-dep));
    }
    return c;
}

void main() {
    float small = max(1.0, 1.3 * box.y / box.x);                        // a narrow picture shows it from further away
    wide = box.x / box.y * small; seed = more.y;
    vec2 p = vec2((qt_TexCoord0.x - 0.5) * wide, (qt_TexCoord0.y - 0.5) * small);
    float k = more.x;
    vec3 c = k < 0.5 ? planet(p) : k < 1.5 ? mountains(p) : k < 2.5 ? city(p) : k < 3.5 ? sea(p) : k < 4.5 ? dunes(p) : forest(p);
    c = clamp(c, 0.0, 1.0);
    if (more.z > 0.5) c = vec3(max(c.r, 0.05));
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
