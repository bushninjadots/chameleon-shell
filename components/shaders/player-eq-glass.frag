#version 440
// player-eq-glass.frag — the equaliser in the player's Glass look (modules/music/EqPicture.qml): each rib of the glass is one
// pitch, as high as the curve is there. The light behind it climbs as high as that pitch sounds.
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
void main() {
    vec2 s = qt_TexCoord0 * box;
    float rw = (box.x - 2.0 * side) / ribs, i = floor((s.x - side) / rw), mid = side + (i + 0.5) * rw, v = (s.x - mid) / rw * 2.0;
    float up = lift(mid), l = number(1, mid) * 1.25, edge = base - up, in_ = float(i >= 0.0 && i < ribs);
    float bend = v * (0.75 + 1.7 * v * v) * rw * (0.8 + 1.5 * l), b = (0.9 + l * 2.0) * unit;
    vec3 c = vec3(0.0);
    for (int j = 0; j < 7; j++) {
        float a = (float(j) - 3.0) * b * 1.3;
        c += pic(vec2(mid + bend + a * (1.0 + 2.0 * abs(v)), s.y * 0.8 + up * 0.5 + v * v * rw * 0.35 + a * 0.6));
    }
    c /= 7.0;
    c = mix(vec3(dot(c, vec3(0.30, 0.59, 0.11))), c, 1.12);
    float top = box.y * (0.90 - l * 0.82), lit = smoothstep(top - box.y * 0.10, top + box.y * 0.26, s.y);
    vec3 pale = mix(vec3(1.0), light.rgb, 0.18);
    c *= 0.15 + 1.20 * lit;
    c += light.rgb * 0.05 * lit * l;
    c *= mix(0.30, 1.0 - pow(abs(v), 6.0) * 0.88, in_);
    c += pale * in_ * (0.02 + 0.20 * l * lit) * exp(-pow((v + 0.62) * 7.0, 2.0)) + pale * in_ * 0.05 * l * lit * exp(-pow((v - 0.72) * 9.0, 2.0));
    float k = s.y - edge, face = in_ * smoothstep(1.0, 1.0 - 6.0 * unit / rw, abs(v));
    c += pale * face * float(k > 0.0) * 0.24 * exp(-k / (box.y * 0.045));
    c = mix(c, pale, face * smoothstep(2.0 * max(1.0, unit), 0.8 * max(1.0, unit), abs(k)));
    c += (hash(s + fract(time)) - 0.5) * 0.012;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
