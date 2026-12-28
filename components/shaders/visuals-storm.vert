#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-storm.vert — Grain storm of the visualiser screen (modules/visuals): notch-storm.vert's sheet of grains, for a whole
// screen: more and finer grains in several meshes. Drawn by notch-storm.frag. The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 1) out vec4 vDot;     // corner px, radius, how much of its cover it keeps (less: it adds light)

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float beat;
    float low;
    float loud;
    vec2 box;
    vec4 inkA;
    vec4 inkB;
    vec4 inkC;
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
    float cols;          // mesh columns
    float first;         // the first grain of this mesh
};

out gl_PerVertex { vec4 gl_Position; };

float band(int i) {
    vec4 v = i < 4 ? bandsA : i < 8 ? bandsB : bandsC;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}
float level(float x) {
    float f = clamp(abs(x), 0.0, 1.0) * 11.0;
    int i = int(min(floor(f), 10.0));
    return mix(band(i), band(i + 1), smoothstep(0.0, 1.0, f - float(i)));
}
float h1(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5), q = first + floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    float x = fract(q * 0.61803398875) * 2.0 - 1.0, z = h1(q, 1.0), r3 = h1(q, 2.0), r4 = h1(q, 3.0);
    float l = level(x * 0.96), ph = time * 0.55 + z * 2.4;
    float y = sin(x * 3.2 + ph) * (0.10 + 0.34 * l) + sin(x * 7.3 - ph * 1.7 + z * 3.0) * (0.03 + 0.18 * l) + sin(x * 17.0 + ph * 2.3 + z * 9.0) * 0.03 + (z - 0.5) * (0.30 + 0.6 * l);
    float blow = exp(-beat * 3.0) * beat * 6.0 * (0.3 + low), turn = r3 * 6.2832, fly = pow(r4, 2.2);
    x += cos(turn) * blow * fly * 0.22 + 0.008 * sin(time * 1.5 + r3 * 50.0);
    y += sin(turn) * blow * fly * 0.8 + (r4 - 0.5) * 0.05;
    y *= 1.0 - 0.4 * x * x;
    float near = 0.45 + 0.75 * z, spark = step(0.988, r4);
    float size = max(1.4, min(box.y, 1400.0) / 320.0 * near * (0.7 + 0.8 * l + 1.1 * spark)), rd = size * 0.5;
    vec3 c = mix(mix(inkA.rgb, inkB.rgb, smoothstep(0.1, 0.9, z)), inkC.rgb, smoothstep(0.4, 1.0, abs(x)));
    vColor = vec4(mix(c, vec3(1.0, 0.96, 0.92), 0.35 * l * l + 0.5 * spark), min((0.42 + 0.75 * l + 0.2 * exp(-beat * 4.0)) * near, 1.0) * qt_Opacity);
    vDot = vec4(corner * (rd + 1.0), rd, 0.2);
    vec2 at = (vec2(x * 1.04, -y * 0.95) * 0.5 + 0.5) * box;
    gl_Position = qt_Matrix * vec4(at + corner * (rd + 1.0), 0.0, 1.0);
}
