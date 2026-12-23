#version 440
#extension GL_GOOGLE_include_directive : require
// inkhold.frag — one grain of a picture (inkhold.vert): its own piece of the picture at rest, a round dot of one colour on the way.
layout(location = 0) in vec4 vCell;
layout(location = 1) in vec4 vLook;
layout(location = 2) in vec4 vBox;
layout(location = 3) in vec2 vCorner;
layout(location = 0) out vec4 fragColor;
#include "inkhold.glsl"
layout(binding = 1) uniform sampler2D pic;

void main() {
    if (mod(vBox.w, 2.0) > 1.001 || vLook.y <= 0.003) discard;    // the mesh joins neighbouring grains: not drawn
    vec2 uv = vCell.xy + vCorner * vCell.zw * (1.0 - vLook.x);
    vec4 c = texture(pic, clamp(uv, 0.0, 1.0));
    vec2 k = abs(uv - 0.5) * vBox.xy - vBox.xy * 0.5 + vBox.z;
    float edge = clamp(0.5 - (length(max(k, 0.0)) + min(max(k.x, k.y), 0.0) - vBox.z), 0.0, 1.0);
    float a = vLook.y * mix(edge, 1.0, vLook.x) * mix(1.0, smoothstep(0.5, 0.32, length(vCorner)), vLook.x);
    c.rgb = mix(c.rgb, ink.rgb * c.a, vLook.z) * mix(1.0, vLook.w, vLook.x);
    fragColor = vec4(min(c.rgb, vec3(c.a)), c.a) * a;
}
