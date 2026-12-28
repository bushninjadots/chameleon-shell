// visuals.glsl — what every look of the visualiser screen shares (modules/visuals/VisualsPass.qml sets it): the twelve bands,
// the clocks and the inks. A look needs nothing else of the sound: its waves are made from the bands.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;          // runs faster when it is loud
    float beat;          // seconds since the last beat
    float low;           // the bass, 0..1
    float loud;          // everything, 0..1
    vec2 box;            // px
    vec4 inkA;
    vec4 inkB;
    vec4 inkC;
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
};

float band(int i) {
    vec4 v = i < 4 ? bandsA : i < 8 ? bandsB : bandsC;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}
float level(float x) {
    float f = clamp(abs(x), 0.0, 1.0) * 11.0;
    int i = int(min(floor(f), 10.0));
    return mix(band(i), band(i + 1), smoothstep(0.0, 1.0, f - float(i)));
}
float hash1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float hash2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec2 curl(vec2 p) {
    const float e = 0.05;
    return vec2(noise(p + vec2(0.0, e)) - noise(p - vec2(0.0, e)), noise(p - vec2(e, 0.0)) - noise(p + vec2(e, 0.0))) / (2.0 * e);
}
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
// this pixel from the middle, y up; the short side of the screen is 1
vec2 here() { return vec2(qt_TexCoord0.x - 0.5, 0.5 - qt_TexCoord0.y) * box / min(box.x, box.y); }
// the three inks, one into the next; h goes round
vec3 ink(float h) {
    h = fract(h) * 3.0;
    float f = smoothstep(0.0, 1.0, fract(h));
    return h < 1.0 ? mix(inkA.rgb, inkB.rgb, f) : h < 2.0 ? mix(inkB.rgb, inkC.rgb, f) : mix(inkC.rgb, inkA.rgb, f);
}
// a sound wave made from the bands; it closes on itself after a full turn
float wave(float a, float s) {
    return 0.5 * band(1) * sin(a * 2.0 + time * 1.7 + s) + 0.45 * band(3) * sin(a * 3.0 - time * 2.3 + s * 2.0) + 0.4 * band(5) * sin(a * 7.0 + time * 3.1)
         + 0.3 * band(7) * sin(a * 13.0 - time * 4.7 + s) + 0.22 * band(9) * sin(a * 23.0 + time * 7.0) + 0.16 * band(11) * sin(a * 41.0 - time * 9.0);
}
float glowLine(float d, float w) { return exp(-d * d / (w * w)); }
vec3 tone(vec3 c) { return 1.0 - exp(-c * 1.45); }
