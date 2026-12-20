#version 440
// glass-refract.frag — SDF optical refraction for Chameleon glass surfaces (chameleon-vzd).
// Adapted from liquid-glass refract.frag, adding 45-degree chamfer support alongside rounded radii:
//   - rimOnly = 0 ("wallpaper" mode): pulls backdrop pixels inward along the outer bevel band with
//     cubic strength curve, RGB chromatic split, and gentle interior magnification.
//   - rimOnly = 1 ("screen" live capture): samples strictly outside the shape (-d + 2 + bend * rim * 1.3)
//     so it never creates a feedback loop against its own last frame, leaving the interior to compositor blur.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // host rect in px
    vec2 itemPos;      // top-left on screen in px
    vec2 screenSize;   // screen size in px (src spans the screen)
    float radius;      // corner radius px
    float chamfer;     // 45-deg chamfer px (used when radius == 0)
    float rim;         // edge bend band px
    float strength;    // 0..1
    float liquid;
    float rimOnly;     // 0 = full wallpaper refraction, 1 = rim-only live screencopy
};
layout(binding = 1) uniform sampler2D src;

float sdShape(vec2 p, vec2 b, float r, float c) {
    vec2 q = abs(p) - b + vec2(r);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    if (c > 0.0) d = max(d, (abs(p.x) + abs(p.y) - (b.x + b.y - c)) * 0.70710678);
    return d;
}

void main() {
    vec2 size = max(itemSize, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    vec2 half_ = size * 0.5;
    vec2 p = px - half_;
    float m = min(half_.x, half_.y);
    float r = clamp(radius, 0.0, m);
    float c = r > 0.0 ? 0.0 : clamp(chamfer, 0.0, 0.9 * m);
    float bw = clamp(rim, 1.0, max(1.0, m * 0.85));

    float d = sdShape(p, half_, r, c);
    if (d > 0.5 || d < -bw) { fragColor = vec4(0.0); return; }   // edge band only: the interior is never lensed (master-spec §2.3)

    vec2 ex = vec2(0.75, 0.0), ey = vec2(0.0, 0.75);
    vec2 g = vec2(sdShape(p + ex, half_, r, c) - sdShape(p - ex, half_, r, c),
                  sdShape(p + ey, half_, r, c) - sdShape(p - ey, half_, r, c));
    vec2 n = length(g) > 1e-5 ? normalize(g) : vec2(0.0, -1.0);

    float t = clamp(1.0 + d / bw, 0.0, 1.0);
    float bend = t * t * t;

    vec2 at = rimOnly > 0.5
        ? px + n * (-d + 2.0 + bend * bw * 1.3)
        : half_ + p * (1.0 - 0.05 * strength) + n * bend * bw * 1.35 * strength;
    // A rounded fluid meniscus bends most just inside the edge. Fade the
    // sample into the centre so a borderless lens has no hard inner seam.
    // In live screencopy mode (rimOnly = 1), keep sampling strictly outside the shape.
    if (liquid > 0.5) {
        bend = smoothstep(0.0, 1.0, t);
        if (rimOnly <= 0.5) {
            at = px + n * bw * strength * (1.7 * bend - 0.34 * sin(3.141593 * t));
        } else {
            at = px + n * (-d + 2.0 + bend * bw * 1.3 * strength);
        }
    }
    vec2 ca = n * bend * (liquid > 0.5 ? 3.2 : 2.0) * strength;
    vec2 uvBase = clamp((itemPos + at) / max(screenSize, vec2(1.0)), vec2(0.0), vec2(1.0));
    vec2 uvRed = clamp((itemPos + at + ca) / max(screenSize, vec2(1.0)), vec2(0.0), vec2(1.0));
    vec2 uvBlue = clamp((itemPos + at - ca) / max(screenSize, vec2(1.0)), vec2(0.0), vec2(1.0));

    vec3 col = vec3(texture(src, uvRed).r,
                    texture(src, uvBase).g,
                    texture(src, uvBlue).b);

    float base = rimOnly > 0.5 ? 0.0 : 0.14;
    float a = (base + (rimOnly > 0.5 ? 0.82 : 0.76) * bend) * clamp(strength, 0.0, 1.0) * clamp(0.5 - d, 0.0, 1.0);
    if (liquid > 0.5) {
        float light = max(0.0, dot(n, vec2(-0.6, -0.8)));
        col = mix(col, vec3(1.0), 0.42 * light * bend);
        a *= smoothstep(0.0, 0.35, t);
    }
    fragColor = vec4(col * a, a) * qt_Opacity;
}
