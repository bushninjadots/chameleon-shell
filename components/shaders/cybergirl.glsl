// cybergirl.glsl — how the smoking girl moves (modules/sleeper/CybergirlFigure.qml): shared by cybergirl-grains, -smoke and -glow.vert.
// Everything follows from `cyc`, the second of an 18 s loop (Cybergirl.js: LOOP); positions are pixels of the picture she was made from.
// Needs time, cyc, at, zoom, res and the sampler `field` from the shader that includes it.
#include "sleeper.glsl"
const float LOOP = 18.0;
vec2 curl(vec2 p, float t) {
    p *= 0.02;
    vec2 v = vec2(0.0);
    float f = 1.0, a = 1.0;
    for (int i = 0; i < 4; i++) {
        float k = float(i) * 2.4 + 0.6;
        vec2 d = vec2(cos(k), sin(k)), n = vec2(-d.y, d.x);
        v += n * a * cos(dot(p, d) * f + t * (0.5 + 0.25 * float(i)) + k * 3.0);
        p += v * 0.45;
        f *= 1.7;
        a *= 0.62;
    }
    return v;
}
float S(float a, float b, float x) {
    float t = clamp((x - a) / (b - a), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
} // like smoothstep, and a may be the larger one
mat2 rot(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
} // turns clockwise on screen for a>0
// what she is doing at second c of the loop
float reach(float a, float b, float x) {
    float t = clamp((x - a) / (b - a), 0.0, 1.0);
    t = 1.0 - pow(1.0 - t, 1.35);
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
} // off quickly, arrives slowly
float lift(float c) { return reach(1.7, 3.75, c) - reach(6.15, 8.5, c); } // hand at her mouth
float liftE(float c) { return lift(c + 0.16); } // the elbow goes first
float liftW(float c) {
    return lift(c - 0.13) + 0.07 * (sin(clamp((c - 3.3) / 1.1, 0.0, 1.0) * 6.283) * -1.0) + 0.05 * sin(clamp((c - 7.6) / 1.3, 0.0, 1.0) * 6.283);
} // the wrist follows and settles
float drag(float c) { return S(3.95, 4.7, c) * (1.0 - S(5.7, 6.1, c)); } // pulling: the ember burns
float burn(float c) { return S(4.0, 6.1, c) - S(11.0, 17.8, c); } // how far the paper has burnt back
float taps(float c) {
    float a = c - 15.05, b = c - 15.42;
    return (a > 0.0 ? sin(a * 24.0) * exp(-a * 11.0) : 0.0) + (b > 0.0 ? 0.8 * sin(b * 24.0) * exp(-b * 11.0) : 0.0);
}
float blink(float c, float t) { return S(t, t + 0.07, c) - S(t + 0.10, t + 0.27, c); }
float lids(float c) {
    return clamp(0.24 * (S(1.7, 2.1, c) - S(3.5, 3.8, c)) + 0.80 * (S(3.9, 4.8, c) - S(6.5, 7.5, c)) + 0.42 * (S(8.9, 9.5, c) - S(12.6, 13.9, c)) +
                     0.92 * (blink(c, 1.45) + blink(c, 8.35) + blink(c, 14.3) + blink(c, 16.9)),
                 0.0, 0.94);
}
vec2 gaze(float c) {
    return vec2(4.5, 3.5) * (S(1.62, 1.70, c) - S(3.80, 3.9, c)) + vec2(2.5, -4.0) * (S(8.45, 8.55, c) - S(12.9, 13.0, c)) +
           vec2(5.0, 3.0) * (S(14.45, 14.53, c) - S(15.95, 16.03, c)) + vec2(0.5 * sin(time * 0.7), 0.0);
}
float leak(float c) { return S(6.7, 7.1, c) - S(7.9, 8.4, c); } // a little escapes while she holds it
float blow(float c) { return S(8.85, 9.15, c) * (1.0 - 0.45 * S(10.4, 12.2, c)) - 0.55 * S(12.2, 12.9, c); } // lips open, smoke out
float part_(float c) { return 0.55 * (S(3.2, 3.6, c) - S(3.75, 4.0, c)) + 0.30 * leak(c); }
float nod(float c) {
    return -0.62 * (S(2.7, 4.0, c) - S(6.0, 7.3, c)) + 0.12 * sin(clamp((c - 4.0) / 2.0, 0.0, 1.0) * 3.1416) + reach(7.7, 9.3, c) - S(11.8, 14.4, c) -
           0.16 * (S(14.5, 15.0, c) - S(15.8, 16.8, c));
} // -: down to the hand, +: chin up
float chest(float c) {
    return 1.25 * S(4.0, 6.3, c) - 0.12 * S(6.9, 8.2, c) - 1.13 * S(8.95, 12.7, c) - 0.18 * S(12.3, 13.2, c) + 0.18 * S(13.4, 15.0, c);
} // the breath she takes in, holds and lets go
float lean(float c) {
    return 0.8 * (S(2.3, 4.1, c) - S(6.2, 8.0, c)) - 1.0 * (S(7.8, 9.4, c) - S(11.9, 15.0, c)) + 0.16 * sin(time * 0.41) + 0.08 * sin(time * 0.93);
}
const vec2 MOUTH = vec2(546.0, 822.0), NECK = vec2(505.0, 905.0), P0 = vec2(925.0, 951.0), CD = vec2(0.952, 0.306), W0 = vec2(825.0, 1062.0),
           E0 = vec2(795.0, 1180.0);
vec2 turn(vec2 p, float n, float z) {
    vec2 q = NECK + rot(-0.078 * n) * (p - NECK);
    return q + vec2(-3.0 * n, -14.0 * n) * z + vec2(5.0 * min(n, 0.0), -4.0 * n);
}
vec2 head(vec2 p, float c) {
    float w = 1.0 - mix(S(838.0, 915.0, p.y), S(870.0, 1070.0, p.y), S(588.0, 622.0, p.x));
    vec2 e = (p - vec2(552.0, 700.0)) / vec2(185.0, 205.0);
    float z = sqrt(max(0.0, 1.0 - dot(e, e)));
    float h = S(560.0, 880.0, p.y) * S(0.62, 1.0, length(e * vec2(1.0, 0.9))); // the ends of her hair arrive late and swing past
    float n = nod(c) + 0.025 * sin(time * 0.8), l1 = nod(max(0.0, c - 0.16)), l2 = nod(max(0.0, c - 0.42));
    vec2 q = turn(p, n + h * (1.5 * (l1 - n) - 0.9 * (l2 - l1)), z);
    q += h * vec2(sin(time * 0.9 + p.y * 0.012) * 2.4 + cos(time * 0.53 + p.x * 0.02) * 1.4, sin(time * 0.7 + p.x * 0.02) * 0.8);
    return p + w * (q - p);
}
vec2 torso(vec2 p, float c) {
    float b = chest(c) + 0.20 * sin(time * 1.25), k = 1.0 - S(1010.0, 1330.0, p.y),
          sh = S(560.0, 250.0, p.x) * (1.0 - S(860.0, 1100.0, p.y)) + S(560.0, 720.0, p.x) * (1.0 - S(900.0, 1100.0, p.y)) * S(860.0, 960.0, p.y);
    return p + vec2((p.x - 520.0) * 0.011 * b * k, -(5.0 + 4.0 * sh) * b * k);
}
vec2 body(vec2 p, float c) {
    vec2 q = torso(head(p, c), c); // the jacket behind the arm gives way with it
    return q + liftE(c) * vec2(-30.0, -10.0) * S(765.0, 850.0, p.x) * S(985.0, 1060.0, p.y);
}
float fing(float c) { return liftW(c) * 0.70; }
float cigA(float c) {
    float k = lift(c);
    return atan(CD.y, CD.x) - 0.17 * liftW(c) - 0.03 * drag(c) * sin(time * 2.0) + 0.02 * sin(time * 1.3) + 0.17 * taps(c) -
           0.10 * (S(14.5, 15.0, c) - S(15.7, 16.5, c));
}
float hs(float c) { return 1.0 + 0.12 * lift(c); }
vec2 pivot(float c) {
    float k = lift(c);
    vec2 a = P0 + vec2(2.0 * sin(time * 0.8) + 1.2 * sin(time * 1.9), 3.0 * sin(time * 1.25 + 0.6) - 5.0 * chest(c)) +
             vec2(-6.0, 9.0) * (S(14.4, 15.0, c) - S(15.8, 16.8, c)) + vec2(0.0, 3.0) * taps(c);
    float g = cigA(c);
    vec2 m = body(MOUTH, c) + 37.0 * hs(c) * vec2(cos(g), sin(g));
    return mix(a, m, k) + vec2(16.0, 58.0) * sin(3.14159 * pow(k, 0.85)) + vec2(0.0, -7.0) * k * (1.0 - k);
}
vec2 handP(vec2 p, float c) { // two fingers open for the reach and close on the cigarette
    float f = S(905.0, 945.0, p.x - (p.y - 950.0) * 0.6) * S(968.0, 940.0, p.y);
    vec2 K = vec2(886.0, 962.0);
    p = mix(p, K + rot(0.16 * sin(3.14159 * lift(c)) - 0.10 * drag(c) + 0.10 * taps(c)) * (p - K), f);
    return pivot(c) + rot(-fing(c)) * (p - P0) * hs(c);
}
vec2 cigP(vec2 lv, float c) {
    float g = cigA(c);
    return pivot(c) + rot(g) * lv * hs(c);
}
float coal(float c) { return 73.0 - 8.0 * burn(c); } // where the paper ends
float ashEnd(float c) { return c < 4.0 ? 80.0 : c < 15.12 ? 80.0 : coal(c) + mix(2.5, 7.0, S(15.3, 17.9, c)); }
vec2 tip(float c) { return cigP(vec2(coal(c) + 2.0, 0.0), c); }
vec2 elbow(vec2 p, float c) {
    float k = liftE(c);
    return p + k * vec2(-104.0, -104.0) * (1.0 - 0.72 * S(1120.0, 1330.0, p.y)) * mix(1.0, 0.8, S(760.0, 870.0, p.x)) +
           vec2(4.0, -9.0) * sin(3.14159 * k) + vec2(0.0, -4.0) * chest(c);
}
vec2 armP(vec2 p, float c) {
    vec2 a = W0 - E0, A = handP(W0, c), B = elbow(E0, c), b = A - B;
    float L = length(a);
    vec2 u = a / L, v = vec2(-u.y, u.x), U = normalize(b), V = vec2(-U.y, U.x);
    float s = dot(p - E0, u), r = dot(p - E0, v);
    vec2 q = B + U * s * length(b) / L + V * r * hs(c);
    return mix(q, handP(p, c), S(0.62, 1.02, s / L));
}
vec2 lid(vec2 p, float c) {
    float o = lids(c);
    vec2 q = p;
    for (int i = 0; i < 2; i++) {
        vec2 m = i == 0 ? vec2(515.0, 731.0) : vec2(601.0, 777.0);
        float dx = p.x - m.x, sl = i == 0 ? 0.1 : 0.02, op = i == 0 ? 31.0 - 0.32 * dx : 17.0 - 0.05 * dx, wx = i == 0 ? 40.0 : 30.0;
        op = max(op, 6.0);
        float t = m.y + sl * dx - p.y, H = op * 2.7, w = 1.0 - S(0.42, 1.0, abs(dx) / wx);
        if (t > 0.0 && t < H && w > 0.0) {
            float s = op * (1.0 - o * w), n = t < op ? t * (1.0 - o * w) : s + (t - op) * (H - s) / (H - op);
            q.y = p.y + (t - n) + 4.0 * o * w * w * (1.0 - t / H);
        }
    }
    float b = max(max(blow(c), part_(c)), 0.0) - 0.30 * drag(c);
    vec2 d = p - vec2(533.0, 817.0);
    float w = 1.0 - S(0.35, 1.0, length(d / vec2(34.0, 30.0)));
    q += w * b * vec2(-0.30 * d.x + 2.0, d.y * 0.95) + w * drag(c) * vec2(-0.12 * d.x + 2.5, 0.0);
    q += drag(c) * (vec2(-5.0, -1.0) * (1.0 - S(0.2, 1.0, length((p - vec2(590.0, 812.0)) / vec2(26.0, 30.0)))) +
                    vec2(4.0, -1.0) * (1.0 - S(0.2, 1.0, length((p - vec2(492.0, 800.0)) / vec2(20.0, 34.0))))); // cheeks draw in
    vec2 g = gaze(c);
    q += g * (1.0 - S(0.35, 1.0, length((p - vec2(510.0, 712.0)) / vec2(17.0, 16.0)))) +
         g * 0.8 * (1.0 - S(0.35, 1.0, length((p - vec2(600.0, 767.0)) / vec2(14.0, 11.0))));
    return q;
}
float shut(vec2 p, float c) {
    float s = 0.0;
    for (int i = 0; i < 2; i++) {
        vec2 m = i == 0 ? vec2(515.0, 731.0) : vec2(601.0, 777.0);
        float dx = p.x - m.x, op = max(6.0, i == 0 ? 31.0 - 0.32 * dx : 17.0 - 0.05 * dx), t = m.y + (i == 0 ? 0.1 : 0.02) * dx - p.y,
              wx = i == 0 ? 34.0 : 26.0;
        s = max(s, S(0.0, 3.0, t) * S(op, op - 3.0, t) * (1.0 - S(0.55, 0.95, abs(dx) / wx)));
    }
    return s * lids(c);
}
vec2 scr(vec2 p) {
    p.x += 9.0 * lean(cyc) * clamp((1330.0 - p.y) / 800.0, 0.0, 1.0);
    return at + (p - vec2(540.0, 1320.0)) * zoom;
}
// what the pointer did to the grains around this spot. x: how loose, yz: how far they are pushed, px (128 is no push)
vec3 fld(vec2 p) {
    vec3 f = texture(field, p / res).rgb;
    return vec3(f.r, (f.gb * 255.0 - 128.0) / 127.0 * 90.0);
}
