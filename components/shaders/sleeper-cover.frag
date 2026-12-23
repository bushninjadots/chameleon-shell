#version 440
#extension GL_GOOGLE_include_directive : require
// sleeper-cover.frag — the part of a picture that has not moved while sleeper-breath.vert's grains are on their way: the frozen
// desktop until it lets go (in), the lock's background until the desktop is uncovered (out).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec2 res;
    vec2 mouth;
    float qt_Opacity;
    float q;
    float dir;
};
layout(binding = 1) uniform sampler2D picture;
#include "sleeper.glsl"

void main() {
    vec2 p = qt_TexCoord0 * res, cell = floor(p / 1.6);
    float a = along(p, mouth, res, q, dir, rnd3(cell.x, cell.y).z);
    if (dir < 1.5 ? a > 0.0 : a >= 1.0) discard;
    fragColor = vec4(texture(picture, qt_TexCoord0).rgb, 1.0) * qt_Opacity;
}
