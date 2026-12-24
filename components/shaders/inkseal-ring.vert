#version 440
#extension GL_GOOGLE_include_directive : require
// inkseal-ring.vert — the lock screen's ring (lock/SealInk.qml): a faint channel, the ink the keys dropped into it, their
// splashes, and the wet edge of the pour. Ink grain number f (0..1) belongs at angle f * PI from the bottom, on both sides,
// so a fill level is one number. Up to 12 events (a key, a deletion, the ring closing) say how the grains between two
// levels are moving; one grain follows the newest event that covers it. The CPU only moves the clocks (lock/Seal.js).
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 evA;          // four events each, one per row: from level, to level, age in ms, kind
    mat4 evB;          // kind -0.5..0.5: a drop falling there (in radii) · 10: running out · 20 + x: closing from level x
    mat4 evC;
    vec4 textCol;
    vec4 subCol;
    vec4 signalCol;
    vec4 onCol;
    vec4 warnCol;
    vec2 res;
    vec2 centre;
    float qt_Opacity;
    float cols;
    float first;       // the first grain of this mesh
    float radius;
    float thick;       // of the ink, px
    float digitY;      // where drops leave the time, px below the centre
    float level;
    float lean;        // the ink sways after a drop
    float wet;         // ms since a drop landed
    float check;       // 0..1 the password is being checked
    float spin;
    float ok;
    float bad;
    float burst;       // ms since the ring burst, -1: whole
    float burstLevel;
    float rest;
    float q;
    float ph;
    float kind;
    float light;
};
#include "inkseal-edge.glsl"

out gl_PerVertex { vec4 gl_Position; };

const float PI = 3.14159265, CHANNEL = 1500.0, INK = 9500.0, SPLASH = 192.0, EDGE = 3000.0, FALL = 175.0;

vec4 rowOf(mat4 m, float r) { return r < 0.5 ? vec4(m[0].x, m[1].x, m[2].x, m[3].x) : r < 1.5 ? vec4(m[0].y, m[1].y, m[2].y, m[3].y)
    : r < 2.5 ? vec4(m[0].z, m[1].z, m[2].z, m[3].z) : vec4(m[0].w, m[1].w, m[2].w, m[3].w); }
