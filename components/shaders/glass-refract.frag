#version 440
// glass-refract.frag — the glass edge that bends what lies behind it (GlassRefraction.qml).
// The edge is treated as a lens as wide as `rim`: every pixel in that band shows a point further out along the edge's own
// direction, and the closer to the outline the further out. Red and blue land a little apart, as in real glass.
// Two sources: the wallpaper (live = 0), and a live picture of the screen (live = 1). The live picture holds this very
// glass, so there it only ever looks outside its own outline; otherwise it would show itself, again and again.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // px
    vec2 itemPos;      // top-left corner on the screen, px
    vec2 screenSize;   // px; src covers the whole screen
    float radius;      // round corners, px
    float chamfer;     // cut corners, px; only when radius is 0
    float rim;         // width of the lens, px
    float strength;    // 0..1
    float live;        // 0 = wallpaper, 1 = the screen itself
};
layout(binding = 1) uniform sampler2D src;

// px from the outline: below 0 inside, above 0 outside. The item is symmetric, so one corner stands for all four.
float outline(vec2 fromCentre, vec2 halfSize, float round_, float cut) {
    vec2 corner = halfSize - abs(fromCentre);                  // px left to the two nearest sides
    vec2 past = vec2(round_) - corner;
    float d = max(past.x, past.y) > 0.0 ? length(max(past, 0.0)) - round_ : -min(corner.x, corner.y);
    return cut > 0.0 ? max(d, (cut - corner.x - corner.y) * 0.70710678) : d;
}

vec2 onScreen(vec2 px) { return clamp((itemPos + px) / max(screenSize, vec2(1.0)), 0.0, 1.0); }

void main() {
    vec2 size = max(itemSize, vec2(1.0)), middle = size * 0.5, px = qt_TexCoord0 * size, p = px - middle;
    float shortHalf = min(middle.x, middle.y);
    float round_ = clamp(radius, 0.0, shortHalf), cut = round_ > 0.0 ? 0.0 : clamp(chamfer, 0.0, 0.9 * shortHalf);
    float width = clamp(rim, 1.0, max(1.0, shortHalf * 0.85));
    float d = outline(p, middle, round_, cut);
    if (d > 0.5 || d < -width) { fragColor = vec4(0.0); return; }   // the inside stays clear (master-spec §2.3)

    const float H = 0.75;                                       // the way out: where the distance grows fastest
    vec2 slope = vec2(outline(p + vec2(H, 0.0), middle, round_, cut) - outline(p - vec2(H, 0.0), middle, round_, cut),
                      outline(p + vec2(0.0, H), middle, round_, cut) - outline(p - vec2(0.0, H), middle, round_, cut));
    vec2 outward = dot(slope, slope) > 1e-10 ? normalize(slope) : vec2(0.0, -1.0);

    float near = clamp(1.0 + d / width, 0.0, 1.0);              // 0 at the inner end of the lens, 1 on the outline
    float bend, split, cover;
    vec2 seen;
    if (live > 0.5) {
        bend = smoothstep(0.0, 1.0, near);
        seen = px + outward * (2.0 - d + 1.3 * width * strength * bend);        // 2 px clear of the outline, then further
        split = 3.2;
        cover = 0.82 * bend * smoothstep(0.0, 0.35, near);                      // no seam where the lens begins
    } else {
        bend = near * near * near;
        seen = middle + p * (1.0 - 0.05 * strength) + outward * (1.35 * width * strength * bend);
        split = 2.0;
        cover = 0.14 + 0.76 * bend;
    }
    vec2 apart = outward * (split * strength * bend);
    vec3 col = vec3(texture(src, onScreen(seen + apart)).r, texture(src, onScreen(seen)).g, texture(src, onScreen(seen - apart)).b);
    if (live > 0.5) col = mix(col, vec3(1.0), 0.42 * bend * max(0.0, dot(outward, vec2(-0.6, -0.8))));   // lit from the top left
    float a = cover * clamp(strength, 0.0, 1.0) * clamp(0.5 - d, 0.0, 1.0);
    fragColor = vec4(col, 1.0) * (a * qt_Opacity);
}
