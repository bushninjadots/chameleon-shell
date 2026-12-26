#version 440

// notch-lightning.frag — the Lightning visualiser of the activity pop-up (modules/activity/ActivityVisual.qml): arcs jumping
// from end to end. The first is always there while music plays, a thin thread; five more strike as their bands get loud.
// Bass in the middle, treble at both ends.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 box;            // px
    vec4 mood;           // music 0..1, time, seconds since the last beat, 1: on a light surface
    vec4 inkA;
    vec4 inkB;
    vec4 inkC;
    vec4 core;           // the white-hot middle of an arc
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
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float arc(vec2 u, float x, float k, float seed, float reach) {
    float a = 0.0, w = 0.5, f = 1.6;
    for (int i = 0; i < 6; i++) { a += (noise(vec2(x * f * 4.0 + seed, k * 7.3 + float(i) * 3.1)) - 0.5) * w; w *= 0.56; f *= 2.03; }
    a *= reach * (1.0 - x * x);
    return u.y - a / sqrt(1.0 + a * a * 5.0);      // never past the edge, and never flat against it
}

void main() {
    vec2 u = (qt_TexCoord0 - 0.5) * box / box.y;
    float x = qt_TexCoord0.x * 2.0 - 1.0, l = level(x), px = 1.0 / box.y, reach = 0.45 + 1.5 * max(l, 0.3 * mood.x);
    vec3 glow = vec3(0.0);
    float hot = 0.0;
    for (int i = 0; i < 6; i++) {
        float k = float(i), t = mood.y * (11.0 + 3.0 * k), q = floor(t), f = fract(t);
        float on = i == 0 ? 0.7 + 0.5 * mood.x : smoothstep(0.12, 0.55, band(i * 2)) * (0.35 + 0.65 * step(0.3, h1(q * 1.7 + k)));
        if (on < 0.01) continue;
        float d = abs(mix(arc(u, x, k, h1(q + k * 31.0) * 40.0, reach), arc(u, x, k, h1(q + 1.0 + k * 31.0) * 40.0, reach), smoothstep(0.6, 1.0, f)));
        vec3 ink = i == 0 || i == 3 ? inkA.rgb : i == 1 || i == 4 ? inkB.rgb : inkC.rgb;
        glow += on * ink * (0.010 + 0.016 * l) * max(1.0 / (d + 0.012) - 2.2, 0.0);
        hot += on * smoothstep(px * 1.5, 0.0, d) * (1.1 + l);
    }
    glow += mix(inkA.rgb, inkB.rgb, qt_TexCoord0.x) * exp(-abs(u.y) * 13.0) * (0.08 + 0.4 * exp(-mood.z * 7.0)) * (0.4 + l);
    float ends = (1.0 - smoothstep(0.80, 1.0, abs(x))) * smoothstep(0.5, 0.36, abs(u.y)) * mood.x;
    vec3 c = 1.0 - exp(-(glow + core.rgb * hot) * ends * 1.5);
    float a = max(c.r, max(c.g, c.b));
    if (mood.w > 0.5) {                      // on a light surface light adds nothing: the arcs are drawn in ink
        float g = max(glow.r, max(glow.g, glow.b));
        a = 1.0 - exp(-(g * 0.7 + hot) * ends * 1.5);
        c = mix(glow / max(g, 0.001) * 0.75, core.rgb, clamp(hot, 0.0, 1.0) * 0.4) * a;
    }
    fragColor = vec4(c, a) * qt_Opacity;
}
