#version 440
#extension GL_GOOGLE_include_directive : require
// inkseal-clock.vert — the lock screen's time in ink (lock/SealPicture.qml). An even grid of grains over the picture's box;
// where the picture is clear there is no grain. Closed form: the CPU only moves the clocks (lock/Seal.js).
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 box;          // x, y, width, height of the picture
    vec4 textCol;
    vec4 signalCol;
    vec4 warnCol;
    vec2 res;
    vec2 grid;         // grains across and down
    vec2 centre;       // of the ring
    vec2 ptr;          // the pointer, px
    float qt_Opacity;
    float cols;
    float first;       // the first grain of this mesh
    float radius;      // of the ring
    float grain;       // px
    float form;        // ms since the picture began to form
    float swap;        // 0 the old picture .. 1 the new one
    float show;        // 0 dispersed .. 1 in place
    float scatter;     // 0..1 thrown out by a wrong password
    float bad;
    float sharp;       // 1: the real text is up, only loose grains are left
    float rest;
    float ptrK;
    float q;
    float ph;
    float kind;
    float light;
};
layout(binding = 1) uniform sampler2D pic;
layout(binding = 2) uniform sampler2D was;
#include "inkseal-edge.glsl"

out gl_PerVertex { vec4 gl_Position; };

float smoother(float e) { return e * e * e * (e * (e * 6.0 - 15.0) + 10.0); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5), i = floor(col / 3.0) + first;
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vColor = vec4(0.0); vDot = vec3(0.0);
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);
    if (i >= grid.x * grid.y) return;
    float sd = h(i, 1.0), a = h(i, 2.0) * 2.0 - 1.0, b = h(i, 3.0) * 2.0 - 1.0, sd2 = h(i, 4.0), k = res.y / 660.0;
    float row = floor(i / grid.x);
    vec2 uv = (vec2(i - row * grid.x, row) + 0.5 + vec2(a, b) * 0.25) / grid;
    float now = textureLod(pic, uv, 0.0).a, old = swap < 1.0 ? textureLod(was, uv, 0.0).a : now;
    if (max(now, old) < 0.4) return;
    vec2 end = box.xy + uv * box.zw, pos = end;
    float alpha = 1.0;
    bool loose = h(i, 5.0) < 0.075;                      // some settle round the digits instead of in them
    if (loose) end += vec2(gauss(i, 6.0) * 9.0, abs(gauss(i, 8.0)) * 17.0) * k;

    // forming: down from above the ring
    vec2 start = vec2(centre.x + a * min(res.x * 0.5, radius * 1.7), centre.y - radius * 1.15 - sd2 * 60.0 * k);
    float e = clamp((form - 130.0 - sd * 180.0) / (380.0 + sd2 * 180.0), 0.0, 1.0);
    if (e <= 0.0) return;
    e = smoother(e);
    pos = mix(start, end, e) + vec2(a, b) * sin(e * 3.14159) * 26.0 * k;
    alpha *= smoothstep(0.0, 0.08, e);
    // a new minute: only grains that belong to one of the two pictures move
    if (swap < 1.0 && (now < 0.4 || old < 0.4)) {
        float w = clamp(swap * 1.4 - 0.4 * sd, 0.0, 1.0); w = smoother(w);
        float away = now < 0.4 ? w : 1.0 - w;
        pos += (vec2(a, b) * 26.0 + vec2(0.0, 16.0 * away)) * k * away; alpha *= 1.0 - away;
    }
    if (show < 1.0) { float w = 1.0 - smoother(clamp(show * 1.4 - 0.4 * sd, 0.0, 1.0)); pos += vec2(a, b) * 70.0 * k * w; alpha *= 1.0 - w; }
    if (scatter > 0.0) {
        vec2 d = pos - centre;
        float m = scatter * (12.0 + sd * sd * 95.0) * k;
        pos += d / (length(d) + 30.0 * k) * m + vec2(a, b) * m * 0.4;
    }
    if (ptrK > 0.003) {
        vec2 d = pos - ptr; float dd = dot(d, d) / (k * k);
        if (dd < 1600.0) { float f = 1.0 - dd / 1600.0; pos += normalize(d + 1e-3) * 15.0 * k * f * f * ptrK * (0.6 + 0.8 * sd2); }
    }
    alpha *= loose ? 0.8 * (1.0 - rest * 0.7) : 1.0 - sharp;
    if (kind > 1.5) { pos = carried(pos, i, sd, q, ph, kind, res.y); alpha *= 1.0 - smoothstep(0.8, 1.0, q); }
    if (alpha < 0.012) return;
    bool red = h(i, 9.0) < 0.045 || (loose && sd < 0.33);
    vec3 c = mix(red ? signalCol.rgb : textCol.rgb, warnCol.rgb, bad * 0.9 * (scatter > 0.0 || loose ? 1.0 : 0.0));
    c *= light > 0.5 ? 1.0 : 0.88 + sd2 * 0.12;
    float rd = grain * (loose ? 0.42 : 0.5);
    vColor = vec4(c, alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(pos + corner * (rd + 1.0), 0.0, 1.0);
}
