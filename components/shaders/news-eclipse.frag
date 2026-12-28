#version 440
#extension GL_GOOGLE_include_directive : require
// news-eclipse.frag — "Eclipse", a look of the news pop-up (modules/news/NewsBarMount.qml): a dark drop hangs from the bar by a neck,
// with light round it that flares with the voice. A bright spot goes round it once, and then the story is over.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#include "news-light.glsl"

// the edge of the bar and the drop, melted together
float shape(vec2 p, float y0, float r) {
    float f = p.y - more.x, c = length(p - vec2(0.0, y0)) - r, k = mix(26.0, 12.0, mood.z);
    float h = clamp(0.5 + 0.5 * (f - c) / k, 0.0, 1.0);
    return mix(f, c, h) - k * h * (1.0 - h);
}

void main() {
    vec2 p = vec2(qt_TexCoord0.x * box.x - box.x * 0.5, mix(qt_TexCoord0.y, 1.0 - qt_TexCoord0.y, flip) * box.y);
    float loud = mood.x, t = mood.y, open = mood.z, day = mood.w;
    vec3 A = inkA.rgb * mix(1.0, 0.82, day), B = mix(inkB.rgb, inkA.rgb, day * 0.5), white = mix(vec3(1.0), inkA.rgb, day * 0.7);
    float r = 17.0 * smoothstep(0.0, 0.75, open), y0 = mix(more.x - 19.0, more.x + 7.0 + r, open);
    vec2 q = p - vec2(0.0, y0);
    float len = length(q), c = len - r, s = shape(p, y0, r);
    float grow = length(vec2(shape(p + vec2(0.5, 0.0), y0, r) - shape(p - vec2(0.5, 0.0), y0, r), shape(p + vec2(0.0, 0.5), y0, r) - shape(p - vec2(0.0, 0.5), y0, r)));
    s /= max(grow, 0.25);
    float neck = smoothstep(64.0, 52.0, abs(p.x));
    float an = atan(q.x, -q.y + 1e-4), turn = an / 6.2832;
    turn = turn < 0.0 ? turn + 1.0 : turn;
    float below = smoothstep(-0.35, 0.45, q.y / max(len, 0.01) + 0.25), l = level(abs(an) / 3.1416), e = max(c, 0.0);
    float ray = 0.45 + 1.44 * noise(vec2(an * 5.0 + t * 0.35, e * 0.05 - t * 1.3)) * noise(vec2(an * 13.0 - t * 0.5, 2.0));
    float corona = (exp(-e / (1.6 + 2.0 * loud)) * 0.9 + exp(-e / (2.5 + 9.5 * l * ray + 3.0 * loud)) * (0.15 + 0.75 * l + 0.25 * loud) * ray) * open * below * smoothstep(-0.5, 1.2, s);
    float away = abs(turn - more.y);
    float spot = exp(-pow(min(away, 1.0 - away) * r * 6.2832 / 4.2, 2.0));
    vec3 col = mix(mix(A, B, exp(-e / 3.5)), white, 0.75 * exp(-e / 1.1) * (0.35 + loud));
    float a = clamp(corona * 1.15, 0.0, 1.0);
    vec4 o = vec4(col * a, a);
    float body = smoothstep(0.5, -0.5, s) * step(more.x - 1.0, p.y) * neck;
    float line = smoothstep(1.1, 0.2, abs(s)) * step(more.x - 0.5, p.y) * neck * (1.0 - smoothstep(-0.7, -0.1, q.y / max(r, 1.0)) * open);
    float rim = smoothstep(-5.0, -0.5, c) * step(c, 0.0) * below * (0.12 + 0.5 * l) * open;
    vec3 dark = mix(glass.rgb, mix(vec3(0.0), inkA.rgb * 0.16, day), 0.75 * smoothstep(4.0, -7.0, c) * open) + A * rim;
    o = mix(o, vec4(dark, 1.0), body);
    o = mix(o, vec4(mix(glass.rgb, A, 0.62), 1.0), line * 0.8);
    o = mix(o, vec4(mix(B, white, 0.8), 1.0), clamp(spot * exp(-abs(c) / 2.6) * open * 1.5, 0.0, 1.0));
    float halo = spot * exp(-abs(c) / 7.0) * 0.5 * open;
    o += vec4(B * halo, halo) * (1.0 - o.a * 0.5);
    fragColor = min(o, vec4(1.0)) * qt_Opacity;
}
