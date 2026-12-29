#version 440
#extension GL_GOOGLE_include_directive : require
// frame-music-swell.vert — a ring instead of the whole screen: GridMesh(4 x 1) bent round the edge, its outer row on the
// screen's corners and its inner row on the empty middle's, so the card never fills that middle. The middle begins where the
// pixels leave off anyway (emptyFrom, the widgets that hang from the frame); drops and lightning cross it, and close it.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;

#include "frame-music-swell.glsl"

// how deep each edge (top, right, bottom, left) is taken by a widget
vec4 hung(vec4 b) {
    if (b.z <= 0.01) return vec4(0.0);
    return b.w < 0.5 ? vec4(b.z, 0.0, 0.0, 0.0) : b.w < 1.5 ? vec4(0.0, b.z, 0.0, 0.0) : b.w < 2.5 ? vec4(0.0, 0.0, b.z, 0.0) : vec4(0.0, 0.0, 0.0, b.z);
}

void main() {
    vec4 deep = max(max(max(hung(u.panel0), hung(u.panel1)), max(hung(u.panel2), hung(u.panel3))),
                    max(max(hung(u.panel4), hung(u.panel5)), max(hung(u.panel6), hung(u.panel7))));
    float reach = reachOf() + max(u.pull0.w, u.pull1.w) + u.crest.z;
    vec4 inset = max(vec4(emptyFrom(reach, deepestOf())), deep + reach) + 2.0;
    bool open_ = max(deepOf(u.drop0, u.drop1, u.drop2), deepOf(u.drop3, u.drop4, u.drop5)) <= 0.1
              && max(u.boltGlow.x, max(u.boltGlow.y, u.boltGlow.z)) <= 0.01;
    vec2 a = u.opening.xy + inset.wx, b = u.opening.zw - inset.yz, mid = u.resolution * 0.5;
    if (!open_ || a.x >= b.x || a.y >= b.y) { a = mid; b = mid; }

    float k = mod(floor(qt_MultiTexCoord0.x * 4.0 + 0.5), 4.0);          // clockwise from the top left corner
    vec2 corner = vec2(k > 0.5 && k < 2.5 ? 1.0 : 0.0, k > 1.5 ? 1.0 : 0.0);
    vec2 at = qt_MultiTexCoord0.y < 0.5 ? corner * u.resolution : mix(a, b, corner);
    qt_TexCoord0 = at / max(u.resolution, vec2(1.0));
    gl_Position = u.qt_Matrix * vec4(at, 0.0, 1.0);
}
