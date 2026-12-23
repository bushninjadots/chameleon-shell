#version 440
// helix-ink.frag — one grain or small ring of helix-ink.vert; drops the connector cells between them.
layout(location = 0) in vec4 vColor;
layout(location = 1) in float vCol;
layout(location = 2) in vec4 vDot;
layout(location = 0) out vec4 fragColor;

void main() {
    if (mod(vCol, 2.0) > 1.001 || vColor.a <= 0.003) discard;
    float d = length(vDot.xy), a = clamp(vDot.z + 0.5 - d, 0.0, 1.0);
    a = mix(a, clamp(1.2 - abs(d - vDot.z + 0.6), 0.0, 1.0), vDot.w) * vColor.a;
    fragColor = vec4(vColor.rgb * a, a);
}
