#version 440
#extension GL_GOOGLE_include_directive : require
// soft-shadow.frag — the shadow of one panel (components/SoftShadow.qml), worked out from its shape: no blur, one draw.
// It fades across its own edge, half inside and half outside, as a blurred copy of the panel would; nothing lies under the
// panel itself: it can be seen through.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;       // this item, px
    vec4 panel;      // x, y, width, height in it
    vec4 fall;       // the shadow's own shape before it fades: x, y, width, height
    vec4 colour;     // premultiplied by nothing; its alpha is how dark it is against the panel
    float radius;
    float chamfer;   // cut corners instead of round ones
    float range;     // px; 0: a hard edge
    float hug;      // a second, tight shadow at the edge
    float parting;   // 1: the mouse parts it (shadow-part.glsl)
    float drift;
    vec2 at;         // this item's place in the global layout
    mat4 holesA;
    mat4 holesB;
    mat4 keep;       // up to four other pieces that must stay clear of it: x, y, width, height
    vec4 keepRound;
    vec2 slant;      // the left and right sides lean in towards the bottom, px
};
#include "shadow-part.glsl"

float box(vec2 p, vec4 r, float round, float cut) {
    vec2 h = r.zw * 0.5, q = abs(p - r.xy - h) - h + round;
    float d = min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - round;
    return cut > 0.0 ? max(d, (q.x + q.y + cut - 2.0 * round) * 0.70710678) : d;
}
// ordered noise under one step of 8 bits: a wide shadow on a flat wallpaper would show its steps
float grain(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5; }

// the same box with its sides leaning in
float shape(vec2 p, vec4 r, float round, float cut) {
    float d = box(p, r, round, cut), v = (p.y - r.y) / r.w;
    // under 0: they lean in towards the top
    vec2 lean = vec2(slant.x > 0.0 ? slant.x * v : -slant.x * (1.0 - v), slant.y > 0.0 ? slant.y * v : -slant.y * (1.0 - v));
    if (slant.x != 0.0) d = max(d, (r.x + lean.x - p.x) * r.w / length(vec2(r.w, slant.x)));
    if (slant.y != 0.0) d = max(d, (p.x - r.x - r.z + lean.y) * r.w / length(vec2(r.w, slant.y)));
    return d;
}

void main() {
    vec2 p = qt_TexCoord0 * size, here = p;
    float a, left = 1.0;
    if (parting > 0.5) {
        vec3 way = parted(at + p, holesA, holesB, drift);
        vec2 rim = min(p, size - p);
        p -= way.xy;
        left = (1.0 - 0.92 * way.z) * smoothstep(0.0, 40.0, min(rim.x, rim.y));
    }
    if (range > 0.0) {
        float soft = min(range, 0.9 * min(fall.z, fall.w));          // a small panel's middle stays dark
        float v = clamp(0.5 - shape(p, fall, min(radius + 0.3 * soft, 0.5 * min(fall.z, fall.w)), 0.0) / (1.3 * soft), 0.0, 1.0);
        a = v * v * (3.0 - 2.0 * v) * colour.a;
        a = max(a, 1.0 - (1.0 - a) * (1.0 - hug * pow(clamp(1.0 - shape(p, vec4(panel.xy + vec2(0.0, 3.0), panel.zw), radius, chamfer) / 16.0, 0.0, 1.0), 2.0)));
    } else a = clamp(0.5 - shape(p, fall, radius, chamfer), 0.0, 1.0) * colour.a;
    a *= clamp(0.5 + shape(here, panel, radius, chamfer), 0.0, 1.0) * left * qt_Opacity;
    for (int i = 0; i < 4; i++) if (keep[i].z > 0.0) a *= clamp(0.5 + box(here, keep[i], keepRound[i], 0.0), 0.0, 1.0);
    a = a > 0.0 ? clamp(a + grain(gl_FragCoord.xy) / 255.0, 0.0, 1.0) : 0.0;
    fragColor = vec4(colour.rgb * a, a);
}
