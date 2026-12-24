#version 440
#extension GL_GOOGLE_include_directive : require
// sleeper-grains.vert — the Sleeper's grains (lock/SleeperFigure.qml): a drift of ash that gathers into a figure and dissolves again.
// GridMesh (2n-1 x 1): quad q owns columns 2q and 2q+1; inkwell-dot.frag drops the connector between two quads.
// `figure` holds two pixels per grain (tools/sleeper-install.sh): place x and y in 12 bits each, then kind and light, curl, depth.
// `field` says how far the pointer has loosened the grains around each spot.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 1) out float vCol;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 at;           // centre x, y, width, height of the figure, item px
    vec4 grid;         // the box `field` covers: x, y, w, h
    vec4 hole;         // x, y, r: a round thing that lies in front of him (the music player); no grain is drawn on it
    vec2 res;          // the item
    vec2 texels;       // the figure file, px
    float qt_Opacity;
    float block;       // which 16000 grains
    float bed;         // height of the ash along the bottom edge
    float time;
    float light;       // how bright the figure is
    float form;        // 0 ash .. 1 whole
    float grain;       // px
    float shed;        // 1: grains keep leaving him while he is whole
    float yaw;
    float pitch;
    float jaw;         // 0 shut .. 1 open
    float curl;        // how much the horns stir
    vec4 skin;         // the wallpaper's colours at full light: his body; w: 0 pale as ash .. 1 in these colours
    vec4 shade;        // the dim parts of him, and most of the ash
    vec4 glint;        // the tips of the horns, and the sparks
};
layout(binding = 1) uniform sampler2D figure;
layout(binding = 2) uniform sampler2D field;
#include "sleeper.glsl"

const float COLS = 32000.0;
vec3 pixel(float i) { float y = floor(i / texels.x); return floor(texture(figure, (vec2(i - y * texels.x, y) + 0.5) / texels).rgb * 255.0 + 0.5); }

// where a grain sits on the figure, in figure heights from its centre
vec2 pose(vec2 g, float bend, float depth, bool part) {
    vec2 d = (g - 0.5) * vec2(at.z / at.w, 1.0);
    float side = sign(g.x - 0.5), fx = abs(d.x - 0.0074), fy = d.y;
    if (part) { d.y += jaw * 0.100; d.x = 0.0074 + (d.x - 0.0074) * (1.0 - 0.05 * jaw); }
    else {
        d.y += jaw * 0.100 * smoothstep(0.10, 0.235, fy) * smoothstep(0.070, 0.117, fx) * (1.0 - smoothstep(0.20, 0.255, fx));
        d += curl * bend * vec2(sin(time * 0.85 + bend * 7.0 + side), cos(time * 0.7 + bend * 6.0 - side)) * 0.030;
    }
    float z = depth - 0.42;
    d += vec2(yaw * 0.24, pitch * 0.13) * z;
    return d * (1.0 + 0.007 * curl * sin(time * 1.5));
}

