#version 440
#extension GL_GOOGLE_include_directive : require
// cybergirl-smoke.vert — her smoke: the breath she blows up at the screen, and the thread off the cigarette. Every grain is worked
// out from the moment it was born, so nothing is remembered between two pictures. The mesh: grain.glsl.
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
    vec4 haze; // the smoke's colour; w: how dense it is
};
layout(binding = 1) uniform sampler2D field;
#include "cybergirl.glsl"
#include "grain.glsl"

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
    float kind = fract(i * 0.6180339887);
    vec3 rr = rnd3(i * 1.37 + 11.0, 0.0), r5 = rnd3(i * 2.11 + 500.0, 0.0);
    float al = 0.0, size = 1.0;
    vec2 p;
    if (kind < 0.74) {
        bool lk = kind < 0.035; // a thin curl that slips out while she holds the breath
        float tb = lk ? 6.9 + 1.3 * rr.x : 8.98 + 3.5 * pow(rr.x, 1.25), a = mod(cyc - tb, LOOP), life = lk ? 2.6 : 5.8 + 1.8 * rr.y;
        if (a > life || since < a || (form < 0.5 && a < 0.4)) return;
        float ph = rr.y * 6.283, rad = mix(sqrt(rr.z), 0.55 + 0.45 * rr.z, step(0.35, r5.z)), k = (tb - 8.98) / 3.5;
        vec2 off = vec2(cos(ph), sin(ph) * 0.8) * rad;
        vec2 m = body(MOUTH, tb) + vec2(-7.0, -1.0);
        if (lk) {
            vec2 q = m + vec2(10.0 * a + off.x * (2.0 + 7.0 * a), -(12.0 * a + 15.0 * a * a) + off.y * 3.0);
            q += curl(q * 1.6 + vec2(0.0, -a * 20.0), time * 0.8 + tb) * 5.0 * a;
            p = scr(q);
            size = 1.2;
            al = S(0.0, 0.1, a) * (1.0 - S(0.7, life, a)) * 0.20;
        } else {
            float push = (1.0 - 0.55 * k) * (1.0 + 0.13 * sin(tb * 9.0) + 0.08 * sin(tb * 23.0)); // hard at first, then the breath runs out
            float go = 430.0 * push * (1.0 - exp(-a * 1.7)) + 34.0 * a, far = 1.0 - exp(-a * 0.74 * (0.6 + 0.4 * push)),
                  per = 1.0 / (1.0 - 0.90 * far);
            vec2 d = vec2(135.0 * (1.0 - exp(-go / 150.0)) + 0.05 * go, -go * S(-50.0, 190.0, go));
            float wid = (3.2 + go * 0.125 + 15.0 * a) * pow(per, 0.80); // a narrow jet that opens as it slows and comes closer
            vec2 q = m + d + off * wid * (0.55 + 0.6 * rr.x);
            // the jet rolls up at its edge: slow big folds first, small ones on top of them
            float am = S(12.0, 230.0, go) * (1.0 + 0.30 * a);
            vec2 mt = vec2(q.x * 0.55 + k * 70.0, q.y * 0.55 + tb * 95.0);
            vec2 w1 = curl(mt * 0.62, time * 0.35);
            q += w1 * am * 27.0 * pow(per, 0.42);
            vec2 w2 = curl(mt * 1.7 + w1 * 22.0 + 7.0, time * 0.5);
            q += w2 * am * 12.0 * pow(per, 0.42);
            q += (r5.yz - 0.5) * (1.5 + 6.0 * a);
            // thin sheets with gaps between them, not a filled cloud
            float sheet = 0.5 + 0.5 * sin(ph * 3.0 + tb * 7.0 + 2.2 * sin(tb * 3.1 + ph));
            sheet = mix(0.22, 1.35, sheet * sheet) * (0.45 + 0.55 * S(-0.5, 0.6, sin(tb * 5.3 + ph * 1.0)));
            p = scr(q);
            float nr = S(0.6, 3.8, a);
            size = mix(1.1, mix(1.6, 5.0, r5.y * r5.y), nr);
            al = S(0.0, 0.03, a) * (1.0 - S(life * 0.35, life, a)) * mix(0.40, 0.34, nr) * (0.75 + 0.45 * push) * mix(1.0, sheet, S(0.15, 0.9, a));
            if (r5.x > 0.94) {
                size = mix(4.0, 62.0, S(0.0, 3.2, a)) * (0.6 + 0.8 * r5.z) * zoom / 0.55;
                al *= mix(0.22, 0.075, S(0.0, 1.4, a));
            } // soft body behind the grains
        }
    } else {
        float per = 6.5, a = mod(time - rr.x * per, per), tb = cyc - a;
        if (since < a || form < 0.4) return;
        tb = mod(tb + LOOP, LOOP);
        float born = time - a, s = rr.y - 0.5, loose = step(0.72, rr.z);
        vec2 e = tip(tb);
        // a smooth ribbon at first, then it wavers, folds over and breaks up
        float hgt = 30.0 * a + 50.0 * (1.0 - exp(-a * 1.1)) + 4.0 * a * a, tu = S(35.0, 190.0, hgt);
        vec2 q = e + vec2(s * (2.4 + hgt * 0.085) + 7.0 * a, -hgt) + (r5.xy - 0.5) * (1.2 + loose * tu * 14.0);
        vec2 mt = vec2(q.x * 0.8 + s * 26.0 * tu, q.y * 0.8 + time * 24.0);
        vec2 w1 = curl(mt * 0.72, born * 0.55);
        q += w1 * vec2(1.0, 0.55) * (3.0 * S(8.0, 60.0, hgt) + 21.0 * tu);
        q += curl(mt * 2.1 + w1 * 14.0, born * 0.6 + 3.0) * 5.5 * tu;
        p = scr(q);
        size = mix(1.1, 1.5, tu);
        al = S(0.0, 0.12, a) * (1.0 - S(1.6, per, a)) * 0.40 * (1.0 - 0.65 * drag(tb)) / (1.0 + length(tip(tb + 0.05) - e) * 0.55);
    }
    vec3 f = fld(p);
    p += f.yz * (1.6 + 1.6 * r5.x);
    f = fld(p);
    p += f.yz * 0.8 + wave(p * 1.2 + rr.x * 50.0, time) * f.x * 26.0;
    al *= 1.0 - 0.55 * f.x;
    vec3 tint = haze.rgb * (0.82 + 0.3 * r5.z);
    float glow = drag(cyc);
    if (kind >= 0.74) {
        float dl = length(p - scr(tip(cyc))) / zoom;
        tint = mix(tint, vec3(1.0, 0.62, 0.35), 0.7 * exp(-dl / 28.0));
    }
    al *= haze.w * (1.0 - S(0.25, 0.85, gone) * (kind < 0.74 ? 0.5 : 1.0));
    size *= sqrt(max(zoom, 0.42) / 0.64);
    size = max(size, 1.0 / dpr) / sqrt(share);
    if (al < 0.003 || distance(p, hole.xy) < hole.z) return;
    vColor = vec4(min(tint, 1.0), al * qt_Opacity);
    place(p, size, col);
}