vec4 eventAt(float n) { return n < 3.5 ? rowOf(evA, n) : n < 7.5 ? rowOf(evB, n - 4.0) : rowOf(evC, n - 8.0); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5), i = floor(col / 3.0) + first;
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vColor = vec4(0.0); vDot = vec3(0.0);
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);
    float k = res.y / 660.0, sd = h(i, 1.0), alpha = 1.0, size = 2.5; vec2 pos; vec3 c;

    if (i < CHANNEL) {
        float a = (i + sd) / CHANNEL * 2.0 * PI, j = gauss(i, 2.0);
        float on = fract(a * 22.0 / (2.0 * PI) + j * 0.12) < 0.5 ? 1.0 : 0.0;       // amber stripes after a wrong password
        pos = centre + vec2(sin(a), cos(a)) * (radius + j * (1.2 + bad * 5.0) * k);
        alpha = mix(0.55, on, bad) * (1.0 - rest); c = mix(subCol.rgb, warnCol.rgb, bad); size = 1.5 + bad;
        if (kind > 1.5) alpha *= 1.0 - q; else if (kind > 0.5) alpha *= smoothstep(0.55, 1.0, q);
        pos = carried(pos, i, abs(j), q, ph, kind, res.y);
    } else if (i < CHANNEL + INK) {
        float n = i - CHANNEL, f = (n + 0.5) / INK, side = mod(n, 2.0) < 0.5 ? -1.0 : 1.0, home = f * PI * side;
        float j = gauss(n, 2.0), sd2 = h(n, 7.0);
        c = ok > sd * 0.95 + 0.02 ? onCol.rgb : signalCol.rgb;    // each grain flips by itself: a blend would pass through amber
        if (n > 0.0 && h(n, 9.0) < 0.1) c = mix(c, textCol.rgb, 0.45);
        if (burst >= 0.0 && f < burstLevel && f >= level) {
            float du = 520.0 + sd * 330.0, e = burst / du, s = burst / 1000.0;
            if (e >= 1.0) return;
            float sp = (70.0 + sd * sd * 520.0) * k, d = (1.0 - exp(-s * 3.4)) / 3.4;
            vec2 dir = vec2(sin(home), cos(home));
            pos = centre + dir * (radius + j * thick * 0.5) + (dir * sp + (vec2(gauss(n, 11.0), gauss(n, 13.0)) * 60.0 - vec2(0.0, 90.0)) * k) * d;
            pos.y += s * s * 430.0 * (0.4 + sd) * k;
            alpha = 1.0 - smoothstep(0.45, 1.0, e); c = warnCol.rgb;
        } else {
            vec4 ev = vec4(0.0, 0.0, 1e6, 0.0); bool has = false;
            for (int m = 0; m < 12; m++) {                    // newest last
                vec4 v = eventAt(float(m));
                if (f >= v.x && f < v.y) { ev = v; has = true; }
            }
            bool leaving = has && ev.w > 9.0 && ev.w < 11.0;
            if (f >= level && !leaving) return;
            float a = home, age = ev.z;
            if (leaving) {
                float du = 230.0 + abs(home) * 50.0 + sd * 80.0, e = clamp((age - sd * 50.0) / du, 0.0, 1.0);
                if (e >= 1.0) return;
                float v = min(1.0, e / 0.55), r = radius + j * thick * 0.5 * (1.0 - v * 0.5);
                a *= 1.0 - v * v;
                pos = centre + vec2(sin(a), cos(a)) * r;
                if (e > 0.55) { float w = (e - 0.55) / 0.45; pos.y += w * w * (60.0 + sd * 60.0) * k; alpha = 1.0 - w; }
            } else {
                bool falling = false;
                if (has && ev.w >= 19.0) {
                    float from = (ev.w - 20.0) * PI * side, e = clamp(age / (160.0 + (f - ev.x) / max(0.001, ev.y - ev.x) * 140.0), 0.0, 1.0);
                    a = mix(from, home, 1.0 - pow(1.0 - e, 3.0));
                } else if (has) {
                    float x0 = ev.w * radius, a0 = asin(clamp(ev.w, -0.9, 0.9)), t = age - sd * sd * 70.0;
                    if (t < 0.0) return;
                    if (t < FALL) {
                        float v = t / FALL; falling = true;
                        pos = centre + vec2(x0 + j * 6.0 * k * (1.0 - sd2 * 0.6), mix(digitY + gauss(n, 5.0) * 6.0 * k, cos(a0) * radius, v * v));
                    } else {
                        float e = clamp((t - FALL) / (170.0 + abs(home - a0) * 70.0 + sd2 * 70.0), 0.0, 1.0);
                        a = mix(a0, home, 1.0 - pow(1.0 - e, 3.0));
                    }
                }
                if (!falling) {
                    float tip = level < 1.0 ? clamp((level * PI - abs(a)) * radius / (9.0 * k) + 0.25, 0.0, 1.0) : 1.0;
                    float th = thick * 0.5 * (0.35 + 0.65 * sqrt(tip));
                    if (wet >= 0.0) th *= 1.0 + 0.5 * exp(-pow(wet / 170.0, 2.0)) * exp(-a * a * 3.0);
                    a += lean * pow(abs(a) / PI, 0.6) * (1.0 - check) * (1.0 - ok) * 0.55;
                    if (check > 0.0) { float w = mod(a - spin, 2.0 * PI); th *= 1.0 + check * (1.5 * exp(-w * w * 2.2) + 1.5 * exp(-pow(2.0 * PI - w, 2.0) * 9.0) - 0.28); }
                    pos = centre + vec2(sin(a), cos(a)) * (radius + j * th);
                }
            }
        }
        pos = carried(pos, n, sd, q, ph, kind, res.y);
        if (kind > 1.5) alpha *= 1.0 - smoothstep(0.8, 1.0, q);
        alpha *= mix(1.0, 0.35, rest);
        c *= light > 0.5 ? 1.0 : 0.84 + sd2 * 0.16;
    } else if (i < CHANNEL + INK + SPLASH) {
        float n = i - CHANNEL - INK; vec4 v = eventAt(floor(n / 16.0));
        if (v.y <= v.x || abs(v.w) > 1.0) return;
        float s = (v.z - FALL - 20.0) / 1000.0, life = 0.25 + sd * 0.25;
        if (s < 0.0 || s > life) return;
        float a0 = asin(clamp(v.w, -0.9, 0.9));
        pos = centre + vec2(v.w * radius, cos(a0) * radius - thick * 0.5)
            + vec2((h(i, 3.0) - 0.5) * 190.0 * s, (-60.0 - h(i, 4.0) * 170.0) * s + 310.0 * s * s) * k;
        alpha = min(1.0, (life - s) * 6.0); c = signalCol.rgb; size = 1.4 + h(i, 5.0) * 1.7;
    } else {
        if (kind < 0.5) return;
        float n = i - CHANNEL - INK - SPLASH, j = (abs(gauss(n, 2.0)) + abs(gauss(n, 5.0)) * 0.6); j *= j;
        float x = n / EDGE * res.x, y = frontY(x, q, ph, kind, res.y);
        pos = vec2(x, kind > 1.5 ? y + (j * 30.0 - 3.0) * k : y - (j * 30.0 - 3.0) * k);
        alpha = smoothstep(0.0, 0.08, q) * (1.0 - clamp(j * 0.35, 0.0, 1.0));
        c = mod(n, 7.0) < 0.5 ? textCol.rgb : signalCol.rgb; size = 2.2;
    }
    if (alpha < 0.012) return;
    float rd = size * 0.5 * max(1.0, k * 0.8);
    vColor = vec4(c, alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(pos + corner * (rd + 1.0), 0.0, 1.0);
}
