#version 440
// reactor-flow.frag — the Corner Reactor's tendril bar (design/corner-reactor-handoff.md), one full-window pass:
//  1. flow: two stippled particle ribbons that leave the dial's rim and run outside the bar's top and bottom edges,
//     plus the orbit halo round the dial. Analytic, no particle state: streaks are hashed rows advected by an
//     integrated flow phase (host), bent by a curl field and the pointer; rows join as reach grows and reel back
//     into a spiral (curl) as it falls.
//  2. bar: a rounded body (radius 54 leading end that stretches into a droplet with the spring's velocity) whose top
//     and bottom edges ripple with the bass; an edge light; 2 px audio dots along both inner edges with the pointer
//     plume; and the dot spectrum visualiser (visRect) with peak markers and a faint reflection.
// Spectrum and peaks arrive as mat4s (ShaderEffect maps no arrays): 32 bins = specA (0-15) + specB (16-31).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    vec2 origin;        // the item's top left in the window: every position below is in window px
    float time;
    float dir;          // +1: the bar grows right of the dial, -1: left
    vec3 dial;          // centre x, y and r0 (dial base radius), window px
    vec4 barRect;       // full-length bar: x, y, w, h (window px)
    float reach;        // tendril front 0..1
    float barLen;       // bar spring (overshoots past 1, may dip under 0)
    float barVel;       // bar spring velocity (per second)
    float curl;         // 0..1 while closing: ribbons reel back into a spiral
    float flowPhase;    // integrated flow distance (px)
    float swirlPhase;   // integrated halo angle (rad)
    float flowOn;       // 0: no particles (reduced motion)
    float barAlpha;     // body opacity
    vec4 audio;         // bass, mids, highs, energy (0..1)
    vec4 mouse;         // x, y, vx, vy (item px, px/s)
    float mouseStrength;
    vec4 plume;         // x along the bar (window px), amount 0..1, side (-1 top, +1 bottom), unused
    vec4 visRect;       // visualiser area (window px); w = 0 hides it
    float visAlpha;
    float visMode;      // 0 dots, 1 bars, 2 mirror, 3 wave
    vec4 shelfBox;      // the shelf island: x, width, grown height, side (-1 rises above the bar, +1 drops below); w = 0 off
    float playing;
    mat4 specA;
    mat4 specB;
    mat4 peakA;
    mat4 peakB;
    vec4 inkA;          // decorative accent (ribbons, spectrum)
    vec4 inkB;          // secondary accent
    vec4 inkHi;         // hot particles, peak markers
    vec4 surface;
    vec4 hairline;
};

const float BAR_HALF = 54.0;

// polynomial smooth min: the neck where the shelf grows out of the bar
float smin(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }
float sdRoundBox(vec2 q, vec2 b, float r) { vec2 d = abs(q) - b + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }

float hash11(float n) { return fract(sin(n * 127.1 + 311.7) * 43758.5453); }

float m4(mat4 m, int k) {
    vec4 c = k < 4 ? m[0] : (k < 8 ? m[1] : (k < 12 ? m[2] : m[3]));
    int r = k - (k / 4) * 4;
    return r == 0 ? c.x : (r == 1 ? c.y : (r == 2 ? c.z : c.w));
}
float specAt(float f) { int k = int(clamp(f, 0.0, 31.0)); return k < 16 ? m4(specA, k) : m4(specB, k - 16); }
float peakAt(float f) { int k = int(clamp(f, 0.0, 31.0)); return k < 16 ? m4(peakA, k) : m4(peakB, k - 16); }

vec4 over(vec4 dst, vec4 src) { return src + dst * (1.0 - src.a); }
vec4 tint(vec4 c, float a) { return c * clamp(a, 0.0, 1.0); }   // colours arrive premultiplied

// a stipple dot at this pixel (3 px grid), 0..1 with a soft rim
float dot3(vec2 px) { return 1.0 - smoothstep(0.32, 0.5, length(fract(px / 3.0) - 0.5)); }

// streak brightness for a row of travelling particles at arc position s (head brightest)
float streak(float row, float s, float phase) {
    float h = hash11(row);
    float period = 38.0 + 70.0 * hash11(row + 5.3);
    float seg = fract((s - phase * (0.7 + 0.6 * h)) / period + h * 7.0);
    float len = 0.18 + 0.32 * hash11(row + 9.1);
    return seg < len ? seg / len : 0.0;
}

