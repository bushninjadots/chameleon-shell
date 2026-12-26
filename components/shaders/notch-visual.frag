#version 440

// notch-visual.frag — the music visualiser inside a grown notch (modules/activity/ActivityVisual.qml). Twelve bands, bass in
// the middle, mirrored to both sides and up and down. Three looks: bars, a field of dots, three crossing waves.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 mood;           // music 0..1, look (0 bars, 1 dots, 2 waves), phase, unused
    vec4 inkA;
    vec4 inkB;
    vec4 inkC;
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
} u;

float band(int i) {
    vec4 v = i < 4 ? u.bandsA : i < 8 ? u.bandsB : u.bandsC;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}
float level(float at) {
    float f = clamp(at, 0.0, 1.0) * 11.0;
    int i = int(min(floor(f), 10.0));
    return min(mix(band(i), band(i + 1), smoothstep(0.0, 1.0, f - float(i))) * 1.35, 1.0) * u.mood.x;
}
vec3 ink(float at) {     // the three wallpaper colours, middle to ends
    return at < 0.5 ? mix(u.inkA.rgb, u.inkB.rgb, at * 2.0) : mix(u.inkB.rgb, u.inkC.rgb, at * 2.0 - 1.0);
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * u.resolution;
    float half_ = u.resolution.x * 0.5, tall = u.resolution.y * 0.5;
    float at = abs(p.x) / max(half_, 1.0);
    float ends = 1.0 - smoothstep(0.86, 1.0, at);
    vec3 col = ink(at);
    float a = 0.0;

    if (u.mood.y < 0.5) {                                          // bars, 3 px wide every 5 px
        float mid = floor(p.x / 5.0) * 5.0 + 2.5;
        float lv = level(abs(mid) / half_);
        float h = max(1.0, lv * tall) - 1.0;                       // the round caps reach the last pixel
        vec2 q = vec2(p.x - mid, max(abs(p.y) - max(h - 0.5, 0.0), 0.0));
        a = clamp(1.5 + 0.5 - length(q), 0.0, 1.0) * (0.45 + 0.55 * smoothstep(0.0, 0.35, lv));
    } else if (u.mood.y < 1.5) {                                   // dots every 4 px; the lit ones stand up to the level
        vec2 cell = (floor(p / 4.0) + 0.5) * 4.0;
        float reach = level(abs(cell.x) / half_) * tall;
        float lit = 1.0 - smoothstep(reach - 1.0, reach + 2.5, abs(cell.y));
        float r = mix(0.7, 1.55, lit);
        a = clamp(r + 0.5 - length(p - cell), 0.0, 1.0) * mix(0.22, 1.0, lit);
    } else {                                                       // three waves crossing, still at the ends
        float still = 1.0 - at * at;
        vec3 sum = vec3(0.0);
        for (int k = 0; k < 3; k++) {
            float f = float(k);
            float lv = level(at * 0.8 + 0.1 * f);
            float turn = p.x * (0.034 + 0.013 * f) + u.mood.z * (1.6 - 0.9 * f) + f * 2.1;
            float y = sin(turn) * (tall - 2.5) * still * (0.10 * u.mood.x + 0.90 * lv);
            float slope = cos(turn) * (tall - 2.5) * still * lv * (0.034 + 0.013 * f);
            float d = abs(p.y - y) / sqrt(1.0 + slope * slope);
            float line = clamp(1.35 - d, 0.0, 1.0) + 0.30 * exp(-d * d / 9.0);
            vec3 c = k == 0 ? u.inkA.rgb : k == 1 ? u.inkB.rgb : u.inkC.rgb;
            line = min(line, 1.0) * (k == 0 ? 1.0 : 0.8);
            sum = max(sum, c * line);
            a = max(a, line);
        }
        col = a > 0.001 ? min(sum / a, vec3(1.0)) : col;
    }
    a *= ends;
    fragColor = vec4(col, 1.0) * a * u.qt_Opacity;
}
