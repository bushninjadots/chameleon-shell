#version 440
// player-eq-record.frag — the equaliser in the player's Record look (modules/music/EqPicture.qml): the grooves lie in front
// of you as hills, each a moment of the song from low to high, and roll away into the dark. The first is the curve.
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
    float hz = box.y * 0.20, tall = box.y * 0.80, thin = max(1.0, 1.25 * unit);
    vec3 warm = light.rgb, far = ground.rgb * 0.8 + warm * 0.11 * exp(-pow(length((s - vec2(box.x * 0.5, hz)) / vec2(box.x * 0.42, box.y * 0.40)), 2.0));
    vec3 c = vec3(0.0);
    float left = 1.0;                                    // what is still seen through, from the front to the back
    for (int r = 0; r <= 39 && left > 0.01; r++) {
        float z = r == 0 ? 0.0 : float(r) - 1.0 + step, p = 1.0 / (1.0 + z * 0.085), w = 1.0 - (1.0 - p) * 0.42;
        float x = box.x * 0.5 + (s.x - box.x * 0.5) / w, y0 = hz + (base - hz) * p;
        if (x < side || x > box.x - side) continue;
        if (s.y < y0 - 0.64 * tall * p - 4.0) continue;
        // two numbers beside each other give the height here and how steep it is
        float row = r == 0 ? 0.0 : 2.0 + mod(head - float(r) + 1.0 + 40.0, 40.0), i = clamp((x - side) / (box.x - 2.0 * side), 0.0, 1.0) * 255.0, j = min(floor(i), 254.0);
        vec2 at = (vec2(j, row) + 0.5) / vec2(256.0, 42.0);
        const vec2 k = vec2(65280.0, 255.0) / 65535.0;
        float a = dot(textureLod(song, at, 0.0).rg, k), b = dot(textureLod(song, at + vec2(1.0 / 256.0, 0.0), 0.0).rg, k), size = r == 0 ? 40.0 * one : tall * p;
        float y = y0 - (mix(a, b, i - j) - (r == 0 ? 0.5 : 0.3)) * size, sl = (b - a) * size * 255.0 / ((box.x - 2.0 * side) * w);
        float d = (s.y - y) / sqrt(1.0 + sl * sl), wide = r == 0 ? thin * 1.5 : thin * (0.5 + 0.5 * p);
        float fade = r == 0 ? 1.0 : (0.06 + 0.74 * pow(p, 1.5)) * smoothstep(39.0, 28.0, z) * smoothstep(0.0, 0.5, z);
        float ln = clamp(wide * 0.5 + 0.5 - abs(d), 0.0, 1.0) * fade;
        c += left * ln * mix(warm, vec3(1.0), r == 0 ? 0.62 : 0.12);
        left *= 1.0 - ln;
        float in_ = clamp(d + 0.5, 0.0, 1.0);            // the ground under it hides what is behind
        vec3 soil = ground.rgb * 0.62 + warm * (r == 0 ? 0.13 : 0.15 * p) * exp(-max(s.y - y, 0.0) / (box.y * (r == 0 ? 0.10 : 0.07 * p)));
        c += left * in_ * soil;
        left *= 1.0 - in_;
    }
    c += left * far;
    c += (hash(s + fract(time)) - 0.5) * 0.010;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
