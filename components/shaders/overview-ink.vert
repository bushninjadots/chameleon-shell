#version 440
#extension GL_GOOGLE_include_directive : require
// overview-ink.vert — the workspace overview's ink marks in one draw (modules/overview/canvas/OverviewInkMarks): curves
// (tendrils, spine, drag tethers), the grains' motion streaks and the grains. OverviewInkEngine moves them on the CPU;
// OverviewInkMarks.js packs where they are into a 128 x 24 texture, 4 texels a slot, 32 slots a row:
//   slots 0..127, two per curve:  p0.x a | p0.y width | c1.x r | c1.y g | c2.x b | c2.y | p3.x | p3.y
//   slots 128..767, one per dot:  x radius | y alpha | r g b | streak dx, dy
// Positions are 16 bits, in eighths of a pixel from -512.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;     // rgb + straight alpha
layout(location = 1) out vec3 vShape;     // a dot: px from its centre, radius; a line: 0, px across, -half its width

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float px;          // one device pixel
};
layout(binding = 1) uniform sampler2D pdata;

out gl_PerVertex { vec4 gl_Position; };

const float SEG = 32.0;          // segments a curve
const float CURVES = 64.0;
const float DOTS = 640.0;
const float Q_STREAK = 2048.0;   // CURVES * SEG
const float Q_DOT = 2688.0;      // + DOTS
const float QUADS = 3328.0;      // + DOTS

#include "grain.glsl"

vec3 tx(float slot, float k) {
    vec2 at = vec2(mod(slot, 32.0) * 4.0 + k + 0.5, floor(slot / 32.0) + 0.5);
    return floor(textureLod(pdata, at / vec2(128.0, 24.0), 0.0).rgb * 255.0 + 0.5);
}
float pos(vec3 c) { return (c.r * 256.0 + c.g) / 8.0 - 512.0; }

void main() {
    float col = grainColumn(qt_MultiTexCoord0.x, QUADS), q = floor(col / 3.0);
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y), at = vec2(-100.0);
    vColor = vec4(0.0);
    vShape = vec3(0.0);
    if (q < Q_STREAK) {
        float slot = floor(q / SEG) * 2.0;
        vec3 a = tx(slot, 0.0);
        if (a.b > 0.5) {
            vec3 b = tx(slot, 1.0), c = tx(slot, 2.0), d = tx(slot, 3.0), e = tx(slot, 4.0);
            vec2 p0 = vec2(pos(a), pos(b)), p1 = vec2(pos(c), pos(d));
            vec2 p2 = vec2(pos(e), pos(tx(slot, 5.0))), p3 = vec2(pos(tx(slot, 6.0)), pos(tx(slot, 7.0)));
            float u = (mod(q, SEG) + corner.x) / SEG, m = 1.0 - u;
            vec2 p = m * m * m * p0 + 3.0 * m * m * u * p1 + 3.0 * m * u * u * p2 + u * u * u * p3;
            vec2 t = m * m * (p1 - p0) + 2.0 * m * u * (p2 - p1) + u * u * (p3 - p2);
            float tl = length(t);
            t = tl > 0.001 ? t / tl : vec2(1.0, 0.0);
            float w = b.b / 32.0, side = (corner.y - 0.5) * (w + 2.0 * px);
            at = p + vec2(-t.y, t.x) * side;
            vColor = vec4(vec3(c.b, d.b, e.b), a.b) / 255.0;
            vShape = vec3(0.0, side, -w * 0.5);
        }
    } else {
        bool streak = q < Q_DOT;
        float slot = 128.0 + q - (streak ? Q_STREAK : Q_DOT);
        vec3 b = tx(slot, 1.0);
        if (b.b > 0.5) {
            vec3 a = tx(slot, 0.0);
            vec2 p = vec2(pos(a), pos(b));
            float r = a.b / 32.0;
            if (streak) {                                  // from where it was a tick ago to where it is
                vec2 d = (tx(slot, 3.0).rg - 128.0) / 7.0;
                float dl = length(d);
                if (dl > 0.1) {
                    float w = max(0.75, floor(r * 1.4 + 0.5) * 0.5), side = (corner.y - 0.5) * (w + 2.0 * px);
                    at = p - d * (1.0 - corner.x) + vec2(-d.y, d.x) / dl * side;
                    vColor.a = b.b / 255.0;
                    vShape = vec3(0.0, side, -w * 0.5);
                }
            } else {
                vShape = vec3((corner * 2.0 - 1.0) * (r + px), r);
                at = p + vShape.xy;
                vColor.a = b.b / 255.0;
            }
            vColor.rgb = tx(slot, 2.0) / 255.0;
        }
    }
    gl_Position = qt_Matrix * vec4(at, 0.0, 1.0);
}
