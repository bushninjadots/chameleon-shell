#version 440
// helix.frag — the lines of Inkhelix on the ribbons of helix.vert: wood grain with knots and thorns on the strands, twigs, curls
// and the dotted thread. What lies behind a near strand is dimmed here, so nothing has to be painted over (any surface works).
layout(location = 0) in vec4 vA;
layout(location = 1) in vec4 vB;
layout(location = 2) in vec4 vC;
layout(location = 3) in vec4 vD;
layout(location = 4) in vec4 vL0;
layout(location = 5) in vec4 vL1;
layout(location = 6) in vec4 vS;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 specA;        // the sound, bins 0..15
    mat4 specB;        // bins 16..31
    mat4 beatA;        // the kick over the last second and a half, newest first
    mat4 beatB;
    vec4 axis;         // centre x, y and the direction the helix runs in
    vec4 ink0;         // colours around the helix
    vec4 ink1;
    vec4 ink2;
    vec4 ink3;
    vec4 ink4;
    vec4 inkHi;        // the side turned to you
    vec4 thread;
    vec2 box;          // the item, px
    float qt_Opacity;
    float cols;        // helix-ink: mesh columns
    float first;       // helix-ink: the first grain of this mesh
    float len;         // along the axis, px
    float rad;         // px
    float spin;
    float spin2;       // the thread turns a little slower
    float time;
    float form;        // 0 one still line .. 1 the helix
    float mid;
    float treble;
    float beatK;       // how far the kick history has moved to the next step
    float px;          // line weight
    float glow;
};

const float PI = 3.14159265;
const float T = 2.6;

