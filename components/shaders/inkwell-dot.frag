#version 440
// inkwell-dot.frag — one round grain (inkwell-grains.vert, inkwell-ring.vert); drops the connector cells between them.
// No uniform block here: the two vertex shaders have different ones, and hand their opacity over in the colour.
layout(location = 0) in vec4 vColor;
layout(location = 1) in float vCol;
layout(location = 2) in vec3 vDot;
layout(location = 0) out vec4 fragColor;

void main() {
    if (mod(vCol, 2.0) > 1.001 || vColor.a <= 0.003) discard;
    float a = vColor.a * clamp(vDot.z + 0.5 - length(vDot.xy), 0.0, 1.0);
    fragColor = vec4(vColor.rgb * a, a);
}
