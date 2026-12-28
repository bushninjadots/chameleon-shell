#version 440
#extension GL_GOOGLE_include_directive : require
// news-press.frag — the picture of the Front page widget (modules/widgets/paper/PressPicture.qml), printed in dots on a slanted
// screen like in a newspaper. What is grey becomes ink, what has colour becomes the accent. A new picture is printed over the
// old one from top to bottom; while a voice talks the dots swell with it, low tones in the middle and high ones outside.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#include "news-light.glsl"
layout(binding = 1) uniform sampler2D was;
layout(binding = 2) uniform sampler2D next;

void main() {
    vec2 p = qt_TexCoord0 * box;
    float s = more.x;                                                   // from dot to dot, px
    vec2 c = floor(vec2(p.x + p.y, p.y - p.x) * 0.70711 / s) + 0.5;
    vec2 m = vec2(c.x - c.y, c.x + c.y) * 0.70711 * s, at = clamp(m / box, 0.0, 1.0);
    float head = mood.z * (box.y + 40.0) - 20.0, loud = mood.x;
    bool fresh = m.y < head;
    vec4 t = fresh ? texture(next, at) : texture(was, at);
    vec3 k = t.rgb / max(t.a, 0.001);
    float ink, tint;
    if ((fresh ? more.z : more.y) > 0.5) {                               // Cham: brightness, accent, the lines for light paper
        ink = mix(k.r, max(1.0 - k.r, k.b * 0.85), mood.w) * t.a;
        tint = step(0.5, k.g);
    } else {
        float hi = max(k.r, max(k.g, k.b)), lo = min(k.r, min(k.g, k.b)), grey = dot(k, vec3(0.3, 0.59, 0.11));
        ink = mix(smoothstep(0.03, 0.97, grey), 1.0 - grey, mood.w) * t.a;
        tint = step(0.24, hi) * step(0.4, (hi - lo) / max(hi, 0.001));
        ink = mix(ink, (0.26 + 0.78 * mix(grey, 1.0 - grey, mood.w)) * t.a, tint);        // a colour never fades to nothing
    }
    vec2 far = (m - box * vec2(0.5, 0.46)) / (box.x * 0.5);
    float d = length(far), l = level(min(1.0, d));
    float bare = step(ink, 0.05);
    ink = ink * (1.0 - 0.3 * loud + 0.7 * l) + 0.42 * l * l * max(0.0, 1.0 - 0.55 * d) * bare;
    tint = max(tint * t.a, bare);
    if (mood.z < 1.0) ink += max(0.0, 1.0 - abs(m.y - head) / 14.0) * 0.7;
    float r = min(0.72, sqrt(max(0.0, ink)) * 0.66) * s;
    float a = ink < 0.045 ? 0.0 : smoothstep(r + 0.55, r - 0.55, length(p - m));
    a *= qt_Opacity;
    fragColor = vec4(mix(inkA.rgb, inkB.rgb, tint) * a, a);
}
