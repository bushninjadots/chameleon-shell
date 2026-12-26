#version 440
#extension GL_GOOGLE_include_directive : require
// notch-storm.vert — the Grain storm visualiser of the activity pop-up (modules/activity/ActivityVisual.qml): grains flying
// as one sheet that rises with the sound, bass in the middle. A beat blows them apart and they find their way back.
// The mesh: grain.glsl.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 1) out vec4 vDot;     // corner px, radius, how much of its cover it keeps (less: it adds light)

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cols;          // mesh columns
    vec2 box;            // px
    vec4 mood;           // music 0..1, time, seconds since the last beat, 1: on a light surface
    vec4 inkA;
    vec4 inkB;
    vec4 inkC;
    vec4 core;           // the brightest grains
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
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
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5), q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) * 2.0 - 1.0;
    float x = fract(q * 0.61803398875) * 2.0 - 1.0, z = h1(q, 1.0), r3 = h1(q, 2.0), r4 = h1(q, 3.0);
    float l = level(x), bass = (band(0) + band(1) + band(2)) / 3.0, t = mood.y, s = mood.z, ph = t * 0.9 + z * 2.4;
    float y = sin(x * 3.2 + ph) * (0.10 + 0.42 * l) + sin(x * 7.3 - ph * 1.7 + z * 3.0) * (0.03 + 0.24 * l) + (z - 0.5) * (0.22 + 0.55 * l);
    float blow = exp(-s * 3.4) * s * 7.5 * (0.4 + bass), turn = r3 * 6.2832, fly = pow(r4, 2.2);
    x += cos(turn) * blow * fly * 0.26 + 0.012 * sin(t * 2.0 + r3 * 50.0);
    y += sin(turn) * blow * fly * 1.25 + (r4 - 0.5) * 0.05;
    y *= 1.0 - 0.55 * x * x;
    float near = 0.45 + 0.75 * z, spark = step(0.985, r4);
    float size = (0.55 + box.y / 82.0) * near * (0.7 + 0.75 * l + 0.8 * spark), rd = max(size, 0.9) * 0.5;
    float al = (0.22 + 0.42 * l + 0.2 * exp(-s * 5.0)) * near * 1.35 * min(1.0, size / 0.9) * mood.x
             * (1.0 - smoothstep(0.85, 1.0, abs(x))) * (1.0 - smoothstep(0.90, 1.0, abs(y)));
    vColor = vec4(0.0); vDot = vec4(0.0);
    if (al < 0.01) { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); return; }
    vec3 c = mix(mix(inkA.rgb, inkB.rgb, smoothstep(0.1, 0.9, z)), inkC.rgb, smoothstep(0.45, 1.0, abs(x)));
    vColor = vec4(mix(c, core.rgb, 0.30 * l * l + 0.5 * spark), min(al, 1.0) * qt_Opacity);
    vDot = vec4(corner * (rd + 1.0), rd, mood.w > 0.5 ? 1.0 : 0.35);
    vec2 at = (vec2(x, -y) * 0.98 * 0.5 + 0.5) * box;
    gl_Position = qt_Matrix * vec4(at + corner * (rd + 1.0), 0.0, 1.0);
}
