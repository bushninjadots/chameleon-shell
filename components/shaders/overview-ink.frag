#version 440
// overview-ink.frag — colours overview-ink.vert's quads, with the soft edge a canvas would give them.
layout(location = 0) in vec4 vColor;
layout(location = 1) in vec3 vShape;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float px;
};

void main() {
    float r = vShape.z, d = vShape.y, cover;
    if (r > 0.0) cover = (r - length(vShape.xy)) / px + 0.5;
    else cover = (min(d + 0.5 * px, -r) - max(d - 0.5 * px, r)) / px;     // how much of the pixel the line covers
    float a = vColor.a * clamp(cover, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(vColor.rgb * a, a);
}