void main() {
    vec2 px = qt_TexCoord0 * res + origin;
    float r0 = dial.z;
    float bass = clamp(audio.x, 0.0, 1.0);
    float energy = clamp(audio.w, 0.0, 1.0);

    // local frame: u along the bar away from the dial centre, v down from the dial's centre line
    vec2 p = vec2((px.x - dial.x) * dir, px.y - dial.y);
    float start = r0 * 0.72;
    float L = barRect.z;
    float barX = max(barLen, 0.0);
    float R = start + L * barX;

    // pointer: a swirl and a drag within 110 px
    vec2 md = px - mouse.xy;
    float mdl = length(md);
    float mf = mdl < 110.0 ? pow(1.0 - mdl / 110.0, 2.0) * clamp(mouseStrength, 0.0, 1.0) : 0.0;
    vec2 stir = (vec2(-md.y, md.x) / (mdl + 1.0) * 14.0 + clamp(mouse.zw, vec2(-900.0), vec2(900.0)) * 0.012) * mf;
    stir.x *= dir;

    vec4 col = vec4(0.0);

    // ── 1. flow ──
    if (flowOn > 0.5) {
        // curl field: a slow swirl displacement (about 45 px/s of drift in the prototype)
        vec2 cp = p + vec2(sin(px.y * 0.021 - time * 0.5 + px.x * 0.011), cos(px.x * 0.011 + time * 0.7 + px.y * 0.017)) * 5.0 + stir;
        float speedK = clamp((150.0 + 320.0 * bass + 900.0 * (1.0 - clamp(barX, 0.0, 1.0))) / 900.0, 0.0, 1.0);
        float dDial = length(cp);

        // ribbons: one lane above the top edge, one below the bottom edge
        float rch = clamp(reach, 0.0, 1.0);
        if (rch > 0.01) {
            float uEnd = start + L * max(clamp(barX, 0.0, 1.0), rch * 0.98) + 20.0;
            float front = 1.0 - smoothstep(uEnd - 176.0, uEnd - 26.0, cp.x);
            float rim = smoothstep(r0 * 0.85, r0 * 1.1, dDial);
            float k = smoothstep(0.0, start + 60.0, cp.x);
            for (int side = 0; side < 2; side++) {
                float s = side == 0 ? -1.0 : 1.0;
                float wave = (5.0 + 16.0 * energy) * sin(cp.x * 0.014 - time * 2.8 + s * 0.35) * k
                           + 3.0 * sin(cp.x * 0.05 - time * 4.0 + s) * k + s * bass * 6.0 * k;
                float base = mix(s * 40.0, s * BAR_HALF, k) + wave;
                float o = (cp.y - base) * s;                         // outward distance from the lane's edge
                if (o < 1.0 || o > 28.0) continue;
                float row = floor(o / 3.0) + s * 17.0;
                if (hash11(row + 2.2) > rch * 0.8) continue;   // rows join the flow as reach grows
                float dens = smoothstep(1.0, 3.0, o) * (1.0 - smoothstep(22.0, 27.0, o)) * exp(-(o - 3.0) / 10.0);
                float b = streak(row, cp.x, flowPhase);
                float a = b * dens * front * rim * (0.35 + 0.65 * b) * dot3(px);
                vec4 c = mix(inkA, inkB, hash11(row + 1.7));
                c = mix(c, inkHi, step(0.85, b) * speedK);
                col = over(col, tint(c, a * 0.9));
            }
        }

        // orbit halo round the dial: 20 % of the rows always orbit; the rest leave with reach and spiral back in
        float rin = r0 * 1.31, rout = r0 * 1.64;
        if (dDial > rin - 2.0 && dDial < rout + 2.0) {
            float o2 = clamp((dDial - rin) / (rout - rin), 0.0, 1.0);
            float ring = floor((dDial - rin) / 3.0) + 41.0;
            float orbit = 1.0 - 0.8 * rch;
            if (hash11(ring + 3.3) < orbit) {
                float ang = atan(cp.y, cp.x) + curl * (1.0 - rch) * (dDial - rin) / rin * 2.2;
                float b = streak(ring, ang * dDial, swirlPhase * dDial);
                float a = b * pow(1.0 - o2, 1.5) * (0.4 + 0.6 * b) * dot3(px);
                vec4 c = mix(inkA, inkB, hash11(ring + 1.1));
                col = over(col, tint(c, a * 0.8));
            }
        }
    }

    // ── 2. bar ──
    if (barX > 0.004 && barAlpha > 0.001) {
        float amp = 1.2 + 3.5 * bass + 2.0 * energy;
        float env = smoothstep(start, start + 80.0, p.x);
        float pl = plume.y * exp(-pow((p.x - (plume.x - dial.x) * dir) / 38.0, 2.0)) * 7.0;
        // a short bar is a drop leaving the dial's rim: its height follows its length until it is full
        float H = BAR_HALF * pow(clamp((R - start) / 120.0, 0.0, 1.0), 0.6);
        float yTop = -H - (amp * sin(p.x * 0.03 - time * 3.0) * env + (plume.z < 0.0 ? pl : 0.0));
        float yBot = H + (amp * sin(p.x * 0.03 - time * 3.0 + 1.7) * env + (plume.z > 0.0 ? pl : 0.0));
        float rr = min(H, (R - start) * 0.5);
        float stretch = clamp(barVel * 28.0, -18.0, 46.0);
        float d;
        if (p.x < R - rr) {
            d = max(start - p.x, max(yTop - p.y, p.y - yBot));
            if (p.x < start + 6.0 && abs(p.y) > H - 6.0)
                d = max(d, length(vec2(start + 6.0 - p.x, abs(p.y) - (H - 6.0))) - 6.0);
        } else {
            vec2 q = vec2((p.x - (R - rr)) / max(1.0, rr + stretch), p.y / max(1.0, H));
            d = (length(q) - 1.0) * rr;
        }
        // the shelf island: a rounded box that grows out of the bar's edge, joined to it by a smooth union so the two
        // read as one surface with a soft neck (k scales with the grown height so a just-opening shelf is a bulge)
        float dS = 1e5;
        if (shelfBox.w != 0.0 && shelfBox.z > 0.5) {
            float edge = shelfBox.w < 0.0 ? barRect.y : barRect.y + barRect.w;
            float y0 = edge + shelfBox.w * shelfBox.z, y1 = edge - shelfBox.w * 24.0;
            vec2 c = vec2(shelfBox.x + shelfBox.y * 0.5, (y0 + y1) * 0.5);
            dS = sdRoundBox(px - c, vec2(shelfBox.y * 0.5, abs(y0 - y1) * 0.5), 14.0);
            d = smin(d, dS, clamp(shelfBox.z * 0.16, 4.0, 28.0));
        }
        float inside = 1.0 - smoothstep(-0.6, 0.6, d);

        // leading-end glow while the bar moves
        float mv = clamp(abs(barVel) * 0.35, 0.0, 1.0);
        if (mv > 0.02) {
            float g = length(p - vec2(R + stretch, 0.0)) / 60.0;
            col = over(col, tint(inkA, 0.16 * mv * (1.0 - smoothstep(0.0, 1.0, g)) * (1.0 - inside)));
        }

        vec4 body = tint(surface, 0.96 * inside);
        // hairline outline + an accent edge light along the top
        float line = (1.0 - smoothstep(0.4, 1.1, abs(d)));
        body = over(body, tint(hairline, line));
        float un = (p.x - start) / max(1.0, R - start);
        float lightA = un < 0.15 ? mix(0.0, 0.5 + 0.5 * bass, un / 0.15)
                     : (un < 0.75 ? mix(0.5 + 0.5 * bass, 0.25, (un - 0.15) / 0.6) : mix(0.25, 0.0, (un - 0.75) / 0.25));
        float topLine = (1.0 - smoothstep(0.3, 1.0, abs(p.y - yTop))) * step(start + 30.0, p.x) * step(p.x, R - BAR_HALF) * smoothstep(2.0, 14.0, dS);
        body = over(body, tint(mix(inkA, inkB, smoothstep(0.15, 0.75, un)), lightA * topLine));

        // audio dots along both inner edges (and the pointer plume)
        if (inside > 0.5 && dS > 10.0 && p.x > start + 66.0 && p.x < R - 30.0 && mod(p.x, 4.0) < 2.0) {
            float bnd = specAt(clamp((p.x - start) / max(1.0, L), 0.0, 1.0) * 31.0) * 9.0 * (playing > 0.5 ? 1.0 : 0.3);
            float plumeH = plume.y * exp(-pow((p.x - (plume.x - dial.x) * dir) / 40.0, 2.0)) * 16.0;
            for (int side = 0; side < 2; side++) {
                float s = side == 0 ? -1.0 : 1.0;
                float h = bnd + (plume.z * s > 0.0 ? plumeH : 0.0);
                float n = min(5.0, floor(h / 3.5 + 0.5));
                float rel = s < 0.0 ? p.y - (yTop + 3.0) : (yBot - 3.0) - p.y;
                float j = floor(rel / 4.0);
                if (rel >= 0.0 && j < n && rel - j * 4.0 < 2.0)
                    body = over(body, tint(j > 2.0 ? inkB : inkA, (1.0 - j / 6.0) * 0.55));
            }
        }

        // spectrum visualiser (visMode): dots with peak markers + reflection, solid bars, a mirrored dot field or a
        // dotted wave; paused, every mode rests as a dim idle row
        if (visRect.z > 0.0 && visAlpha > 0.01) {
            vec2 vp = px - visRect.xy;
            if (vp.x >= 0.0 && vp.y >= 0.0 && vp.x < visRect.z && vp.y < visRect.w && mod(vp.x, 6.0) < 3.0) {
                float cols = floor(visRect.z / 6.0);
                float i = floor(vp.x / 6.0);
                float f = i / max(1.0, cols) * 27.0;
                float live = playing > 0.5 ? 1.0 : 0.0;
                float lv = max(1.0, floor(specAt(f) * 8.0 * live + 0.5));
                float pk = floor(peakAt(f) * 8.0 * live + 0.5);
                float base = visRect.w * 0.62;
                float up = base - vp.y;
                vec4 vc = vec4(0.0);
                if (live < 0.5) {                                   // idle: one dim row
                    if (up >= 0.0 && up < 3.0) vc = tint(inkA, 0.3);
                } else if (visMode < 0.5) {                         // dots
                    if (up >= 0.0) {
                        float j = floor(up / 4.0);
                        if (j < lv && up - j * 4.0 < 3.0) vc = j > 5.0 ? inkHi : (j > 2.0 ? inkB : inkA);
                        float py = up - pk * 4.0 - 3.0;
                        if (py >= 0.0 && py < 1.5) vc = tint(inkHi, 0.8);
                    } else {
                        float dn = -up - 2.0;
                        float j = floor(dn / 4.0);
                        if (dn >= 0.0 && j < lv * 0.5 && dn - j * 4.0 < 3.0) vc = tint(inkA, 0.25);
                    }
                } else if (visMode < 1.5) {                         // bars: solid columns, warmer toward the top
                    float h = lv * 4.0;
                    if (up >= 0.0 && up < h) vc = mix(inkA, inkB, up / 32.0);
                    float py = up - pk * 4.0 - 1.0;
                    if (py >= 0.0 && py < 1.5) vc = tint(inkHi, 0.85);
                } else if (visMode < 2.5) {                         // mirror: dots both ways from the centre line
                    float mid = visRect.w * 0.5;
                    float dd = abs(vp.y - mid);
                    float j = floor(dd / 4.0);
                    if (j < lv * 0.75 && dd - j * 4.0 < 3.0) vc = j > 3.0 ? inkHi : (j > 1.0 ? inkB : inkA);
                } else {                                            // wave: a dotted line driven by the bins
                    float mid = visRect.w * 0.5;
                    float wy = mid + sin(i * 0.9 + time * 4.0) * specAt(f) * visRect.w * 0.45;
                    float dd = abs(vp.y - wy);
                    if (dd < 1.6) vc = inkA;
                    else if (dd < 4.0 && mod(vp.y, 4.0) < 2.0) vc = tint(inkB, 0.35);
                }
                body = over(body, tint(vc, visAlpha * inside));
            }
        }
        col = over(col, body * barAlpha);
    }

    fragColor = col * qt_Opacity;
}
