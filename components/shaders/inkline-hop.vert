#version 440
#extension GL_GOOGLE_include_directive : require
// inkline-hop.vert — a splash of ink that runs from one workspace to the next (modules/inkline/InklineHop.qml).
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 from;         // middle x, y, half width, half height
    vec4 to;
    vec4 inkA;
    vec4 textCol;
    float qt_Opacity;
    float cols;
    float t;           // 0 at the old one, 1 at the new one
    float outward;
    float grain;
};

out gl_PerVertex { vec4 gl_Position; };

float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5);
    float q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vColor = vec4(0.0); vDot = vec3(0.0);
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);
    if (t <= 0.0 || t >= 1.0) return;
    float s1 = h(q, 1.0), s2 = h(q, 2.0), s3 = h(q, 3.0), s4 = h(q, 4.0);
    float e = clamp(t * 1.5 - 0.5 * s4, 0.0, 1.0);
    e = e * e * (3.0 - 2.0 * e);
    vec2 r = vec2(s1, s2) * 2.0 - 1.0;
    vec2 a = from.xy + r * from.zw, b = to.xy + vec2(-r.x, r.y) * to.zw;
    vec2 pos = mix(a, b, e);
    float bow = sin(e * 3.14159);
    pos.y += outward * bow * (s3 - 0.35) * min(16.0, abs(b.x - a.x) * 0.3);
    float alpha = min(1.0, bow * 2.2);
    if (alpha < 0.012) return;
    float rd = grain * (0.8 + s3 * 0.5) * 0.5;
    vColor = vec4(mix(inkA.rgb, textCol.rgb, step(0.75, s2) * 0.6), alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(pos + corner * (rd + 1.0), 0.0, 1.0);
}
