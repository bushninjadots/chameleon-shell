#version 440
// player-eq-water.frag — the equaliser in the player's Water look (modules/music/EqPicture.qml): you are half under water in
// front of the cover, and the surface of the sea is the curve. The music makes the waves.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float unit;          // px of the screen in one of the design's units
    float time;
    float base;          // where 0 dB is, px of the screen
    float one;           // one dB, px of the screen
    float side;          // the line begins and ends this far from the window's sides
    float head;          // the newest row of the hills
    float step;          // 0..1 to the next one
    float ribs;
    vec2 box;            // px of the screen
    vec4 light;
    vec4 ground;
};
layout(binding = 1) uniform sampler2D cover;
layout(binding = 2) uniform sampler2D song;      // numbers, two bytes each. Row 0: the curve; row 1: the levels; then the hills
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float number(int row, float x) {
    float i = clamp((x - side) / (box.x - 2.0 * side), 0.0, 1.0) * 255.0;
    int j = min(int(i), 254);
    vec2 at = (vec2(float(j), float(row)) + 0.5) / vec2(256.0, 42.0), a = textureLod(song, at, 0.0).rg, b = textureLod(song, at + vec2(1.0 / 256.0, 0.0), 0.0).rg;
    const vec2 k = vec2(65280.0, 255.0) / 65535.0;
    return mix(dot(a, k), dot(b, k), i - float(j));
}
float lift(float x) { return (number(0, x) * 40.0 - 20.0) * one; }
vec3 pic(vec2 s) {
    vec2 q = abs(vec2(0.5) + (s - box * 0.5) / max(box.x, box.y));
    return textureLod(cover, 1.0 - abs(1.0 - q), 0.0).rgb;
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float surface(float x, float l) {
    float w = sin(x * 0.013 / unit + time * 1.3) * 0.5 + sin(x * 0.031 / unit - time * 1.9) * 0.3 + (noise(vec2(x * 0.05 / unit, time * 1.6)) - 0.5) * 0.9;
    return base - lift(x) - w * (2.5 + 26.0 * l * l) * unit;
}
void main() {
    vec2 s = qt_TexCoord0 * box;
    float L = number(1, s.x) * 1.25, y = surface(s.x, L), e = 2.0, sl = (surface(s.x + e, L) - surface(s.x - e, L)) / (2.0 * e), d = s.y - y;
    vec3 li = mix(vec3(0.80, 0.90, 0.92), light.rgb, 0.45), c;
    float back = y - (7.0 + 16.0 * L) * unit + sin(s.x * 0.02 / unit + time) * 3.0 * unit;
    if (d < 0.0) {
        c = pic(s) * 0.95 * mix(0.40, 1.0, smoothstep(0.0, box.y * 0.40, s.y)) + li * 0.05 * exp(d / (60.0 * unit));
        if (s.y > back) {                                 // the far side of the surface, with the cover in it
            float k = (s.y - back) / max(1.0, y - back);
            c = mix(pic(vec2(s.x + k * 30.0 * unit * sin(s.x * 0.05 / unit + time * 2.0), 2.0 * back - s.y - 40.0 * unit * k)) * 0.6, ground.rgb, 0.45) + li * (0.10 + 0.25 * L) * pow(1.0 - k, 3.0);
        }
    } else {
        float z = d / box.y;
        vec2 q = s + vec2(sl * 60.0 * unit, -d * 0.12) + vec2(noise(s * 0.012 / unit + vec2(time * 0.4, -time * 0.3)) - 0.5, noise(s * 0.014 / unit + vec2(9.0, time * 0.35)) - 0.5) * (46.0 + 70.0 * L) * unit * (1.0 - exp(-d / (40.0 * unit)));
        c = pic(q) * mix(vec3(0.62, 0.90, 0.95), light.rgb, 0.25) * exp(-z * 1.9);
        float r = 0.0;
        for (int i = 0; i < 3; i++) { float f = float(i); r += pow(noise(vec2((s.x + d * (0.25 + f * 0.1)) * 0.010 * (1.0 + f) / unit + f * 7.0, time * 0.35 + f)), 3.0); }
        c += li * r * 0.24 * exp(-z * 3.0) * (0.35 + 1.4 * L);
        vec2 g = (s - vec2(sin(time + s.y * 0.01) * 4.0, -time * 26.0) * unit) / (34.0 * unit), gi = floor(g), o = vec2(hash(gi), hash(gi + 7.0)) * 0.6 + 0.2;
        c += li * float(hash(gi + 3.0) > 0.86) * smoothstep(0.055, 0.015, length(g - gi - o)) * (0.15 + L) * 0.7 * exp(-z * 2.0);
        c += li * 0.30 * exp(-d / (7.0 * unit)) * (0.5 + L);
    }
    c += mix(vec3(1.0), li, 0.2) * exp(-d * d / (1.8 * max(1.0, unit * unit))) * 0.85;
    c += (hash(s + fract(time)) - 0.5) * 0.014;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
