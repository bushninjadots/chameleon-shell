#version 440
// cybergirl-dot.frag — one round grain of her or her smoke (grain.glsl). Large ones, close to the screen, are soft towards the edge.
layout(location = 0) in vec4 vColor;
layout(location = 2) in vec3 vDot;
layout(location = 0) out vec4 fragColor;

void main() {
    if (vColor.a <= 0.003) discard;
    float d = length(vDot.xy), a = vColor.a * clamp(vDot.z + 0.5 - d, 0.0, 1.0);
    if (vDot.z > 1.7 && vDot.z < 9.0 || vDot.z > 9.0) a *= 1.0 - 0.6 * min(1.0, d / vDot.z);
    fragColor = vec4(vColor.rgb * a, a);
}
