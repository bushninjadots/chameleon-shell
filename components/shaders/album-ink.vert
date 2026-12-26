#version 440
#extension GL_GOOGLE_include_directive : require
// album-ink.vert — an album cover in grains of ink (modules/sleeper/AlbumInkFigure.qml). The mesh: grain.glsl. A grain's number is its
// place in the cover, `per` to a row, and it takes its colour from the picture there: any cover works as it is. It gathers from ash
// along the bottom edge, out of the music player or on the wind, turns into the next cover, is worn away by the song, and drifts off where the pointer goes.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 hole; // x, y, r: the music player's cover; no grain is drawn on it
    vec2 res; // the item
    vec2 at; // the middle of the cover, item px
    vec2 lag; // the same, a little behind: moved by hand, the grains come after one by one
    vec2 cropA; // the part of each picture that is its square middle
    vec2 cropB;
    float qt_Opacity;
    float side; // px of the cover
    float time;
    float form; // 0 nothing .. 1 whole
    float gone; // 0 .. 1: how far all of it has come apart
    float morph; // 0 the first picture .. 1 the second
    float wear; // 0 .. 1: how much of it the song has worn away
    float spin; // of the record, radians
    float shape; // 0 cover, 1 record, 2 torn
    float way; // 0 ash, 1 the player, 2 smoke
    float loose;
    float power;
    float beat;
    float ring; // how far the ring of the last beat has run, in half covers
    float grain; // px
    float per;
    float first;
    float count;
    float dpr;
    vec4 skin; // the wallpaper's colours at full light; w: 0 the cover's own colours .. 1 these
    vec4 shade;
    vec4 glint;
};
layout(binding = 1) uniform sampler2D coverA;
layout(binding = 2) uniform sampler2D coverB;
layout(binding = 3) uniform sampler2D field;
#include "sleeper.glsl"
#include "grain.glsl"

