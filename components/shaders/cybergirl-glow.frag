#version 440
// cybergirl-glow.frag — see cybergirl-glow.vert. Mostly light: it brightens what is behind it more than it covers it.
layout(location = 0) in vec3 vGlow;
layout(location = 0) out vec4 fragColor;

void main() {
    float a = pow(max(0.0, 1.0 - length(vGlow.xy)), 2.6) * vGlow.z;
    fragColor = vec4(vec3(1.0, 0.42, 0.12) * a, a * 0.35);
}
