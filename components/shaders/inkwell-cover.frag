#version 440
// inkwell-cover.frag — the real, sharp cover that Inkwell's grains settle into (modules/inkwell/InkwellBody.qml). It
// comes up between the grains, cell by cell, and lets go again when the ink has to move. The beat still runs through it,
// and it opens round the pointer so the grains under it can be stirred.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rad;         // px
    float settle;      // 0 ink, 1 the sharp cover
    float cell;        // px of one dissolving cell
    float front;
    float kick;
    float ptrK;
    vec2 ptr;
};
layout(binding = 1) uniform sampler2D cover;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void main() {
    vec2 p = qt_TexCoord0 * 2.0 - 1.0;
    float r = length(p), edge = clamp((0.985 - r) * rad + 0.5, 0.0, 1.0);
    if (edge <= 0.0) discard;
    float d = (r - front) / 0.15, lift = kick * exp(-d * d);
    vec3 c = texture(cover, p * (1.0 - lift * (1.02 - r) * 1.1) * 0.5 + 0.5).rgb;
    float n = h(floor(qt_TexCoord0 * 2.0 * rad / cell)), hold = settle * 1.3 - 0.3 * n;
    vec2 q = p - ptr;
    hold -= ptrK * smoothstep(0.40, 0.16, length(q) + (n - 0.5) * 0.12) * 1.4;
    float a = clamp(hold, 0.0, 1.0) * edge * qt_Opacity;
    fragColor = vec4(min(c + lift * 0.8, 1.0) * a, a);
}
