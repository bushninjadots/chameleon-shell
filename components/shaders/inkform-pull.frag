#version 440
#extension GL_GOOGLE_include_directive : require
// inkform-pull.frag — only what is written or drawn in a torn-off patch shows, never the patch itself: a pixel counts as far as
// it differs from the paper around it (inkform-pull.vert). On its way in it turns into the launcher's ink.
layout(location = 0) in vec2 vUv;
layout(location = 1) in vec2 vIn;
layout(location = 2) in vec4 vPaper;
layout(location = 3) in vec2 vInk;
layout(location = 4) in vec2 vAt;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    vec2 res;
    vec4 view;
    vec2 ringC;
    float ringR;
    float holes;
    vec4 startsA;
    vec4 startsB;
    vec4 keep;
    vec4 quiet;
    vec4 nearby;
    vec4 goal;
    vec4 going;
    vec4 ink;
    vec4 tint;
    float cols;
};
layout(binding = 1) uniform sampler2D shot;
#include "ink-soak.glsl"

float inside(vec4 r) {
    vec2 k = smoothstep(vec2(-14.0), vec2(6.0), vAt - r.xy) * smoothstep(vec2(-14.0), vec2(6.0), r.xy + r.zw - vAt);
    return k.x * k.y;
}

void main() {
    if (vPaper.a <= 0.003) discard;
    vec3 c = textureLod(shot, vUv, 0.0).rgb;
    vec2 edge = smoothstep(vec2(0.0), vec2(0.07, 0.16), vIn) * smoothstep(vec2(0.0), vec2(0.07, 0.16), 1.0 - vIn);
    float mark = smoothstep(0.05, 0.22, distance(c, vPaper.rgb)) * edge.x * edge.y;
    float a = vPaper.a * qt_Opacity * (1.0 - going.w);
    if (vInk.y > 0.5) {                                              // the place it left: paper where the writing was
        a *= smoothstep(0.02, 0.10, distance(c, vPaper.rgb)) * edge.x * edge.y;
        fragColor = vec4(vPaper.rgb * a, a);
        return;
    }
    // while the launcher is there, its results and its query are left free
    float there = 1.0 - max(going.y, smoothstep(0.0, 0.2, going.x));
    a *= mark * (1.0 - 0.80 * there * inside(keep)) * (1.0 - 0.92 * there * inside(quiet));
    vec3 col = mix(c, soakInk(c, ink.rgb, tint.rgb), vInk.x);
    col = mix(col, tint.rgb, 0.8 * going.y);                         // over a window that is just opening: a colour that shows on any
    fragColor = vec4(col * a, a);
}
