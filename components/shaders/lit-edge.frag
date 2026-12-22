#version 440

// lit-edge.frag — one lit line along a window's edge: brightest in the middle, gone before the corners, with a soft glow to
// both sides. "along" runs with the line, "across" away from it. With music the glow breathes with the spectrum, bass in
// the middle. Striped = needs attention.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 shape;          // line thickness px, glow px, lit share of the length 0..1, upright (1 = a left or right edge)
    vec4 mood;           // music 0..1, stripes 0..1, unused, unused
    vec4 lineColor;
    vec4 hotColor;
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
} u;

float band(int i) {
    vec4 v = i < 4 ? u.bandsA : i < 8 ? u.bandsB : u.bandsC;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * u.resolution;
    vec2 size = u.resolution;
    if (u.shape.w > 0.5) { p = p.yx; size = size.yx; }
    float reach = size.x * 0.5 * u.shape.z;                        // half the lit length
    float at = abs(p.x) / max(reach, 1.0);
    if (at >= 1.0) { fragColor = vec4(0.0); return; }

    float f = at * 11.0;
    int i = int(min(floor(f), 10.0));
    float level = mix(band(i), band(i + 1), smoothstep(0.0, 1.0, f - float(i))) * u.mood.x;
    float ends = 1.0 - smoothstep(0.72, 1.0, at);
    float calm = 1.0 - 0.45 * u.mood.x;                            // with music on, the quiet glow is lower than the still one

    float off = max(abs(p.y) - u.shape.x * 0.5, 0.0);
    float line = clamp(u.shape.x * 0.5 + 0.5 - abs(p.y), 0.0, 1.0);
    float spread = max(u.shape.y * (calm + level * 1.1), 0.01);
    float edge = 1.0 - smoothstep(size.y * 0.5 - 3.0, size.y * 0.5, abs(p.y));
    float glow = u.shape.y > 0.0 ? 0.55 * exp(-off * off / (2.0 * spread * spread)) * (calm + level * 0.7) * edge : 0.0;

    float stripe = clamp(abs(fract((p.x + p.y) / 12.0) - 0.5) * 12.0 - 2.5, 0.0, 1.0);
    line *= mix(1.0, stripe, u.mood.y);
    vec4 ink = mix(u.lineColor, u.hotColor, (1.0 - smoothstep(0.0, 0.8, at)) * (1.0 - u.mood.y));
    float a = clamp(max(line, glow), 0.0, 1.0) * ends * ink.a;
    fragColor = vec4(ink.rgb, 1.0) * a * u.qt_Opacity;
}