void main() {
    float col = floor(qt_MultiTexCoord0.x * (COLS - 1.0) + 0.5), i = floor(col / 2.0);
    vCol = col; vDot = vec3(0.0, 0.0, 9.0); vColor = vec4(0.0);
    gl_Position = vec4(-2.0, -2.0, 0.0, 1.0);
    float q = (block * COLS + i * 2.0);
    if (q + 1.0 >= texels.x * texels.y) return;
    vec3 A = pixel(q), B = pixel(q + 1.0);
    if (B.r > 254.0) return;                                       // an empty place at the end of the file

    // kind: 0 dark, 1 dark jaw, then light in 84 steps for the body, the jaw and the teeth
    bool dark = B.r < 2.0, teeth = B.r >= 170.0, part = B.r == 1.0 || (B.r >= 86.0 && !teeth);
    float lu = dark ? 0.0 : (B.r - (teeth ? 170.0 : part ? 86.0 : 2.0)) / 83.0, dk = dark ? 1.0 : 0.0;
    vec2 g = vec2(A.r * 16.0 + floor(A.b / 16.0), A.g * 16.0 + mod(A.b, 16.0)) / 4095.0;
    vec3 rr = rnd3(i, block);
    float r = rr.x, r2 = rr.y, r3 = rr.z, up = 1.0 - g.y;

    vec2 F = at.xy + pose(g, B.g / 255.0, B.b / 255.0, part) * at.w;
    float X = fract(g.x * 3.17 + r3) * (res.x + 40.0) - 20.0;
    float hill = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(X * 0.0071 + 1.3 + sin(X * 0.0043) * 2.0), 2.0) + 0.18 * sin(X * 0.031);
    vec2 D = vec2(X, res.y + 2.0 - pow(r2, 2.6) * bed * hill - 3.0 * r);

    float e = clamp((form - 0.62 * (0.62 * up + 0.38 * r)) / 0.38, 0.0, 1.0);
    e = e * e * (3.0 - 2.0 * e);
    // the pointer's touch: the same way back to ash, but only part of it, so the grains hang in the air
    vec2 fu = (F - grid.xy) / max(grid.zw, vec2(1.0));
    vec4 fl = texture(field, fu);
    float near = step(0.0, fu.x) * step(fu.x, 1.0) * step(0.0, fu.y) * step(fu.y, 1.0);
    float ts = clamp((near * (fl.r + fl.g / 255.0) - 0.42 * r) / 0.58, 0.0, 1.0);
    ts = ts * ts * (3.0 - 2.0 * ts);
    e *= 1.0 - ts * (0.34 + 0.50 * r2);
    D.x = mix(D.x, F.x + (X / res.x - 0.5) * at.w * 1.5, ts);

    float b = sin(e * 3.14159), s = time * 1.7 + r * 5.0 + e * 6.0;
    vec2 p = mix(D, F, vec2(e, 1.0 - pow(1.0 - e, 1.7)));
    vec2 w = wave(p * 0.42 + r * 7.0, time * 0.9), w2 = wave(p * 1.3 + r * 40.0, time * 1.3);
    p += b * at.w * (w * 0.20 + w2 * 0.04 + vec2(cos(s), 0.45 * sin(s)) * 0.14);
    // once whole he keeps coming apart: grains let go, trail off and return
    float sh = step(0.74, r3) * e * shed * (1.0 - dk), cy = fract(time * (0.10 + 0.10 * r2) + r * 13.0), di = cy * cy;
    p += sh * di * at.w * (0.36 * wave(F * 0.55, time * 0.8) + vec2(0.06 * sin(time * 0.4), -0.20)) + e * w2 * (0.05 + 0.20 * shed);

    // his colours: dim parts, body, near white where the light falls, and the horns run into the third colour
    vec3 pale = vec3(0.93, 0.98, 1.0), hue = mix(shade.rgb, skin.rgb, smoothstep(0.08, 0.48, lu));
    hue = mix(hue, glint.rgb, 0.75 * smoothstep(0.15, 0.85, B.g / 255.0));
    hue = mix(hue, vec3(1.0), teeth ? 0.75 : 0.50 * smoothstep(0.55, 1.0, lu));
    float pick = fract(r * 17.0);
    vec3 dust = mix(vec3(0.95, 0.98, 1.0), pick < 0.55 ? shade.rgb : pick < 0.88 ? skin.rgb : glint.rgb, skin.w);
    vec3 spark = mix(vec3(0.92, 0.97, 1.0), glint.rgb, skin.w);

    vec3 ash = dust * mix(0.18, 0.24, skin.w) * (0.25 + 1.5 * pow(r2, 2.6) * r3) * (0.6 + 0.8 * hill) * (1.0 - 0.8 * dk);
    vec3 on = mix(pale, hue, skin.w) * pow(lu, 1.5) * 1.05 * light * (0.90 + 0.2 * r2);
    vec3 c = mix(ash, on, min(1.0, max(e * e, ts * b * 1.1)));
    c *= 1.0 - 0.40 * b * (1.0 - ts);
    c += dust * 0.11 * ts * b * (1.0 - dk) * (0.4 + 1.2 * r3) + spark * 0.57 * b * step(0.975, r3) * 0.6;
    float a = mix(0.80, mix(0.90, 0.34, dk), e) * (1.0 - sh * di * 0.85);
    if (teeth) a *= mix(1.0, smoothstep(0.0, 0.012, 0.236 + jaw * 0.100 - (g.y - 0.5)), e);     // seen only where the jaw has dropped away

    if (distance(p, hole.xy) < hole.z) return;

    float size = grain * (0.8 + 0.45 * fract(r * 31.0)) * mix(1.0, mix(1.0, 3.4, e), dk);
    vec2 corner = vec2(mod(col, 2.0), qt_MultiTexCoord0.y) - 0.5;
    if (size > 2.0) vDot = vec3(corner * (size + 1.0), size * 0.5);
    vColor = vec4(min(c, 1.0) * (1.0 - sh * cy * 0.35), a * qt_Opacity);
    gl_Position = qt_Matrix * vec4(p + corner * (size > 2.0 ? size + 1.0 : size), 0.0, 1.0);
}
