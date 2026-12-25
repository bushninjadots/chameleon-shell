#version 440
#extension GL_GOOGLE_include_directive : require
// cybergirl-grains.vert — the smoking girl's grains: a drift of ash that gathers into her, moves with her, and drifts off where
// the pointer touches it. The mesh: grain.glsl. `figure` holds three pixels a grain (Cybergirl.js: PARTS): x and y in 16 bits
// each, her colour, and which part of her it belongs to: 0 body and head, 1 sleeve, 2 forearm, 3 hand, 4 cigarette (+8: a fine one).
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 hole; // x, y, r: a round thing in front of her (the music player); no grain is drawn on it
    vec2 res; // the item
    vec2 at; // where the bottom middle of the picture is, item px
    float qt_Opacity;
    float zoom; // item px for one pixel of the picture
    float time;
    float cyc; // second of the loop
    float since; // seconds since she began to smoke
    float form; // 0 ash .. 1 whole
    float gone; // 0 .. 1: how far all of her has come apart
    float dpr;
    float first; // the first grain of this mesh
    float count; // grains in this mesh
    float share; // of the grains that are drawn: with fewer, each is a little larger
    float mask; // 1: draw only the shape of her raised arm, which `cover` hands to the grains behind it
    float lighten; // the exponent that lightens her colours: grains let the wallpaper through
    float bed; // height of the ash along the bottom edge
    vec4 skin; // the wallpaper's colours at full light; w: 0 her own colours .. 1 these
    vec4 shade;
    vec4 glint;
    vec2 texels; // the figure file, px
};
layout(binding = 1) uniform sampler2D figure;
layout(binding = 2) uniform sampler2D field;
layout(binding = 3) uniform sampler2D cover;
#include "cybergirl.glsl"
#include "grain.glsl"

