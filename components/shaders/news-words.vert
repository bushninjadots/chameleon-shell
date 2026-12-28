#version 440
#extension GL_GOOGLE_include_directive : require
// news-words.vert — "Ink words", a look of the news pop-up (modules/news/NewsInk.qml): the ink of the words before flies apart and comes
// together as the next ones. One grain for each spot of the box that is inked in the new words; it starts at the same place of the old box.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 box;            // the words: x, y, width, height
    vec4 was;            // the words before; no width: the ink falls out of the bar
    vec4 ink;            // the text's colour
    vec4 spark;
    vec2 grid;           // grains across and down
    float qt_Opacity;
    float cols;
    float come;          // 0 = the old words, 1 = the new ones
    float time;
    float loud;
    float grain;
    float side;          // +1 away from a top bar, -1 from a bottom bar
};
layout(binding = 1) uniform sampler2D pic;

out gl_PerVertex { vec4 gl_Position; };

float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5);
    float q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vColor = vec4(0.0); vDot = vec3(0.0);
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);
    if (q >= grid.x * grid.y) return;
    float s1 = h(q, 1.0), s2 = h(q, 2.0), s3 = h(q, 3.0), s4 = h(q, 4.0), row = floor(q / grid.x);
    vec2 uv = (vec2(q - row * grid.x, row) + 0.5 + (vec2(s1, s2) - 0.5) * 0.5) / grid;
    float a = textureLod(pic, uv, 0.0).a;
    if (a < 0.3) return;
    vec2 end = box.xy + uv * box.zw;
    vec2 from = was.z > 1.0 ? was.xy + vec2(uv.x, 0.25 + 0.5 * uv.y) * was.zw : vec2(box.x + box.z * (0.5 + (s1 - 0.5) * 1.2), box.y - side * (8.0 + 30.0 * s2));
    float e = clamp((come - s3 * 0.45) / 0.55, 0.0, 1.0);
    e = e * e * (3.0 - 2.0 * e);
    float m = sin(e * 3.14159), an = s1 * 6.2832;
    vec2 pos = mix(from, end, e) + vec2(cos(an + time), sin(an * 1.7 + time * 1.3) * 0.5) * m * 26.0 * s2 + vec2(m * 14.0, 0.0);
    pos += vec2(cos(an), sin(an)) * loud * (1.0 - m) * e * s4 * s4 * s4 * 9.0;      // the voice shakes a few of them loose
    float lit = s4 > 0.93 || m > 0.5 && s4 > 0.6 ? 1.0 : 0.0;
    float alpha = min(1.0, a * 1.2) * smoothstep(0.0, 0.08, come) * mix(mix(0.35, 0.85, e), 0.55 + 0.45 * m, lit);
    float rd = grain * (lit > 0.5 ? 0.62 : 0.52);
    vColor = vec4(mix(ink.rgb, spark.rgb, lit), alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(pos + corner * (rd + 1.0), 0.0, 1.0);
}
