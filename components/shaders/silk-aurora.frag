#version 440
// silk-aurora.frag — SilkField "aurora" look: translucent northern-light curtains hung from a slowly
// billowing line, combed into fine vertical filaments that shimmer. flow drifts the curtains sideways, the pointer
// brightens and gently parts them, a kick rolls a surge of light across, pulse / audio lift the glow. Same uniform
// block and premultiplied output as silk-sea.frag; the host renders it at 70% (soft shapes).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    float time;
    float mouseStrength;
    vec2 mousePos;
    vec2 mouseVel;
    float kickT;
    float kickDir;
    float pulse;
    float hasBgTex;
    vec4 baseColor;
    vec4 bodyColor;
    vec4 crestColor;
    vec4 glowColor;
    vec4 audio;     // x bass, y mids, z highs (0..~1.5, smoothed by the host); w unused
    float flow;     // sideways glide in screen widths (workspace switches push it; never snaps back)
};

const float PI = 3.14159265;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

// value noise, smooth (C1) between lattice points: 4 hashes
float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    vec2 uv = px / size;
    float aspect = size.x / size.y;
    float t = time * 0.25;
    float x = uv.x * aspect + flow * 1.2;

    // pointer: curtains part sideways around it and catch its light
    float ms = clamp(mouseStrength, 0.0, 1.0);
    vec2 d = (px - mousePos) / size.y;
    float near = ms * exp(-dot(d, d) * 7.0);
    x += sign(d.x) * near * 0.07;

    // kick: a broad surge of light rolling across x
    float kt = clamp(kickT, 0.0, 1.0);
    float front = kickDir > 0.0 ? mix(-0.3, aspect + 0.3, 1.0 - kt) : mix(aspect + 0.3, -0.3, 1.0 - kt);
    float surge = sin(PI * kt) * exp(-pow((uv.x * aspect - front) / 0.4, 2.0));

    float hi = clamp(audio.z, 0.0, 1.5);
    float ink = 0.0, crest = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        // the curtain's hem: a slow billow plus a little noise
        float hem = 0.22 + 0.17 * fi + 0.07 * sin(x * 1.25 + fi * 2.1 + t * 0.7)
                  + 0.05 * (vnoise(vec2(x * 1.8 + fi * 5.0, t * 0.6)) - 0.5);
        float yy = uv.y - hem;
        // light peaks at the hem, fades softly downward and sharply upward
        float band = exp(-max(yy, 0.0) * (5.0 + 2.0 * fi)) * exp(-max(-yy, 0.0) * 38.0);
        // fine vertical filaments, bent by noise so they ripple
        float fil = 0.5 + 0.5 * sin(x * (55.0 + 18.0 * fi) + vnoise(vec2(x * 6.0, t + fi)) * 5.0 + t * 1.4);
        fil = fil * fil * fil;
        float shimmer = 0.65 + 0.35 * vnoise(vec2(x * 18.0, uv.y * 2.5 - t * 2.2)) * (1.0 + 0.6 * hi);
        float sway = 0.6 + 0.4 * sin(x * 0.7 + fi * 1.7 + t * 0.3);
        float c = band * (0.32 + 0.68 * fil * shimmer) * sway * (1.0 - 0.22 * fi);
        ink += c * 0.62;
        crest = max(crest, band * fil * smoothstep(0.55, 1.0, sway));
    }
    float lift = 1.0 + 0.35 * clamp(audio.x, 0.0, 1.5) + 0.45 * pulse + 0.8 * surge + 0.6 * near;
    ink *= lift;

    vec3 tone = mix(bodyColor.rgb, crestColor.rgb, clamp(crest * 0.9 + 0.3 * surge + 0.4 * near + 0.2 * pulse, 0.0, 1.0));
    // sky: a faint glow along the upper third, the base below
    float glow = exp(-pow((uv.y - 0.28) / 0.3, 2.0)) * (0.08 + 0.14 * pulse + 0.08 * surge);
    vec3 bg = mix(baseColor.rgb, glowColor.rgb, glow);
    // soft base, crests capped below opaque so text over the backdrop stays readable
    float inkA = clamp(ink, 0.0, 0.9);

    vec3 col = mix(bg, tone, inkA);
    float a = clamp(max(baseColor.a + glow * 0.5, inkA), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * a, a);
}
