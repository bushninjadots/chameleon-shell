#version 440
#extension GL_GOOGLE_include_directive : require
// inkline-pour.vert — ink that leaves the bar's line and makes a picture or words (modules/inkline/InklinePour.qml), and goes
// back. An even grid of grains over the target box, each coloured by the texture under it; where the texture is clear there is no
// grain. `pour` 0 = all in the line, 1 = all in place. A grain runs along the line first and then through the mouth, both
// in closed form, so a change of mind half-way turns round from where the ink is.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 box;          // the target: x, y, width, height
    vec4 mouth;        // where it comes from: x, the line's y, spread, +1/-1 away from the bar
    vec4 lineCol;
    vec4 clip;         // no ink outside left .. right, nor past z (the panel's far edge) while the panel grows
    vec2 grid;         // grains across and down
    vec2 ptr;          // the pointer, px
    float qt_Opacity;
    float cols;
    float pour;
    float run;         // 1: starts at the mouth's x; 0: straight above its place
    float ptrK;
    float grain;
    float light;       // 1: a light theme
    float gather;      // how far the way down leans towards the middle of the target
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
    if (q >= grid.x * grid.y || pour < 0.0005) return;

    float s1 = h(q, 1.0), s2 = h(q, 2.0), s3 = h(q, 3.0);
    float row = floor(q / grid.x);
    vec2 uv = (vec2(q - row * grid.x, row) + 0.5 + (vec2(s1, s2) - 0.5) * 0.45) / grid;
    vec4 t = textureLod(pic, uv, 0.0);
    if (t.a < 0.3) return;
    vec3 c = t.rgb / t.a * (light > 0.5 ? 1.0 : 0.88 + s1 * 0.22);

    vec2 end = box.xy + uv * box.zw;
    vec2 mid = vec2(mix(end.x, box.x + box.z * 0.5, gather), mouth.y);
    vec2 start = vec2(mix(mid.x, mouth.x + (s1 - 0.5) * mouth.z, run), mouth.y + (s3 - 0.5) * 2.0);
    float l1 = abs(start.x - mid.x), l2 = length(end - mid), k = l1 / max(1.0, l1 + l2);
    // the near rows settle last, so the ink fills from the far side like a vessel
    float ord = 0.62 * s2 + 0.38 * (mouth.w > 0.0 ? 1.0 - uv.y : uv.y);
    float e = clamp(pour * 1.7 - 0.7 * ord, 0.0, 1.0);
    if (e <= 0.0) return;
    e = e * e * e * (e * (e * 6.0 - 15.0) + 10.0);
    vec2 pos;
    if (e < k) pos = mix(start, mid, e / k);
    else {
        float v = (e - k) / max(0.0001, 1.0 - k);
        pos = vec2(mix(mid.x, end.x, v * (0.35 + 0.65 * v)), mix(mid.y, end.y, v));
        pos += (vec2(s3, s1) - 0.5) * vec2(20.0, 8.0) * sin(v * 3.14159) * min(1.0, l2 / 70.0);
    }
    if (ptrK > 0.003 && e > 0.98) {
        vec2 d = pos - ptr; float dd = dot(d, d);
        if (dd < 1000.0) { float f = 1.0 - dd / 1000.0; pos += normalize(d + 1e-3) * 13.0 * f * f * ptrK * (0.7 + 0.6 * s3); }
    }
    float alpha = smoothstep(0.0, 0.06, e) * min(1.0, t.a * 1.2);
    if (mouth.w * (pos.y - clip.z) > 0.0 || pos.x < clip.x || pos.x > clip.y) alpha = 0.0;
    if (alpha < 0.012) return;
    c = mix(lineCol.rgb, c, smoothstep(0.3, 0.9, e));
    float rd = grain * (0.94 + s3 * 0.2) * 0.5;
    vColor = vec4(clamp(c, 0.0, 1.0), alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(pos + corner * (rd + 1.0), 0.0, 1.0);
}
