#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-skull-bone.vert — the Skull look: a drawing of a bone on a relief of it (modules/visuals/skull), turned in space.
// Red of the relief is how near a point is. Drawn by visuals-skull-bone.frag. The turn is Skull.js turned().
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 vTex;
layout(location = 1) out vec3 vFace;
layout(location = 2) out vec2 vUnit;
#include "visuals-skull.glsl"
layout(binding = 2) uniform sampler2D relief;
out gl_PerVertex { vec4 gl_Position; };

float near(vec2 t) { return textureLod(relief, t, 0.0).r; }
void main() {
    vec2 t = qt_MultiTexCoord0;
    vec3 c = cos(turn.xyz), s = sin(turn.xyz);
    mat3 m = mat3(c.z, s.z, 0.0, -s.z, c.z, 0.0, 0.0, 0.0, 1.0) * mat3(1.0, 0.0, 0.0, 0.0, c.x, s.x, 0.0, -s.x, c.x) * mat3(c.y, 0.0, -s.y, 0.0, 1.0, 0.0, s.y, 0.0, c.y);
    vec3 p = m * vec3(t * at.zw - pivot.xy, (near(t) - 0.42) * turn.w);
    const float e = 0.012;
    vec2 run = 2.0 * e * at.zw;
    vFace = m * normalize(vec3(-(near(t + vec2(e, 0.0)) - near(t - vec2(e, 0.0))) * turn.w / run.x, -(near(t + vec2(0.0, e)) - near(t - vec2(0.0, e))) * turn.w / run.y, 1.0));
    vTex = t;
    vec2 u = at.xy + p.xy * 1500.0 / (1500.0 - p.z);
    vUnit = u;
    gl_Position = qt_Matrix * vec4((u.x / sight.x + 0.5) * box.x, ((u.y - sight.z) / sight.y + 0.5) * box.y, 0.0, 1.0);
}
