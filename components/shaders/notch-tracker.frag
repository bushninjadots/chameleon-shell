#version 440

// notch-tracker.frag — the music as a hand-held motion tracker (modules/activity/ActivityTracker.qml): a fan of range rings
// on a phosphor screen, a sweep that leaves on every beat, and twelve contacts, one per band, that light up as the sweep
// passes and fade after it. The louder a band, the closer its contact.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 sweep;          // seconds since it left, seconds before it that the last one left, seconds it takes, music 0..1
    vec4 ink;            // the screen's colour
    vec4 hot;            // the contacts' middle
    vec4 nowA;           // how loud each band was when this sweep left
    vec4 nowB;
    vec4 nowC;
    vec4 lastA;          // and the sweep before
    vec4 lastB;
    vec4 lastC;
} u;

float pick(vec4 a, vec4 b, vec4 c, int i) {
    vec4 v = i < 4 ? a : i < 8 ? b : c;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec2 size;
// px from the foot of the fan; the fan is as wide as the item and as high
vec2 place(float turn, float far_) { return vec2(cos(turn) * size.x, sin(turn) * size.y) * far_; }
// where a band's contact stands: bass near the middle, the rest to both sides by turns
float bearing(int i) {
    float side = i - (i / 2) * 2 == 0 ? 1.0 : -1.0;
    return 1.5708 + side * (0.12 + 1.10 * float(i) / 11.0) + 0.16 * (hash(float(i) + 3.0) - 0.5);      // not in rank and file
}
float range_(float lv) { return 0.93 - 0.66 * lv; }

void contact(vec2 p, int i, float lv, float age, inout float glow, inout float core) {
    if (lv < 0.05 || age < 0.0) return;
    vec2 at = place(bearing(i), range_(lv) + 0.14 * (hash(float(i)) - 0.5));
    float r = 1.4 + 1.8 * lv;
    float d = length((p - at) * vec2(0.72, 1.0));
    float fade = exp(-1.9 * age) * (0.55 + 0.45 * lv);
    glow = max(glow, exp(-d * d / (r * r * 5.0)) * fade * 0.75);
    core = max(core, clamp(r + 0.5 - d, 0.0, 1.0) * fade);
}

void main() {
    size = vec2(u.resolution.x * 0.5, u.resolution.y - 1.0);
    vec2 p = vec2((qt_TexCoord0.x - 0.5) * u.resolution.x, (1.0 - qt_TexCoord0.y) * u.resolution.y);
    vec2 q = p / size;
    float r = length(q);
    float px = max(length(vec2(q.x / size.x, q.y / size.y)) / max(r, 0.001), 0.0001);      // how much r changes in one pixel
    float inside = clamp((1.0 - r) / px + 0.5, 0.0, 1.0);

    // the screen: range rings and bearings, faint
    float grid = 0.0;
    for (int k = 1; k <= 4; k++) {
        float d = abs(r - float(k) * 0.25 + (k == 4 ? px * 0.5 : 0.0)) / px;
        grid = max(grid, clamp(1.0 - d, 0.0, 1.0) * (k == 4 ? 0.55 : 0.26));
    }
    for (int k = 1; k <= 7; k++) {
        float turn = 3.14159 * float(k) / 8.0;
        vec2 way = normalize(place(turn, 1.0));
        float d = abs(p.x * way.y - p.y * way.x);
        grid = max(grid, clamp(1.0 - d, 0.0, 1.0) * 0.16 * smoothstep(0.12, 0.4, r));
    }

    // the sweep: a bright front going outward with light behind it
    float front = u.sweep.x / u.sweep.z;
    float behind = front - r;
    float wave = front < 1.35 ? (behind > 0.0 ? exp(-behind * 7.0) * 0.42 : 0.0) + 0.75 * clamp(1.4 - abs(behind) / px * 0.8, 0.0, 1.0) : 0.0;
    wave *= 1.0 - smoothstep(0.9, 1.35, front);

    float glow = 0.0, core = 0.0;
    for (int i = 0; i < 12; i++) {
        float lv = pick(u.nowA, u.nowB, u.nowC, i), old = pick(u.lastA, u.lastB, u.lastC, i);
        float lit = range_(lv) * u.sweep.z, was = range_(old) * u.sweep.z;
        contact(p, i, lv, u.sweep.x - lit, glow, core);
        if (u.sweep.x < was) contact(p, i, old, u.sweep.x + u.sweep.y - was, glow, core);
    }

    float music = u.sweep.w;
    float scan = 0.88 + 0.12 * step(1.0, mod(floor(p.y), 2.0));                       // the picture tube's lines
    float light = (max(grid, wave * music) * scan + 0.05 * (1.0 - r)) * inside;
    float spot = max(glow * scan, core) * music * inside;
    vec3 col = mix(u.ink.rgb, u.hot.rgb, clamp(core * 1.1, 0.0, 1.0) * step(0.001, spot));
    float a = clamp(max(light, spot), 0.0, 1.0);
    fragColor = vec4(col, 1.0) * a * u.qt_Opacity;
}