float S(float a, float b, float x) {
    float t = clamp((x - a) / (b - a), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
} // like smoothstep, and a may be the larger one
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}
float cloud(vec2 p) { return 0.55 * noise(p) + 0.3 * noise(p * 2.1 + 7.0) + 0.15 * noise(p * 4.7 + 3.0); }
// what the pointer did around this spot. x: how loose, yz: how far pushed, px (128 is no push; Cybergirl.js: cell)
vec3 fld(vec2 p) {
    vec3 f = texture(field, p / res).rgb;
    return vec3(f.r, (f.gb * 255.0 - 128.0) / 127.0 * 90.0);
}

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, count), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0);
    vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    vec3 rr = rnd3(i, 0.0), r5 = rnd3(i, 5.0);
    float r = rr.x, r2 = rr.y, r3 = rr.z, row = floor(i / per);
    vec2 uv = clamp((vec2(i - row * per, row) + 0.5 + 1.1 * (vec2(r5.x, rr.y) - 0.5)) / per, 0.0, 1.0), c = uv * 2.0 - 1.0;
    float len = length(c), d; // d: how far inside its edge
    if (shape < 0.5) {
        vec2 k = abs(c) - 0.95;
        d = 0.05 - length(max(k, 0.0)) - min(max(k.x, k.y), 0.0) - 0.075 * cloud(uv * 13.0) * (0.4 + 0.6 * r2);
    } else if (shape < 1.5) {
        d = 0.985 - len - 0.02 * r2;
        if (len < 0.045) return;
    } else d = 0.96 - pow(pow(abs(c.x), 2.6) + pow(abs(c.y), 2.6), 1.0 / 2.6) - 0.62 * (cloud(uv * 3.4 + 2.0) - 0.22) - 0.10 * r2;
    if (d < 0.0) return;

    // the next cover: a front of loosened ink runs over this one
    float km = clamp((morph * 1.75 - 0.45 * uv.x - 0.3 * cloud(uv * 4.0) - 0.12 * r) / 0.75, 0.0, 1.0), mv = sin(km * 3.14159);
    mv *= mv;
    vec3 hue = mix(texture(coverA, 0.5 + (uv - 0.5) * cropA).rgb, texture(coverB, 0.5 + (uv - 0.5) * cropB).rgb, S(0.35, 0.65, km));
    float lum = dot(hue, vec3(0.3, 0.59, 0.11));
    if (shape > 0.5 && shape < 1.5) { // grooves, and light that stays where it is while the record turns
        float s = sin(spin), o = cos(spin);
        c = mat2(o, s, -s, o) * c;
        hue *= 1.0 + 0.10 * sin(len * 150.0) * S(0.10, 0.2, len);
        hue += 0.20 * pow(abs(cos(atan(c.y, c.x) + 0.75)), 14.0) * S(0.08, 0.3, len);
        hue *= 0.25 + 0.75 * S(0.05, 0.075, len);
    }
    vec2 q = c * (1.0 + 0.018 * beat);
    float rk = (len - ring) * 7.0;
    q += c / max(len, 0.05) * exp(-rk * rk) * 0.035 * S(1.5, 0.9, ring);
    vec2 F = mix(at, lag, 0.15 + 0.85 * r5.x) + q * side * 0.5;

    // worn away by the song: from its edges in, in patches
    float th = 0.04 + 0.92 * pow(clamp(S(0.0, 0.95, d * 0.95) * 0.62 + cloud(uv * 5.0 + 9.0) * 0.66 - 0.10 + 0.10 * (r - 0.5), 0.0, 1.0), 0.62);
    float left = wear > 0.0 ? 1.0 - S(th, th + 0.035, wear * 1.03) : 1.0;

    // where it comes from and goes to
    float X = at.x + (r5.y + r5.z - 1.0) * side * 1.5, up = clamp(0.5 - c.y * 0.5, 0.0, 1.0);
    float hill = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(X * 0.0113 + 1.3 + sin(X * 0.0073) * 2.0), 2.0);
    bool ash = way < 0.5, pour = !ash && way < 1.5, wind = way > 1.5;
    vec2 D = vec2(X, res.y + 1.0 - pow(r2, 2.6) * min(46.0, res.y * 0.055) * hill);
    if (pour) D = hole.xy + vec2(cos(r2 * 6.283), sin(r2 * 6.283)) * sqrt(r3) * hole.z * 0.7;
    if (wind) D = F + vec2(0.5 + 1.1 * r2, -0.28 - 0.55 * r3) * side + wave(F * 0.9 + r * 9.0, time * 0.5) * side * 0.16;
    float order = wind ? 0.62 * (1.0 - uv.x) + 0.38 * r : 0.6 * up + 0.4 * r;
    float e = clamp((form - 0.62 * order) / 0.38, 0.0, 1.0);
    e = e * e * (3.0 - 2.0 * e) * left;
    if (e < 0.002 && (!ash || form < 0.01)) return;
    vec3 fl = fld(F);
    float ts = clamp((max(fl.x, gone) - 0.42 * r) / 0.58, 0.0, 1.0), e0 = e;
    ts = ts * ts * (3.0 - 2.0 * ts);
    if (ash) e *= 1.0 - ts * (0.22 + 0.42 * r2);
    float B = sin(e * 3.14159), s = time * 1.7 + r * 5.0 + e * 6.0, z = min(side, 520.0);
    vec2 p = pour ? mix(D, F, e) + vec2(0.0, -side * 0.42) * B * (0.6 + 0.5 * r) : mix(D, F, vec2(e, wind ? e : 1.0 - pow(1.0 - e, 1.7)));
    if (ash) p.x = mix(p.x, F.x + (X - at.x) * 0.35, ts * (1.0 - e));
    vec2 w = wave(p * 0.42 + r * 7.0, time * 0.9), w2 = wave(p * 1.3 + r * 40.0, time * 1.3);
    p += B * z * (w * 0.13 + w2 * 0.035 + vec2(cos(s), 0.45 * sin(s)) * 0.07) * (pour ? 0.55 : 1.0);
    p += fl.yz * (0.35 + 0.6 * r3) * ts + ts * z * (w * 0.07 + w2 * 0.045) * (0.4 + r2); // the pointer
    p += mv * z * (w * 0.12 + w2 * 0.05 + vec2(0.05 * (r - 0.5), -0.05 * r2)); // the next cover
    // it keeps shedding, most at its rim
    float rim = S(0.22, 0.0, d), sh = step(1.0 - (0.02 + 0.10 * loose) * (0.35 + 2.4 * rim * rim), r3) * e0;
    float cy = fract(time * (0.08 + 0.09 * r2) + r * 13.0), di = cy * cy;
    p += sh * di * z * (0.10 + 0.22 * loose) * (0.7 * wave(F * 0.55, time * 0.8) + vec2(0.25, -0.6)) * (0.5 + r5.x);
    p += e * w2 * (0.25 + 3.2 * loose * loose) + e * w * loose * loose * 7.0 * (0.3 + rim);
    if (distance(p, hole.xy) < hole.z) return;

    vec3 tone = mix(mix(shade.rgb * 0.22, skin.rgb * 0.82, S(0.04, 0.62, lum)), mix(glint.rgb, vec3(1.0), 0.35), S(0.62, 0.95, lum));
    hue = mix(hue, tone, skin.w) * (0.93 + 0.16 * r5.z + 0.10 * beat);
    hue = mix(hue, hue * 0.72 + 0.12, (1.0 - e) * 0.6);
    float dust = ash ? S(0.02, 0.3, form) : S(0.0, 0.25, e);
    if (ash && r5.y > 0.10) dust *= mix(S(0.0, 0.30, e), 1.0, left); // what the song wore off fades as it falls; a little ash stays
    float al = mix(0.8 * dust, 0.96, e) * (1.0 - sh * di * 0.9) * mix(1.0, power, e) * (wind ? S(0.0, 0.55, e) : 1.0) * (1.0 - 0.35 * ts);
    if (al < 0.015) return;
    float size = grain * (0.78 + 0.55 * r5.y) * mix(0.8, 1.0, e);
    al *= min(1.0, size * dpr);
    vColor = vec4(min(hue, 1.0), al * qt_Opacity);
    size = max(size, 1.0 / dpr);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    bool dot = size * dpr > 2.0; // smaller ones are square: a pixel or two
    if (dot) vDot = vec3(corner * (size + 1.0), size * 0.5);
    gl_Position = qt_Matrix * vec4(p + corner * (dot ? size + 1.0 : size), 0.0, 1.0);
}
