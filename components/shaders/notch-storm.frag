#version 440
// notch-storm.frag — one grain of notch-storm.vert.
layout(location = 0) in vec4 vColor;
layout(location = 1) in vec4 vDot;
layout(location = 0) out vec4 fragColor;

void main() {
    if (vColor.a <= 0.003) discard;
    float a = clamp(vDot.z + 0.5 - length(vDot.xy), 0.0, 1.0) * vColor.a;
    fragColor = vec4(vColor.rgb * a, a * vDot.w);
}
