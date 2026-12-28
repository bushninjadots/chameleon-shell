#version 440
#extension GL_GOOGLE_include_directive : require
// news-split.frag — "Split", a look of the news pop-up (modules/news/NewsFace.qml): the glass is cracked along its floor, and light
// comes out while the voice talks. Louder is wider; in a pause it nearly closes. Low tones in the middle, high ones at both ends.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#include "news-light.glsl"

void main() {
    vec2 p = vec2(qt_TexCoord0.x * box.x - box.x * 0.5, mix(qt_TexCoord0.y, 1.0 - qt_TexCoord0.y, flip) * box.y);
    float loud = mood.x, t = mood.y, open = mood.z, x = p.x / more.x, w = max(0.0, 1.0 - x * x), l = level(abs(x) * 0.9);
    float jag = (noise(vec2(p.x * 0.11, 3.0)) - 0.5) * 3.0 + (noise(vec2(p.x * 0.4, 9.0)) - 0.5) * 1.2;
    float cy = box.y - 11.0 + jag * sqrt(w);
    float gap = open * pow(w, 0.7) * (0.5 + 1.7 * loud + 10.0 * l * (0.35 + 0.65 * loud));
    float d = max(cy - gap * 0.45 - p.y, p.y - cy - gap * 0.55);
    float inside = smoothstep(0.6, -0.6, d) * step(0.001, gap) * smoothstep(0.0, 0.05, w);
    float flow = noise(vec2(p.x * 0.05 - t * 1.1, p.y * 0.22 + t * 0.5)) * 0.6 + noise(vec2(p.x * 0.14 + t * 1.7, p.y * 0.5)) * 0.4;
    float deep = clamp(-d / max(1.0, gap * 0.5), 0.0, 1.0);
    vec3 hot = mix(vec3(1.0, 0.98, 0.95), inkA.rgb * 0.55, mood.w);
    vec3 c = mix(inkA.rgb, inkB.rgb, smoothstep(0.25, 0.8, flow + deep * 0.35));
    c = mix(c, hot, smoothstep(0.55, 1.05, deep * 0.7 + flow * 0.6));
    float glow = exp(-max(d, 0.0) / (2.0 + 9.0 * l * open)) * (0.08 + 0.62 * l) * open * smoothstep(0.0, 0.5, w) * smoothstep(0.0, 6.0, p.y);
    float a = max(inside, glow * (1.0 - inside)) * smoothstep(0.0, 0.8, box.y - p.y) * qt_Opacity;
    fragColor = vec4(mix(inkA.rgb, c, inside) * a, a);
}
