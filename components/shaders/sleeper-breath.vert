#version 440
#extension GL_GOOGLE_include_directive : require
// sleeper-breath.vert — the lock's big moment (lock/SleeperBreath.qml): the frozen desktop goes grain by grain into the
// Sleeper's mouth, or the lock's background leaves it again and uncovers the desktop. The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec2 res;
    vec2 mouth;
    vec2 offset;       // where this block's grains start in the spread
    float qt_Opacity;
    float first;       // the first grain of this mesh in its block (a block is two meshes)
    float block;
    float q;           // 0..1
    float dir;         // 1 in, 2 out
    float grain;       // px
    float time;
    vec4 glint;        // the sparks' colour; w: 0 pale .. 1 this colour
};
layout(binding = 1) uniform sampler2D picture;
#include "sleeper.glsl"

#include "grain.glsl"

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, 8000.0), i = floor(col / 3.0) + first;
    vDot = vec3(0.0, 0.0, 9.0); vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    vec3 rr = rnd3(i, block + 40.0);
    vec2 u = fract(vec2(i * 0.7548776662, i * 0.5698402910) + offset + (rr.xy - 0.5) * 0.002), h = u * res;
    float a = along(h, mouth, res, q, dir, rr.z);
    if (a <= 0.0 || a >= 1.0) return;
    vec3 c = texture(picture, u).rgb;
    float spark = fract(rr.z * 37.0), e;
    vec2 p;
    vec3 hot = mix(vec3(0.93, 0.97, 1.0), glint.rgb * 1.3, glint.w);
    if (dir < 1.5) {
        e = a; p = mix(h, mouth, pow(a, 1.9));
        c = (c * (1.0 - 0.75 * a) + hot * 0.22 * smoothstep(0.80, 0.97, a) * step(0.95, spark)) * (1.0 - smoothstep(0.80, 1.0, a) * 0.7);
    } else {
        e = 1.0 - a; p = mix(mouth, h, 1.0 - pow(1.0 - a, 2.6));
        c = c * mix(0.25, 1.0, a) + hot * 0.26 * (1.0 - smoothstep(0.02, 0.35, a)) * step(0.90, spark);
    }
    vec2 d = p - mouth;
    float s = (dir < 1.5 ? 0.7 : -0.7) * e * (1.0 - 0.6 * e);
    p = mouth + mat2(cos(s), -sin(s), sin(s), cos(s)) * d + wave(h * 1.2 + rr.z * 90.0, time) * 44.0 * sin(e * 3.1416);
    float size = grain * mix(1.0, 0.62, sin(e * 3.1416));
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    vColor = vec4(c, qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + corner * size, 0.0, 1.0);
}
