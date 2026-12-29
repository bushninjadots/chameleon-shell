#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-skull-line.frag — the Skull look: the jagged line from the lamp in the mouth to the jaw. Every corner is as far out
// as its band is loud, bass in the middle; two fainter ones behind it are where it was a moment ago. It bends when plucked.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
#include "visuals-skull.glsl"

const float N = 27.0;                       // corners
vec2 corner(float i, float ago, float grow) {
    float len = max(cord.z - cord.y, 1.0), t, x = 0.0;
    float from = play.y, to = play.z, g = clamp(i / (N - 1.0), 0.0, 1.0);
    if (i < 0.0) t = from * (1.0 + i / 6.0);
    else if (i > N - 1.0) t = to + (1.0 - to) * (i - N + 1.0) / 6.0;
    else {
        t = mix(from, to, g);
        float k = time * 11.0 - ago + hash1(i) * 3.0, f = fract(k);
        float r = mix(hash1(i * 7.3 + floor(k)), hash1(i * 7.3 + floor(k) + 1.0), smoothstep(0.0, 1.0, f));
        float odd = i - 2.0 * floor(i * 0.5);
        x = (odd * 2.0 - 1.0) * level(abs(g * 2.0 - 1.0)) * (0.22 + 0.95 * r * r) * pow(max(sin(3.14159265 * g), 0.0), 0.5) * play.x * grow * (1.0 + 0.8 * shock.w) * clamp(len / 170.0 - 0.12, 0.0, 1.0);
    }
    t = clamp(t, 0.0, 1.0);
    float a = 3.14159265 * t;
    x += dot(pluck, sin(vec4(1.0, 2.0, 3.0, 4.0) * a)) + cord.w * t * t + cord.x * (1.0 - t);
    return vec2(x, cord.y + len * t);
}
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / max(dot(d, d), 1e-4), 0.0, 1.0)); }
float line(vec2 p, float i, float ago, float grow) {
    vec2 a = corner(i - 1.0, ago, grow), b = corner(i, ago, grow), c = corner(i + 1.0, ago, grow), d = corner(i + 2.0, ago, grow);
    return min(seg(p, b, c), min(seg(p, a, b), seg(p, c, d)));
}
void main() {
    vec2 p = unit(qt_TexCoord0);
    float len = cord.z - cord.y;
    if (len < 5.0 || p.y < cord.y - 6.0 || p.y > cord.z + 6.0) { fragColor = vec4(0.0); return; }
    float t = clamp((p.y - cord.y) / len, 0.0, 1.0), px = sight.w * 0.8;
    float i = t < play.y ? floor(t / play.y * 6.0) - 6.0 : t > play.z ? N - 1.0 + floor((t - play.z) / (1.0 - play.z) * 6.0) : floor((t - play.y) / (play.z - play.y) * (N - 1.0));
    float w = 3.0 + 1.2 * exp(-beat * 7.0);
    float a = smoothstep(px, -px, line(p, i, 0.0, 1.0) - w);
    a = max(a, 0.36 * smoothstep(px, -px, line(p, i, 1.0, 1.22) - 1.1));
    a = max(a, 0.20 * smoothstep(px, -px, line(p, i, 2.0, 1.36) - 1.0));
    fragColor = vec4(light.rgb, 1.0) * a * qt_Opacity;
}