vec3 pixel(float i) {
    float y = floor(i / texels.x);
    return floor(texture(figure, (vec2(i - y * texels.x, y) + 0.5) / texels).rgb * 255.0 + 0.5);
}
void place(vec2 p, float size, float col) {
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    bool dot = size * dpr > 2.0; // smaller ones are square: a pixel or two
    if (dot) vDot = vec3(corner * (size + 1.0), size * 0.5);
    gl_Position = qt_Matrix * vec4(p + corner * (dot ? size + 1.0 : size), 0.0, 1.0);
}

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, count), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0);
    vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    float px = i * 3.0;
    if (px + 2.0 >= texels.x * texels.y) return;
    vec3 a = pixel(px), b = pixel(px + 1.0), k = pixel(px + 2.0);
    if (k.g > 254.0) return; // an empty place at the end of the file
    float fine = step(8.0, k.g), c = cyc;
    int part = int(k.g - 8.0 * fine + 0.5);
    vec2 g = vec2(a.r * 256.0 + a.g, a.b * 256.0 + b.r) / 32.0;
    vec3 hue = vec3(b.gb, k.r) / 255.0;
    vec3 rr = rnd3(i, 0.0);
    float r = rr.x, r2 = rr.y, r3 = rr.z;
    vec2 q;
    float ember = 0.0, hidF = 0.0;
    vec3 paper = vec3(0.0);
    float fall = 0.0;
    if (part == 0) {
        q = body(lid(g, c), c);
    } else if (part == 1) q = elbow(g, c);
    else if (part == 2) q = armP(g, c);
    else if (part == 3) q = handP(g, c);
    else {
        vec2 lv = g - 100.0;
        float cl = coal(c), en = ashEnd(c), y = lv.y / 4.9;
        float n1 = fract(sin(dot(floor(lv * vec2(0.9, 1.3)), vec2(12.9, 78.2))) * 43758.5), edge = cl + 1.3 * sin(y * 5.0 + cl) + 0.8 * (n1 - 0.5);
        float sh = 0.40 + 0.72 * pow(max(0.0, 1.0 - pow(abs(y + 0.30) / 1.3, 2.0)), 0.8); // round, lit from above
        vec3 rim = vec3(0.35, 0.95, 0.95) * S(-0.62, -0.95, y) * 0.55;
        if (lv.x < -14.0) {
            paper = mix(vec3(0.80, 0.55, 0.31), vec3(0.93, 0.74, 0.50), step(0.72, n1)) * sh + rim * 0.6;
            paper *= 1.0 - 0.35 * S(1.2, 0.0, abs(lv.x + 16.0));
        } // cork filter and its band
        else if (lv.x < edge) {
            paper = vec3(0.93, 0.93, 0.90) * sh * (0.95 + 0.08 * n1) + rim;
            paper *= mix(vec3(0.50, 0.36, 0.25), vec3(1.0), S(0.0, 5.5, edge - lv.x));
        } // paper, scorched towards the coal
        else {
            float d = lv.x - edge;
            ember = S(3.6, 0.4, d) + 0.35 * step(0.86, n1) * step(d, 7.0);
            paper = mix(vec3(0.62, 0.62, 0.64), vec3(0.26, 0.26, 0.29), n1) * sh;
            lv.y *= 1.0 - 0.10 * S(2.0, 8.0, d);
            lv.y += 0.5 * sin(lv.x * 1.7);
        }
        q = cigP(lv, c);
        if (lv.x > -7.0 && lv.x < 5.0) hidF = 1.0;
        if (lv.x < 0.0) hidF = max(hidF, max(1.0 - S(0.35, 0.75, lift(c)), step(lv.x, -40.0 + 1.2 * y) * S(0.93, 0.99, lift(c))));
        if (lv.x > en) {
            hidF = 1.0;
            float a = c - 15.1 - 0.32 * step(0.5, r); // ash knocked off: it drops and breaks up
            if (a > 0.0 && a < 1.5 && lv.x < 80.0 && r2 < 0.7) {
                hidF = S(0.8, 1.5, a);
                fall = 1.0;
                q = cigP(lv, 15.1) + vec2((r - 0.5) * 46.0 * a + 6.0 * sin(a * 7.0 + r3 * 6.0) * a, 190.0 * a * a * (0.55 + 0.5 * r2) + 10.0 * a);
                ember *= S(0.5, 0.0, a);
            }
        }
    }
    vec2 F = scr(q);
    float up = clamp((1330.0 - q.y) / 850.0, 0.0, 1.0);
    float X = fract(g.x / 1080.0 * 3.17 + r3) * (res.x + 40.0) - 20.0;
    float hill = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(X * 0.0071 + 1.3 + sin(X * 0.0043) * 2.0), 2.0) + 0.18 * sin(X * 0.031);
    vec2 D = vec2(X, res.y + 2.0 - pow(r2, 2.6) * bed * hill - 3.0 * r);
    float e = clamp((form - 0.62 * (0.62 * up + 0.38 * r)) / 0.38, 0.0, 1.0);
    e = e * e * (3.0 - 2.0 * e);
    vec3 fl = fld(F);
    float ts = clamp((max(fl.x, gone) - 0.42 * r) / 0.58, 0.0, 1.0);
    ts = ts * ts * (3.0 - 2.0 * ts);
    e *= 1.0 - ts * (0.34 + 0.5 * r2);
    D.x = mix(D.x, F.x + (X / res.x - 0.5) * 840.0 * zoom * 1.5, ts);
    float at_ = 840.0 * zoom, B = sin(e * 3.14159), s = time * 1.7 + r * 5.0 + e * 6.0;
    vec2 p = mix(D, F, vec2(e, 1.0 - pow(1.0 - e, 1.7)));
    vec2 w = wave(p * 0.42 + r * 7.0, time * 0.9), w2 = wave(p * 1.3 + r * 40.0, time * 1.3);
    p += B * at_ * (w * 0.12 + w2 * 0.03 + vec2(cos(s), 0.45 * sin(s)) * 0.08) + fl.yz * (0.25 + 0.5 * r3) * ts;
    float lu = max(hue.r, max(hue.g, hue.b)), dk = 1.0 - S(0.04, 0.16, lu);
    // she keeps shedding: a few grains let go, trail off and come back, more towards her edges
    float sh = step(0.93 + 0.05 * fine, r3) * e * (1.0 - dk) *
               (part == 4   ? 0.0
                : part == 3 ? 0.25
                            : 1.0),
          cy = fract(time * (0.10 + 0.10 * r2) + r * 13.0), di = cy * cy;
    p += sh * di * at_ * (0.16 * wave(F * 0.55, time * 0.8) + vec2(0.05, -0.13)) + e * w2 * 0.22 * (1.0 - fine);
    float hid = 0.0;
    if (mask < 0.5 && part == 0) {
        float m = texture(cover, F / res).a;
        hid = S(0.45, 0.8, m) * S(0.55, 0.9, e) * (1.0 - sh * di);
    }
    if (mask > 0.5) { // only where her arm is, for the grains behind it
        if (e < 0.6 || ts > 0.5 || hidF > 0.5 || fall > 0.5) return;
        vColor = vec4(1.0);
        place(p, max(2.0, 6.0 * zoom) / sqrt(share), col);
        return;
    }
    // her own colours, lifted a little because grains let the wallpaper through
    vec3 on = pow(hue, vec3(lighten)) * (0.92 + 0.2 * r2);
    float cyan = S(0.12, 0.45, min(hue.g, hue.b) - hue.r);
    on += cyan * 0.10;
    if (part == 0) {
        on *= 1.0 - 0.86 * S(0.25, 0.6, shut(g, c));
        float o = blow(c);
        vec2 d = (g - vec2(533.0, 817.0)) / vec2(8.5, 3.6);
        on *= 1.0 - 0.9 * o * (1.0 - S(0.6, 1.2, length(d)));
    }
    float dr = drag(c), t0 = 0.75 + 0.25 * sin(time * 9.0) * sin(time * 5.3);
    if (part == 4) {
        on = paper;
        float fl = 0.72 + 0.28 * sin(time * (3.0 + 5.0 * r) + r2 * 40.0);
        vec3 hot = mix(vec3(0.98, 0.30, 0.05), vec3(1.0, 0.70, 0.28), clamp(dr * t0 * 1.1 * r3 + 0.35 * dr, 0.0, 1.0));
        on = mix(on, hot * (0.85 + 0.45 * dr) * fl, clamp(ember, 0.0, 1.0) * (0.55 + 0.45 * dr));
    }
    // the ember lights what is near it
    vec2 et = scr(tip(c));
    float dl = length(F - et) / zoom;
    on += vec3(1.0, 0.42, 0.12) * (0.05 + 0.42 * dr * t0) * exp(-dl * dl / 7000.0) * (0.35 + on) * (part == 4 ? 0.0 : 1.0);
    if (skin.w > 0.0) {
        float l = pow(lu, 0.8);
        vec3 h = mix(shade.rgb, skin.rgb, S(0.1, 0.6, l));
        h = mix(h, vec3(1.0), 0.45 * S(0.75, 1.0, l));
        h = mix(h, glint.rgb, S(0.25, 0.5, hue.r - max(hue.g, hue.b)));
        on = mix(on, part == 4 ? on : h * pow(l, 0.9) * 1.15, skin.w);
    }
    float pick = fract(r * 17.0);
    vec3 dust = mix(pick < 0.55   ? vec3(0.42, 0.50, 0.58)
                    : pick < 0.86 ? vec3(0.20, 0.72, 0.74)
                                  : vec3(0.80, 0.24, 0.30),
                    pick < 0.55   ? shade.rgb
                    : pick < 0.88 ? skin.rgb
                                  : glint.rgb,
                    skin.w);
    vec3 ash = dust * 0.5 * (0.25 + 1.5 * pow(r2, 2.6) * r3) * (0.6 + 0.8 * hill) * (1.0 - 0.8 * dk);
    vec3 cc = mix(ash, on, min(1.0, max(e * e, ts * B * 1.1)));
    cc += dust * 0.12 * ts * B * (1.0 - dk) * (0.4 + 1.2 * r3);
    float al = mix(0.8, 0.94, e) * (1.0 - sh * di * 0.85) * (1.0 - hid) * (1.0 - hidF);
    al *= part == 4 ? mix(0.10, 1.0, e * e) : 1.0;
    if (al < 0.02 || distance(p, hole.xy) < hole.z) return;
    float size = (part == 4 ? 1.15 + 0.5 * fall : mix(2.0, 1.25, fine)) * max(zoom, 0.42) / 0.64 * (0.85 + 0.4 * fract(r * 31.0)) *
                 mix(1.0, mix(1.0, 1.7, e), dk * (1.0 - fine)) / sqrt(share);
    al *= min(1.0, size * dpr);
    vColor = vec4(min(cc, 1.0), al * qt_Opacity);
    place(p, max(size, 1.0 / dpr), col);
}
