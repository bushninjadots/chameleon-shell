#version 440
#extension GL_GOOGLE_include_directive : require
// radio-grains.vert — a radio host as loose ink, one grain a dot (modules/radio/RadioGrains.qml, grain.glsl). `was` and `now` are
// sheets of three prints under each other, mouth shut to open: red is a dot's size, green says it is in the second ink.
#include "grain.glsl"
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cols;
    float rows;
    float cell;
    float mouth;     // 0 shut .. 2 open
    float turn;      // 0 the host before .. 1 this one
    float loose;     // 0 a clear station .. 1 only static
    float time;
    vec4 ink;
    vec4 edge;
};
layout(binding = 1) uniform sampler2D was;
layout(binding = 2) uniform sampler2D now;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 sheetAt(sampler2D sheet, vec2 c) {
    float m = clamp(mouth, 0.0, 2.0), a = min(1.0, floor(m));
    vec2 at = vec2((c.x + 0.5) / cols, (c.y + 0.5 + a * rows) / (3.0 * rows));
    return mix(textureLod(sheet, at, 0.0).rg, textureLod(sheet, at + vec2(0.0, 1.0 / 3.0), 0.0).rg, m - a);
}

void main() {
    float n = cols * rows, col = grainColumn(qt_MultiTexCoord0.x, n), q = floor(col / 3.0);
    vec2 c = vec2(mod(q, cols), floor(q / cols));
    float h = hash(c), k = hash(c + 71.0);
    // another host: every grain leaves in its own time, swings out and lands as a dot of the new face
    float p = smoothstep(h * 0.4, h * 0.4 + 0.6, turn), away = sin(p * 3.14159);
    vec2 v = mix(sheetAt(was, c), sheetAt(now, c), p);
    float dir = 6.28318 * k + c.y * 0.12;
    vec2 pos = (c + 0.5) * cell + vec2(cos(dir), sin(dir) - 0.4) * away * cell * (2.0 + 5.0 * h);
    // off the station the face comes apart into static
    float beat = floor(time * 14.0), s = hash(c + beat * 7.13);
    pos += (vec2(hash(c + beat * 1.7), hash(c + 19.0 + beat * 2.3)) - 0.5) * loose * loose * cell * 7.0;
    pos.x += loose * (1.0 - loose) * cell * 5.0 * sin(c.y * 0.55 + time * 9.0);
    float r = mix(v.r, step(0.74, s) * (0.25 + 0.5 * k), clamp(loose * 1.1 - 0.1, 0.0, 1.0));
    float px = sqrt(max(0.0, r)) * cell * 0.62;
    vec2 corner = (grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0) * (px > 0.12 ? px + 1.0 : 0.0);
    vec4 paint = mix(ink, edge, smoothstep(0.3, 0.7, v.g) * (1.0 - loose));
    vColor = vec4(paint.rgb, qt_Opacity * (1.0 - 0.35 * away) * (1.0 - 0.45 * loose) * mix(1.0, smoothstep(0.0, 0.3, c.x / cols), loose));   // static fades out beside the frequency
    vDot = vec3(corner, px);
    gl_Position = qt_Matrix * vec4(pos + corner, 0.0, 1.0);
}
