#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-skull.frag — the Skull look: the ground and the rings behind the skull. The bass travels outward through them, their
// outline is the sound from low (below) to high (above), the pointer dents them, and a scream sends a wave through.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#include "visuals-skull.glsl"

float past(float t) {
    float f = clamp(t, 0.0, 1.0) * 7.0;
    int i = int(min(floor(f), 6.0));
    vec4 a = i < 4 ? pastA : pastB, b = i + 1 < 4 ? pastA : pastB;
    int k = i - (i / 4) * 4, m = i + 1 - ((i + 1) / 4) * 4;
    float u = k == 0 ? a.x : k == 1 ? a.y : k == 2 ? a.z : a.w, v = m == 0 ? b.x : m == 1 ? b.y : m == 2 ? b.z : b.w;
    return mix(u, v, f - float(i));
}

void main() {
    vec2 p = unit(qt_TexCoord0);
    float px = sight.w * 0.8, kick = exp(-beat * 7.0) * rings.w;
    vec2 q = p - finger.xy;
    p -= q * 0.42 * finger.z * exp(-dot(q, q) / 22500.0);
    vec2 s = p - shock.xy;
    float sl = length(s) + 1e-3, w = (sl - shock.z * 1500.0) / 70.0;
    p -= s / sl * 46.0 * exp(-w * w) * exp(-shock.z * 1.6);
    p -= rings.xy;
    float d = length(p), gap = rings.z / 30.0, u = d / rings.z;
    float side = abs(atan(p.x, p.y)) / 3.14159265;
    d -= level(side) * (0.6 + 0.4 * hash1(floor(time * 9.0))) * rings.w * u * u * gap * 2.1;
    float i0 = floor(d / gap), a = 0.0;
    for (int j = -1; j <= 2; j++) {
        float i = i0 + float(j);
        if (i < 3.0 || i > 29.0) continue;
        float r = i / 30.0, out_ = (past(r) * 0.95 + shock.w * 0.6) * r;
        float wide = (1.0 + r * 1.35) * (1.0 + 1.4 * level(r) * rings.w);
        a = max(a, smoothstep(px, -px, abs(d - (i + out_) * gap) - wide) * mix(0.5, 1.0, min(1.0, i / 14.0)));
    }
    vec3 c = ground.rgb * (1.0 + 0.05 * kick + 0.05 * shock.w * rings.w);
    fragColor = vec4(mix(c, light.rgb, a), 1.0) * qt_Opacity;
}
