#version 440
// droplet-bevel.frag — optical-glass droplet-lens bevel (design/master-spec.md §2.3, Specular/Fresnel mode).
// No backdrop sampling: the inner band (bevelWidth px) along the edge is shaded like a glass lens lit by the
// desktop light; the interior stays flat, so text and icons inside are untouched.
// source: the surface's fill as a mask (alpha) — notches and skew clip the bevel to the real outline.
// The band follows a rounded / 45°-chamfered box; radius and chamfer are clamped here, so 999 (pill) radii
// and narrow surfaces never invert or tear. glint (0..1) is a one-shot diagonal sweep; 0 or 1 = off.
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
    float t = clamp(-d / bw, 0.0, 1.0);          // 0 at the edge -> 1 at the inner end of the band
    if (t >= 1.0 || inside <= 0.0) { fragColor = vec4(0.0); return; }

    // outward normal of the outline (SDF gradient)
    vec2 ex = vec2(0.5, 0.0), ey = vec2(0.0, 0.5);
    vec2 g = vec2(sdShape(p + ex, b, r, c) - sdShape(p - ex, b, r, c),
                  sdShape(p + ey, b, r, c) - sdShape(p - ey, b, r, c));
    vec2 n2 = length(g) > 1e-5 ? normalize(g) : vec2(0.0, -1.0);

    // droplet profile h(t) = sqrt(1 - (1 - t)^2): steep at the edge, flat inside
    float u = 1.0 - t;
    float slope = min(u / sqrt(max(1.0 - u * u, 0.0625)), 4.0);
    vec3 N = normalize(vec3(n2 * slope, 1.0));
    vec3 L = normalize(vec3(lightLocal - (p + b), max(m, 24.0) * 2.0));
    float ndl = dot(N, L) - L.z;                // relative to the flat interior: + lit, - shaded

    float fres = u * u * u;                      // thin bright meniscus right at the edge
    float diag = (qt_TexCoord0.x + qt_TexCoord0.y) * 0.5;
    float sweep = (glint > 0.0 && glint < 1.0) ? exp(-pow((diag - (glint * 1.4 - 0.2)) * 9.0, 2.0)) : 0.0;

    float hi = clamp((max(ndl, 0.0) * 1.6 + fres * 0.22 + sweep * 0.9) * u, 0.0, 1.0) * strength;
    float lo = clamp(max(-ndl, 0.0) * 1.2 * u, 0.0, 1.0) * strength * 0.55;

    float k = mask * inside * qt_Opacity;
    vec4 hiC = vec4(tint.rgb * hi, hi);
    vec4 loC = vec4(shade.rgb * lo, lo);
    fragColor = (hiC + (1.0 - hiC.a) * loC) * k;
}
