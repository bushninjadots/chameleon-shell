#version 440
// droplet-bevel.frag — optical-glass droplet-lens bevel (design/master-spec.md §2.3 + liquid-glass caustic optics).
// No backdrop sampling: shades an inner bevelWidth band with dome normal, RGB prism-split entry highlight,
// opposite-edge exit caustic (warm core + cool inner fringe), subtle edge darkening, and one-shot diagonal glint.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // px
    vec2 lightLocal;   // light in this item's px coords
    vec4 tint;         // opaque sRGB: highlight colour (Theme)
    vec4 shade;        // opaque sRGB: shadow colour (Theme.base)
    float radius;      // px, clamped to min(w, h) / 2
    float chamfer;     // px, clamped to 0.45 · min(w, h)
    float bevelWidth;  // px, inner band width (6–10)
    float strength;    // 0..1 overall
    float glint;       // 0..1 sweep position; 0 or 1 = no sweep
};
layout(binding = 1) uniform sampler2D source;

float sdShape(vec2 p, vec2 b, float r, float c) {
    vec2 q = abs(p) - b + vec2(r);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    if (c > 0.0) d = max(d, (abs(p.x) + abs(p.y) - (b.x + b.y - c)) * 0.70710678);
    return d;
}

float ringBand(float depth, float at, float width) {
    float z = (depth - at) / max(width, 0.2);
    return exp(-z * z);
}

void main() {
    float mask = texture(source, qt_TexCoord0).a;
    if (mask <= 0.001) { fragColor = vec4(0.0); return; }

    vec2 size = max(itemSize, vec2(1.0));
    vec2 b = size * 0.5;
    vec2 p = qt_TexCoord0 * size - b;
    float m = min(b.x, b.y);
    float r = clamp(radius, 0.0, m);
    float c = r > 0.0 ? 0.0 : clamp(chamfer, 0.0, 0.9 * m);
    float bw = clamp(bevelWidth, 1.0, max(1.0, m * 0.8));

    float d = sdShape(p, b, r, c);
    float inside = 1.0 - smoothstep(-0.5, 0.5, d);
    float depth = -d;
    float t = clamp(depth / bw, 0.0, 1.0);          // 0 at the edge -> 1 at the inner end of the band
    if (t >= 1.0 || inside <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 ex = vec2(0.5, 0.0), ey = vec2(0.0, 0.5);
    vec2 g = vec2(sdShape(p + ex, b, r, c) - sdShape(p - ex, b, r, c),
                  sdShape(p + ey, b, r, c) - sdShape(p - ey, b, r, c));
    vec2 n2 = length(g) > 1e-5 ? normalize(g) : vec2(0.0, -1.0);

    float u = 1.0 - t;
    float slope = min(u / sqrt(max(1.0 - u * u, 0.0625)), 4.0);
    vec3 N = normalize(vec3(n2 * slope, 1.0));
    vec3 L = normalize(vec3(lightLocal - (p + b), max(m, 24.0) * 2.0));
    float ndl = dot(N, L) - L.z;

    float fres = u * u * u;
    float diag = (qt_TexCoord0.x + qt_TexCoord0.y) * 0.5;
    float sweep = (glint > 0.0 && glint < 1.0) ? exp(-pow((diag - (glint * 1.4 - 0.2)) * 9.0, 2.0)) : 0.0;

    float scale = clamp(bw / 6.0, 0.55, 1.35);
    // Entry prism-split along the lit meniscus (R outward, B inward)
    float litFace = clamp(max(ndl, 0.0) * 1.35, 0.0, 1.0);
    vec3 entrySplit = vec3(ringBand(depth, 1.0 * scale, 0.85 * scale),
                           ringBand(depth, 1.35 * scale, 0.85 * scale),
                           ringBand(depth, 1.75 * scale, 0.85 * scale)) * litFace * 0.22;
    // Far-side focused exit caustic: warm core + cool inner fringe
    float farFace = clamp(max(-ndl, 0.0) * 1.35, 0.0, 1.0);
    vec3 exitCaustic = (vec3(1.0, 0.84, 0.62) * ringBand(depth, 2.4 * scale, 1.25 * scale) * 0.24
                      + vec3(0.55, 0.72, 1.0) * ringBand(depth, 4.1 * scale, 1.45 * scale) * 0.14) * farFace;

    float hi = clamp((max(ndl, 0.0) * 1.55 + fres * 0.22 + sweep * 0.9) * u, 0.0, 1.0) * strength;
    vec3 hiRgb = clamp(tint.rgb * hi + (entrySplit + exitCaustic) * strength, vec3(0.0), vec3(1.0));
    float hiA = max(hi, max(hiRgb.r, max(hiRgb.g, hiRgb.b)));

    float lensDark = 0.08 * exp(-depth / max(3.0, 10.0 * scale)) * (1.0 - clamp(hiA, 0.0, 1.0));
    float lo = clamp(max(-ndl, 0.0) * 1.15 * u * 0.55 + lensDark, 0.0, 1.0) * strength;

    float k = mask * inside * qt_Opacity;
    vec4 hiC = vec4(hiRgb * hiA, hiA);
    vec4 loC = vec4(shade.rgb * lo, lo);
    fragColor = (hiC + (1.0 - hiC.a) * loC) * k;
}
