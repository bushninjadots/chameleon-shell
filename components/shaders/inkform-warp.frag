#version 440
#extension GL_GOOGLE_include_directive : require
// inkform-warp.frag — the screen around the Inkform ring, drawn towards it (modules/launcher/InkformPull.qml). It shows the
// picture of the screen moved inwards: not at all at the outer edge, where it meets the real one without a seam, and more and
// more near the ring, in strands, so that lines and writing bend and are drawn out into it. Inside the ring the writing is gone, only
// the paper it stood on is left, and the query stands on them.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float amount;       // 0..1
    float ringR;        // px
    vec2 size;          // px; the ring is in the middle
    vec4 view;          // this item in the picture: origin, size (0..1)
};
layout(binding = 1) uniform sampler2D shot;

#include "screen-paper.glsl"

float hash21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.23); return fract(p.x * p.y); }
float noise(float x, float per, float row) {
    float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
    return mix(hash21(vec2(mod(i, per), row)), hash21(vec2(mod(i + 1.0, per), row)), f);
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * size;
    float r = length(vec2(p.x, p.y / 0.94)) / ringR, a = atan(p.y, p.x), far = 0.5 * min(size.x, size.y) / ringR;
    if (r >= far || amount <= 0.001) discard;
    if (r < 0.97) {
        vec4 paper = paperAt(shot, view.xy + qt_TexCoord0 * view.zw, 26.0 / size * view.zw);
        float a0 = 0.97 * paper.a * amount * qt_Opacity;
        fragColor = vec4(paper.rgb * a0, a0);
        return;
    }
    float near = 1.0 - smoothstep(0.96, far, r), turn = a / 6.28318531;
    turn = turn < 0.0 ? turn + 1.0 : turn;
    // strands: some directions are pulled far more than their neighbours
    float strand = 0.62 * noise(turn * 30.0, 30.0, 1.0) + 0.38 * noise(turn * 74.0, 74.0, 2.0);
    float swell = 0.5 + 0.5 * sin(r * 9.0 + t * 3.2 + 5.0 * noise(turn * 9.0, 9.0, 3.0));   // runs inwards
    float pull = amount * near * near * (0.16 + 0.95 * smoothstep(0.34, 0.86, strand) + 0.13 * swell);
    float bend = amount * 0.34 * near * near;
    float ca = cos(bend), sa = sin(bend), stretch = (r + pull) / r;
    vec2 q = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) * stretch;
    vec2 uv = view.xy + (q / size + 0.5) * view.zw;
    vec3 c = textureLod(shot, clamp(uv, vec2(0.001), vec2(0.999)), 0.0).rgb;
    float alpha = smoothstep(far, far - 0.25, r) * qt_Opacity;
    fragColor = vec4(c * alpha, alpha);
}
