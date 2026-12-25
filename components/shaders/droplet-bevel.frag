#version 440
// droplet-bevel.frag — the rounded inner edge of the glass, like the lip of a drop (design/master-spec.md §2.3).
// It reads nothing behind it: a band `bevelWidth` wide is shaded as a dome. Light goes in on the side facing it, where it
// parts into colours, and comes out focused on the far side, warm with a cool fringe. One glint can cross it diagonally.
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

// px from the outline: below 0 inside, above 0 outside (as in glass-refract.frag)
float outline(vec2 fromCentre, vec2 halfSize, float round_, float cut) {
    vec2 corner = halfSize - abs(fromCentre);
    vec2 past = vec2(round_) - corner;
    float d = max(past.x, past.y) > 0.0 ? length(max(past, 0.0)) - round_ : -min(corner.x, corner.y);
    return cut > 0.0 ? max(d, (cut - corner.x - corner.y) * 0.70710678) : d;
}

// soft lines that follow the outline: how bright each is at this depth, for lines lying `at` px in
vec3 lines(float depth, vec3 at, vec3 width) {
    vec3 off = (depth - at) / max(width, vec3(0.2));
    return exp(-off * off);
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

    float d = outline(p, b, r, c);
    float inside = 1.0 - smoothstep(-0.5, 0.5, d);
    float depth = -d;
    float t = clamp(depth / bw, 0.0, 1.0);          // 0 at the edge -> 1 at the inner end of the band
    if (t >= 1.0 || inside <= 0.0) { fragColor = vec4(0.0); return; }

    vec2 ex = vec2(0.5, 0.0), ey = vec2(0.0, 0.5);
    vec2 g = vec2(outline(p + ex, b, r, c) - outline(p - ex, b, r, c),
                  outline(p + ey, b, r, c) - outline(p - ey, b, r, c));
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
    // Red, green and blue enter at slightly different depths; the light leaves opposite, a warm line and a cool one behind it.
    float inSide = clamp(ndl * 1.35, 0.0, 1.0), outSide = clamp(-ndl * 1.35, 0.0, 1.0);
    vec3 entering = 0.22 * inSide * lines(depth, vec3(1.0, 1.35, 1.75) * scale, vec3(0.85 * scale));
    vec3 leaving = lines(depth, vec3(2.4, 4.1, 0.0) * scale, vec3(1.25, 1.45, 1.0) * scale) * vec3(0.24, 0.14, 0.0) * outSide;
    vec3 colours = entering + leaving.x * vec3(1.0, 0.84, 0.62) + leaving.y * vec3(0.55, 0.72, 1.0);

    float hi = clamp((max(ndl, 0.0) * 1.55 + fres * 0.22 + sweep * 0.9) * u, 0.0, 1.0) * strength;
    vec3 hiRgb = clamp(tint.rgb * hi + colours * strength, vec3(0.0), vec3(1.0));
    float hiA = max(hi, max(hiRgb.r, max(hiRgb.g, hiRgb.b)));

    // thick glass swallows a little light near its edge, wherever no highlight covers it
    float thick = 0.08 * (1.0 - clamp(hiA, 0.0, 1.0)) * exp(-depth / max(3.0, 10.0 * scale));
    float lo = strength * clamp(thick + 0.6325 * u * max(-ndl, 0.0), 0.0, 1.0);

    float k = mask * inside * qt_Opacity;
    vec4 hiC = vec4(hiRgb * hiA, hiA);
    vec4 loC = vec4(shade.rgb * lo, lo);
    fragColor = (hiC + (1.0 - hiC.a) * loC) * k;
}
