#version 440
// player-record.frag — the music player's Record look (modules/music/LookRecord.qml): a black record under one lamp. Its
// grooves are the song: a loud part throws more light. Lengths are in the design's units (a stage of 1920 by 1080).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float unit;          // px of the screen in one of the design's units
    float turn;          // how far the record has turned, radians
    float needle;        // the needle's distance from the middle
    float level;         // of the music, now
    float slope;         // 1: the lamp stands to the left, 0: above (a narrow window)
    vec2 box;            // px of the screen
    vec2 middle;
    vec4 light;
    vec4 ground;
};
layout(binding = 1) uniform sampler2D cover;
layout(binding = 2) uniform sampler2D song;
const float RO = 850.0, RI = 330.0, LABEL = 290.0;
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float lobe(float a, float w) { return exp(-a * a / (w * w)); }
float wrap(float a) { return mod(a + 1.5707963, 3.1415927) - 1.5707963; }
void main() {
    vec2 u = qt_TexCoord0 * box / unit, d = u - middle;
    float r = length(d), t = atan(d.y, d.x), px = max(0.5, 1.0 / unit);
    vec3 c = ground.rgb * (1.0 + 0.5 * smoothstep(1500.0, 300.0, r)) * mix(0.35, 1.0, smoothstep(0.0, 130.0, r - RO));
    float disc = clamp((RO - r) / px + 0.5, 0.0, 1.0);
    if (disc > 0.0) {
        float s = clamp((RO - 22.0 - r) / (RO - 22.0 - RI - 24.0), 0.0, 1.0), L = texture(song, vec2(s, 0.5)).r;
        float q = r / px, ri = floor(q), g = mix(hash(ri), hash(ri + 1.0), fract(q)), wide = hash(floor(r / 5.0) + 9.0);
        float wob = 0.018 * sin(t - turn) + 0.01 * sin(2.0 * (t - turn));
        float a1 = wrap(t + 0.72 + wob), a2 = wrap(t - 0.95 - wob);
        float zone = smoothstep(RI + 20.0, RI + 28.0, r) * (1.0 - smoothstep(RO - 24.0, RO - 18.0, r));
        float rough = mix(0.10, 0.30, L);
        float shine = lobe(a1, rough + 0.05) * 0.95 + lobe(a1, 0.6) * 0.20 + lobe(a2, rough * 0.8 + 0.03) * 0.42 + lobe(a2, 0.45) * 0.10;
        float groove = mix(0.55, 1.0, g) * mix(0.75, 1.0, wide);
        float lit = shine * groove * mix(0.35, 1.25, L) * (1.0 + level * 0.3);
        vec3 lamp = mix(vec3(0.93, 0.95, 1.0), light.rgb, 0.42);
        vec3 v = vec3(0.012) + lamp * lit * 0.62 * zone + lamp * shine * 0.10 * (1.0 - zone);
        float played = step(needle, r), n = r - needle;
        v = mix(v * 0.62, v, played) + light.rgb * played * zone * L * 0.035 * groove;
        v += light.rgb * (exp(-n * n / 3.0) * 0.5 + exp(-abs(n) / 16.0) * 0.07) * zone;
        v += lamp * smoothstep(4.0, 0.0, abs(r - RO + 3.0)) * (0.10 + 0.5 * lobe(a1, 0.5) + 0.3 * lobe(a2, 0.4));
        float ca = cos(turn), sa = sin(turn);
        vec2 m = vec2(ca * d.x + sa * d.y, ca * d.y - sa * d.x) / (LABEL * 2.0) + 0.5;
        vec3 k = texture(cover, m).rgb * (0.90 + 0.12 * lobe(a1, 0.7)) * (1.0 - 0.55 * smoothstep(9.0, 0.0, LABEL - r));
        v = mix(v, k, clamp((LABEL - r) / px + 0.5, 0.0, 1.0));
        v = mix(v, vec3(0.01), clamp((13.0 - r) / px, 0.0, 1.0)) + vec3(0.35) * smoothstep(1.6, 0.0, abs(r - 13.5));
        v *= mix(1.0, 0.72, smoothstep(300.0, 1500.0, u.x * 0.6 + u.y * 0.7) * slope);
        c = mix(c, v, disc);
    }
    c += (hash(dot(u, vec2(1.0, 57.31))) - 0.5) * 0.008;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