float h1(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
float wob(float x, float s) { return 0.5 * sin(x * 3.1 + s * 7.7) + 0.3 * sin(x * 7.3 + s * 3.1) + 0.2 * sin(x * 15.7 + s * 12.9); }
// distance in px to where F is 0
float away(float F) { return abs(F) / max(1e-5, length(vec2(dFdx(F), dFdy(F)))); }
float stroke(float d, float w) { return clamp(w * px + 0.5 - d, 0.0, 1.0); }
// a leaning spike, 0..1
float spike(float x, float lean) { return clamp(x < lean ? (x + 1.0) / (lean + 1.0) : (1.0 - x) / (1.0 - lean), 0.0, 1.0); }
// height of the thorn here and of the whole thorn
vec2 thorn(float v, float side, float s) {
    float c = floor(v / 0.135);
    vec2 o = vec2(0.0);
    for (int j = -1; j < 2; j++) {
        float i = c + float(j), id = i + side * 40.0 + s * 90.0, w = 0.024 + 0.03 * h1(id, 1.0);
        float k = spike((v - (i + 0.25 + 0.5 * h1(id, 2.0)) * 0.135) / w, h1(id, 4.0) < 0.5 ? -0.7 : 0.7);
        if (k > 0.0) o = (0.17 + 0.42 * h1(id, 3.0)) * step(0.3, h1(id, 5.0)) * vec2(k * k, 1.0);
    }
    return o;
}
// the same for a line at `base` with a thorn on it: F is measured along the thorn, but no further than its tip or its foot
float thorned(float y, float base, vec2 t, float side, float unit) {
    float F = (y - base) * side - t.x;
    return max(away(F), max(F - (t.y - t.x), -F - t.x) * unit);
}
// where this pixel lies on its strand, (v, u): the mesh is only near enough (its thin triangles would make the lines wiggle)
vec2 onStrand(float v, float s) {
    vec2 r = vec2(v, 0.0);
    for (int i = 0; i < 2; i++) {
        float a = r.x * 2.0 * PI + spin + s * PI, z = sin(a), R = rad * (1.0 + 0.13 * vD.y), dx = -z * 2.0 * PI * R / (len / T), L = sqrt(1.0 + dx * dx);
        vec2 d = vB.xy - vec2(R * cos(a) * (1.0 + 0.05 * z), (r.x / T - 0.5) * len);
        r = vec2(r.x + (i == 0 ? (d.x * dx + d.y) / (L * L) / (len / T) : 0.0), (d.x - d.y * dx) / L / (rad * (0.075 + 0.235 * abs(z)) * (1.0 + 0.5 * vD.y)));
    }
    return r;
}
// 1 where a strand turned towards you lies over this place
float hidden() {
    float v = (vB.y / len + 0.5) * T, o = 0.0;
    for (int i = 0; i < 2; i++) {
        float a = v * 2.0 * PI + spin + float(i) * PI, z = sin(a), R = rad * (1.0 + 0.13 * vD.y);
        float dx = z * 2.0 * PI * R / (len / T), w = rad * (0.075 + 0.235 * abs(z)) * (1.0 + 0.5 * vD.y) * sqrt(1.0 + dx * dx);
        o = max(o, smoothstep(0.0, 0.12, z) * (1.0 - smoothstep(0.9, 1.02, abs(vB.x - R * cos(a) * (1.0 + 0.05 * z)) / w)));
    }
    return o;
}

void main() {
    if (vB.w < 0.004) discard;
    float a = 0.0, near = 1e4, kind = vA.w, v = vA.x, u = vA.y, s = floor(vS.w + 0.5), soft = 0.075;      // rounded: the hashes below need the very number
    vec3 col = vC.rgb;
    if (kind < 1.5) {
        if ((kind < 0.5) == (vB.z >= 0.0)) discard;
        vec2 on_ = onStrand(v, s);
        v = on_.x; u = on_.y;
        float unit = vD.z / 1.8;
        float e0 = thorned(u, vL0.x, thorn(v, -1.0, s), -1.0, unit), e1 = thorned(u, vS.y, thorn(v, 1.0, s), 1.0, unit);
        near = min(e0, e1);
        a = stroke(near, 0.8 + 0.3 * vD.y);
        vec4 d0 = vec4(away(u - vL0.y), away(u - vL0.z), away(u - vL0.w), away(u - vL1.x));
        vec3 d1 = vec3(away(u - vL1.y), away(u - vL1.z), away(u - vL1.w));
        // inner lines stop and start, as a pen does
        for (int i = 0; i < 7; i++) {
            float d = i < 4 ? d0[i] : d1[i - 4], on = 1.0 - smoothstep(0.6, 0.72, wob(v * 5.3, float(i + 1) * 3.3 + s));
            a = max(a, 0.66 * on * stroke(d, 0.62)); near = min(near, d + 40.0 * (1.0 - on));
        }
        float c = floor(v / 0.27);
        vec2 k = vec2((c + 0.25 + 0.5 * h1(c, 3.0 + s)) * 0.27, (h1(c, 5.0 + s) - 0.5) * 0.95);
        float r = 0.13 + 0.13 * h1(c, 7.0 + s), q = length(vec2((v - k.x) / 0.11, (u - k.y) / 0.72)) / r,
              far = 0.5 * r * min(0.72 * unit, 0.11 * len / T);     // px per q at least: no line where the next knot takes over
        a = max(a, 0.9 * max(stroke(max(away(q - 1.0), abs(q - 1.0) * far), 0.7), step(0.19, r) * stroke(max(away(q - 0.42), abs(q - 0.42) * far), 0.7)));
    } else if (kind < 2.5) {
        float y = u * 0.5, L = vD.x, id = floor(vS.x + 0.5);
        y -= 0.085 * L * sin(PI * v) * sin(v * PI * 3.0 + time * 17.0 + id * 0.5);
        for (int i = 0; i < 2; i++) {
            float side = float(i) * 2.0 - 1.0, o = 0.052 + side * wob(v * 2.4, id + side * 3.0) * 0.034, n = id * 2.0 + float(i);
            vec2 t = vec2(0.0);
            for (int j = 0; j < 2; j++) {
                float m = n + float(j) * 60.0;
                float k = spike((v - 0.16 - 0.68 * h1(m, 2.0)) / (0.02 + 0.02 * h1(m, 3.0)), h1(m, 4.0) < 0.5 ? -0.75 : 0.75);
                if (k > 0.0) t = (0.09 + 0.17 * h1(m, 1.0)) * (j == 0 ? 1.0 : step(0.55, h1(m, 5.0))) * vec2(k, 1.0);
            }
            float d = thorned(y, side * o * (1.0 + 1.7 * L), t * (0.3 + 1.25 * L), side, rad);
            a = max(a, 0.72 * stroke(d, 0.62)); near = min(near, d);
        }
        a *= smoothstep(0.0, 0.02, v) * (1.0 - smoothstep(0.98, 1.0, v));
    } else if (kind < 3.5) {
        float y = u * vD.z;
        float d = min(abs(abs(y) - vD.x), abs(y) + 0.3);
        a = stroke(d, 0.62); near = d; soft = 0.12;
    } else {
        float st = 0.022, c = (floor(v / st) + 0.5) * st, r = rad * 0.021 * (1.0 + 1.35 * vD.y) * mix(0.55, 1.0, smoothstep(-0.7, 0.6, vB.z));
        float d = length(vec2((v - c) * vD.w, u * vD.z));
        a = clamp(r + 0.5 - d, 0.0, 1.0);
        float q = max(0.0, 1.0 - abs(u));
        a = max(a, glow * 0.4 * q * q * (0.35 + 0.65 * vD.y));
        near = 1e4;
    }
    a = max(a, glow * soft * exp(-near * near / (30.0 * px * px)));
    float behind = kind > 0.5 && kind < 1.5 ? 0.0 : kind > 3.5 ? 1.0 - smoothstep(-0.1, 0.0, vB.z) : kind > 2.5 ? step(vB.z, 0.0) : 1.0;
    a *= (1.0 - smoothstep(0.95, 1.0, abs(vA.y) / (kind < 1.5 ? 1.8 : 1.0)));      // nothing on the seam to the next ribbon
    if (a < 0.003) discard;                                       // most of a ribbon is empty: don't look what lies over it
    if (behind > 0.0) a *= 1.0 - 0.9 * behind * hidden();
    // ink, not a pen: a little grain, and it comes and goes grain by grain
    vec2 cell = floor(gl_FragCoord.xy / max(1.0, px * 1.5));
    float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
    a *= (0.8 + 0.2 * n) * smoothstep(n * 0.8, n * 0.8 + 0.2, vB.w);
    vec2 at = axis.xy + axis.zw * vB.y + vec2(-axis.w, axis.z) * vB.x;
    vec2 in_ = min(at, box - at);
    a *= min(vC.a, 1.0) * smoothstep(0.0, 14.0, min(in_.x, in_.y)) * qt_Opacity;
    if (a < 0.003) discard;
    fragColor = vec4(col * a, a);
}
