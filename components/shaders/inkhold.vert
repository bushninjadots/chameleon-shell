#version 440
#extension GL_GOOGLE_include_directive : require
// inkhold.vert — a picture that breaks into grains, streams across the screen and forms again (modules/inkfx/InkFlightItem.qml).
// The picture is cut into an even grid. Each grain keeps its own piece of it: at rest the pieces meet without a seam and are the
// picture itself; on the way they shrink to round dots. Every path is closed form in the grain's number and `q`.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vCell;    // the grain's centre in the picture, and the size of its quad there
layout(location = 1) out vec4 vLook;    // how much of a dot it is, opacity, ink, brightness
layout(location = 2) out vec4 vBox;     // the picture's size here, its corner radius
layout(location = 3) out vec2 vCorner;
#include "inkhold.glsl"

out gl_PerVertex { vec4 gl_Position; };

float h(float n, float s) { return fract(sin(mod(n, 4099.0) * 12.9898 + floor(n / 4099.0) * 37.719 + s * 78.233) * 43758.5453); }

#include "grain.glsl"

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5);
    float n = floor(col / 3.0) + first;
    vec2 corner = grainCorner(col, qt_MultiTexCoord0.y) - 0.5;
    vCell = vec4(0.0); vLook = vec4(0.0); vBox = vec4(1.0, 1.0, 0.0, 0.0); vCorner = corner;
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);
    if (n >= grid.x * grid.y) return;

    float row = floor(n / grid.x + 0.0001);
    vec2 uv = (vec2(n - row * grid.x, row) + 0.5) / grid;
    vec4 r = vec4(h(n, 1.0), h(n, 2.0), h(n, 3.0), h(n, 4.0));
    vec2 a = from.xy + uv * from.zw, b = to.xy + uv * to.zw, p;
    vec2 ca = from.zw / grid, cb = to.zw / grid;
    float sa = max(ca.x, ca.y), sb = max(cb.x, cb.y), e, ball, alpha;
    if (fall < 0.5) {
        // the side nearest the target leaves first, so it streams
        vec2 ac = from.xy + from.zw * 0.5, bc = to.xy + to.zw * 0.5, l = bc - ac;
        float far = length(from.zw) * 0.5;
        float wait = clamp((distance(a, bc) - length(l) + far) / (2.0 * far + 1.0), 0.0, 1.0) * 0.36 + r.y * 0.06;
        float t = clamp((q - wait) / 0.58, 0.0, 1.0);
        e = t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
        float w = sin(e * 3.14159);
        vec2 mid = mix(ac, bc, 0.5) + vec2(l.y, -l.x) * 0.16 + (r.xy - 0.5) * 80.0 + (a - ac) * 0.3;
        p = mix(mix(a, mid, e), mix(mid, b, e), e);
        p += w * (6.0 + 20.0 * r.z) * vec2(sin(a.y * 0.021 + e * 6.0 + r.y * 1.6), cos(a.x * 0.017 + e * 5.0 + r.x * 1.6));
        ball = smoothstep(0.0, 0.12, e) * (1.0 - smoothstep(0.88, 1.0, e));
        alpha = mix(mix(startA, 1.0, smoothstep(0.0, 0.35, e)), endA, smoothstep(0.7, 1.0, e));
    } else {
        float t = clamp((q - (1.0 - uv.y) * 0.38 - r.x * 0.12) / 0.5, 0.0, 1.0);
        e = 0.0;
        p = a + vec2((r.y - 0.5) * 40.0 * t + sin(r.z * 6.28 + t * 4.0) * 7.0 * t, t * t * (50.0 + r.z * 150.0));
        p.y = min(p.y, max(a.y, floorY - r.w * 5.0));
        ball = smoothstep(0.0, 0.18, t);
        alpha = 1.0 - smoothstep(0.5, 1.0, t);
    }
    if (alpha < 0.004) return;
    p += (r.xy - 0.5) * max(sa, sb) * 1.6 * ball;
    float size = mix(mix(sa, sb, e), (1.7 + r.w * 1.7) * clamp(sa / 4.0, 1.0, 1.5), ball) + (1.0 - ball);
    vec2 box = mix(from.zw, to.zw, e);
    vCell = vec4(uv, size / box);
    vLook = vec4(ball, alpha * qt_Opacity, max(fault * min(1.0, ball * 1.5), ball * step(0.86, r.w)), 0.9 + r.y * 0.16);
    vBox = vec4(box, mix(radFrom, radTo, e), 0.0);
    gl_Position = qt_Matrix * vec4(p + corner * size, 0.0, 1.0);
}
