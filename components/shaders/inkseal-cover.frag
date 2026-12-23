#version 440
#extension GL_GOOGLE_include_directive : require
// inkseal-cover.frag — the lock's background while it pours over the desktop or drains off it (lock/SealFace.qml).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec2 res;
    float qt_Opacity;
    float q;
    float ph;
    float kind;
};
layout(binding = 1) uniform sampler2D back;
#include "inkseal-edge.glsl"

void main() {
    vec2 p = qt_TexCoord0 * res;
    float d = p.y - frontY(p.x, q, ph, kind, res.y);
    float a = kind < 0.5 ? 1.0 : clamp((kind > 1.5 ? d : -d) + 0.5, 0.0, 1.0);
    fragColor = texture(back, qt_TexCoord0) * a * qt_Opacity;
}
