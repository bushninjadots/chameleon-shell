#version 440

// frame-music-swell.frag — the screen frame, swelling with the music. The frame's inner edge (corners, bar tabs, notches)
// is a distance field; the sound pushes that edge inward by a height that runs round the whole loop, and the frame's own
// fill and line are drawn at the pushed edge. Height 0 is exactly the resting frame, so there is only ever one line.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 opening;        // the frame's opening: x0, y0, x1, y1
    vec4 edges;          // top, right, bottom, left: swells (1) or stays still (0)
    vec4 geometry;       // depth px, span, position, taper
    vec4 corner;         // unused, chamfer, blend, joined
    vec4 material;       // thickness, detail, glow, materialIndex
    vec4 appearance;     // bodyOpacity, crestStrength, glowSpread, audioRange
    vec4 response;       // bassDrive, trebleDrive, transientStrength, beatGlow
    vec4 effects;        // effectIndex, effectStrength, colorModeIndex, shapeIndex
    vec4 motion;         // phase, idleMotion, colorSpeed, direction
    vec4 activity;       // energy, pulse, onset, presence (0 = resting frame)
    vec4 line;           // width, keyline width, keyline alpha, halo alpha
    vec4 frame;          // framed (0 = no frame: everything fades with presence), swell strength, unused, unused
    vec4 hold;           // spans kept still under an open panel: top x0, x1, bottom x0, x1
    vec4 holdAmount;     // top, bottom, corner radius at the top, at the bottom (a tab near a corner leaves it less room)
    vec4 barTop;         // a floating bar the frame flows round while it plays (same layout as a bay)
    vec4 barBottom;
    vec4 lineColor;
    vec4 inkColor;       // keyline
    vec4 plateColor;     // the frame's fill, top and bottom of the screen
    vec4 plateColorEnd;
    vec4 top0;           // bays: centre along the edge, half width at the floor, depth, slope run per px of depth
    vec4 top1;
    vec4 top2;
    vec4 top3;
    vec4 top4;
    vec4 top5;
    vec4 bottom0;
    vec4 bottom1;
    vec4 bottom2;
    vec4 bottom3;
    vec4 bottom4;
    vec4 bottom5;
    vec4 left0;
    vec4 left1;
    vec4 right0;
    vec4 right1;
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
    vec4 peaksA;
    vec4 peaksB;
    vec4 peaksC;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
} u;

const float TAU = 6.28318530718;
const float FAR = 1.0e6;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float pick(vec4 a, vec4 b, vec4 c, int i) {
    i = i - (i / 12) * 12;
    vec4 v = i < 4 ? a : i < 8 ? b : c;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}

// twelve sectors read as one smooth closed curve
float spectrum(vec4 a, vec4 b, vec4 c, float at) {
    float p = fract(at) * 12.0;
    int i = int(floor(p));
    float f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return clamp(mix(pick(a, b, c, i), pick(a, b, c, i + 1), f), 0.0, 1.0);
}

// signed distance to a trapezoid hanging from an edge ("out" = distance from that edge); far away when unused
float bay(vec4 b, float at, float outward) {
    if (b.z <= 0.01) return FAR;
    float dx = (abs(at - b.x) - b.y - max(b.z - outward, 0.0) * b.w) / sqrt(1.0 + b.w * b.w);
    float dy = outward - b.z;
    return length(max(vec2(dx, dy), vec2(0.0))) + min(max(dx, dy), 0.0);
}

// min of two distances with the crease between them filled over k px
float soft(float a, float b, float k) {
    if (k <= 0.01) return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

// cut or round corner nearest the point. Geometry.filleted rounds with sqrt x + sqrt y = sqrt r, not with a circle.
float cornerEdge(vec2 near, float r) {
    if (u.corner.y > 0.0) return (near.x + near.y - u.corner.y) * 0.70710678;
    if (r <= 0.0 || near.x >= r || near.y >= r) return FAR;
    vec2 n = max(near, vec2(0.01));
    return (sqrt(n.x) + sqrt(n.y) - sqrt(r)) * 2.0 * sqrt(n.x * n.y / (n.x + n.y));
}

vec3 palette(float t) {
    t = fract(t) * 3.0;
    float f = smoothstep(0.0, 1.0, fract(t));
    if (t < 1.0) return mix(u.primaryColor.rgb, u.secondaryColor.rgb, f);
    if (t < 2.0) return mix(u.secondaryColor.rgb, u.tertiaryColor.rgb, f);
    return mix(u.tertiaryColor.rgb, u.primaryColor.rgb, f);
}

// how much of the swell an edge shows at "at" px along it: whole loop, or only a span of it, always easing to nothing
float envelope(float at, float len, float joinStart, float joinEnd) {
    float run = len * clamp(u.geometry.y, 0.05, 1.0);
    float start = clamp(len * u.geometry.z - run * 0.5, 0.0, len - run);
    float ease = max(min(run * 0.25, 90.0), run * u.geometry.w);
    float a = joinStart > 0.5 ? 1.0 : smoothstep(0.0, ease, at - start);
    float b = joinEnd > 0.5 ? 1.0 : smoothstep(0.0, ease, start + run - at);
    return a * b;
}

float held(float x, float x0, float x1, float amount) {
    return amount * smoothstep(x0 - 64.0, x0 - 4.0, x) * (1.0 - smoothstep(x1 + 4.0, x1 + 64.0, x));
}

// source-over, premultiplied
vec4 over(vec4 below, vec3 color, float alpha) {
    alpha = clamp(alpha, 0.0, 1.0);
    return vec4(color * alpha, alpha) + below * (1.0 - alpha);
}

void main() {
    vec2 size = max(u.opening.zw - u.opening.xy, vec2(1.0));
    vec2 p = qt_TexCoord0 * u.resolution - u.opening.xy;
    vec2 q = size - p;
    float presence = clamp(u.activity.w, 0.0, 1.0);
    float depth = u.geometry.x;

    // ── the frame's edge ────────────────────────────────────────────────────────────────────────
    float fill = u.corner.z * depth * 0.22 * presence;          // how far valleys between tabs fill up
    float kt = fill * u.edges.x, kb = fill * u.edges.z;
    float top = p.y, bottom = q.y, left = p.x, right = q.x;
    vec4 barT = u.barTop, barB = u.barBottom;
    float lift = mix(1.0, smoothstep(0.0, 0.7, presence), u.frame.x);
    barT.z *= lift;
    barB.z *= lift;
    top = soft(top, bay(barT, p.x, p.y), kt);
    bottom = soft(bottom, bay(barB, p.x, q.y), kb);
    top = soft(top, bay(u.top0, p.x, p.y), kt);
    top = soft(top, bay(u.top1, p.x, p.y), kt);
    top = soft(top, bay(u.top2, p.x, p.y), kt);
    top = soft(top, bay(u.top3, p.x, p.y), kt);
    top = soft(top, bay(u.top4, p.x, p.y), kt);
    top = soft(top, bay(u.top5, p.x, p.y), kt);
    bottom = soft(bottom, bay(u.bottom0, p.x, q.y), kb);
    bottom = soft(bottom, bay(u.bottom1, p.x, q.y), kb);
    bottom = soft(bottom, bay(u.bottom2, p.x, q.y), kb);
    bottom = soft(bottom, bay(u.bottom3, p.x, q.y), kb);
    bottom = soft(bottom, bay(u.bottom4, p.x, q.y), kb);
    bottom = soft(bottom, bay(u.bottom5, p.x, q.y), kb);
    left = min(left, min(bay(u.left0, p.y, p.x), bay(u.left1, p.y, p.x)));
    right = min(right, min(bay(u.right0, p.y, q.x), bay(u.right1, p.y, q.x)));

    float corner = cornerEdge(min(p, q), p.y < q.y ? u.holdAmount.z : u.holdAmount.w);
    float edge = min(min(min(top, bottom), min(left, right)), corner);
    float root = edge;                                            // the resting edge itself, before any rounding
    float spread = mix(5.0, 26.0, u.appearance.z);
    float reachMax = depth * 0.74 + 12.0 + spread * (u.effects.x >= 3.5 && u.effects.x < 4.5 ? 9.0 : 5.0);   // the glow's tail
    if (edge > reachMax || edge < -10.0) { fragColor = vec4(0.0); return; }

    // ── where on the loop: clockwise from the top left corner. Across a corner's diagonal both edges give one value ──
    float loop = 2.0 * (size.x + size.y);
    // (the correction is whole within reach of a corner and fades out along the edge between them)
    float zone = min(depth * 0.74 + 90.0, min(size.x, size.y) * 0.4);
    float y = mix(top, size.y - bottom, clamp((p.y - zone) / max(size.y - 2.0 * zone, 1.0), 0.0, 1.0));
    float nx = min(left, right), ny = min(top, bottom);
    float at, len, env, start;
    bool joined = u.corner.w > 0.5 && u.geometry.y > 0.995;
    if (ny <= nx) {
        bool isTop = top <= bottom;
        float x = p.x + ny * clamp((2.0 * p.x - size.x) / (size.x - 2.0 * zone), -1.0, 1.0);
        len = size.x;
        at = isTop ? x : len - x;
        start = isTop ? 0.0 : size.x + size.y;
        float sideL = joined ? u.edges.w : 0.0, sideR = joined ? u.edges.y : 0.0;
        env = (isTop ? u.edges.x : u.edges.z) * envelope(at, len, isTop ? sideL : sideR, isTop ? sideR : sideL);
        env *= 1.0 - (isTop ? held(p.x, u.hold.x, u.hold.y, u.holdAmount.x) : held(p.x, u.hold.z, u.hold.w, u.holdAmount.y));
    } else {
        bool isRight = right <= left;
        float v = y + nx * clamp((2.0 * p.y - size.y) / (size.y - 2.0 * zone), -1.0, 1.0);
        len = size.y;
        at = isRight ? v : len - v;
        start = isRight ? size.x : 2.0 * size.x + size.y;
        float sideT = joined ? u.edges.x : 0.0, sideB = joined ? u.edges.z : 0.0;
        env = (isRight ? u.edges.y : u.edges.w) * envelope(at, len, isRight ? sideT : sideB, isRight ? sideB : sideT);
    }
    float local = u.corner.w > 0.5 ? (start + at) / loop : clamp(at / len, 0.0, 1.0);

    // ── how far the sound pushes it ─────────────────────────────────────────────────────────────
    float t = u.motion.x * TAU;
    float flow = local - u.motion.x * u.motion.w;                // the spectrum travels round the frame
    float theta = local * TAU;
    float live = spectrum(u.bandsA, u.bandsB, u.bandsC, flow);
    float peak = spectrum(u.peaksA, u.peaksB, u.peaksC, flow);
    float level = pow(mix(live, peak, 0.15), 0.8);
    float jump = max(0.0, peak - live) + u.activity.z * live;
    float bass = max(u.bandsA.x, u.bandsA.y) * u.response.x;
    float treble = (u.bandsC.x + u.bandsC.y + u.bandsC.z + u.bandsC.w) * 0.25 * u.response.y;
    float detail = u.material.y;
    vec2 ring = vec2(cos(theta), sin(theta)), drift = vec2(cos(t), sin(t));
    float grain = noise(ring * (2.0 + detail * 7.0) + drift * 0.8 + 11.0) * 0.65
                + noise(ring * (5.0 + detail * 15.0) - drift * 0.5 + 37.0) * 0.35 - 0.5;

    float wave;
    if (u.effects.w < 0.5) wave = grain * 1.5;                                                   // flow
    else if (u.effects.w < 1.5) wave = 0.6 * sin(theta * 5.0 - 2.0 * t) + 0.4 * sin(theta * 3.0 + t) + grain * 0.4;   // ribbon
    else if (u.effects.w < 2.5) wave = 2.0 * sqrt(abs(sin(theta * 14.0 - t))) - 1.2 + grain * 0.3;                   // cells
    else wave = sin(theta * 34.0 + 2.0 * t) * sin(theta * 13.0 - t) * (0.7 + treble) + grain * 0.6;                  // filament

    float gain = mix(0.4, 1.1, u.appearance.w);
    float push = 0.04 + u.material.x * 0.20
               + level * 0.44 * gain
               + wave * (0.016 + detail * 0.02 + u.motion.y * 0.05 + level * 0.09)
               + u.activity.y * (0.025 + 0.05 * bass)
               + (jump * 0.07 + u.activity.z * 0.03) * u.response.z;
    float height = depth * presence * env * clamp(push, 0.0, 0.74);

    // rounded where two swollen edges meet, by as much as they are swollen
    float round = 2.0 * u.corner.z * height;
    edge = min(soft(nx, ny, round), corner);
    if (corner < FAR) edge = soft(soft(nx, ny, round), corner, round * 0.6);
    float over_ = edge - height;                                  // < 0 inside the swollen frame
    float slope = clamp(length(vec2(dFdx(over_), dFdy(over_))), 0.75, 2.2);
    float s = over_ / slope;

    // ── paint: the frame's fill, light inside it, glow off it, its line on top ──────────────────
    float show = mix(presence, 1.0, u.frame.x);
    float inside = clamp(0.5 - s, 0.0, 1.0) * clamp(root + 0.5, 0.0, 1.0);
    float rel = height > 0.5 ? clamp(root / height, 0.0, 1.0) : 1.0;
    float lit = presence * env * u.frame.y * smoothstep(0.5, 4.0, height);
    float eff = u.effects.y, kind = u.effects.x;

    float hue = flow + grain * 0.06 + sin(t) * u.motion.z * 0.16;
    if (u.effects.z > 0.5 && u.effects.z < 1.5) hue = local + level * 0.08;                       // spectrum
    else if (u.effects.z >= 1.5 && u.effects.z < 2.5) hue = local + u.activity.y * 0.24 + u.activity.z * 0.18;   // pulse
    else if (u.effects.z >= 2.5) hue = local * 0.16;                                              // static

    vec4 plate = mix(u.plateColor, u.plateColorEnd, clamp(qt_TexCoord0.y, 0.0, 1.0));
    vec4 c = over(vec4(0.0), plate.rgb, plate.a * inside * show);

    // light: gathers at the moving edge and is gone where the resting frame begins, so no seam shows between the two
    float body = rel * rel;
    float light = u.appearance.x * body * (0.30 + level * 0.62 + u.activity.y * u.response.w * 0.20);
    if (u.material.w < 0.5) {                                                                     // silk
        float sheen = exp(-pow((rel - 0.62 - 0.12 * sin(theta * 2.0 + t)) / 0.17, 2.0));
        light += u.appearance.x * sheen * (0.08 + level * 0.18);
        hue += sheen * 0.07;
    } else if (u.material.w < 1.5) {                                                              // aurora
        float curtain = pow(0.5 + 0.5 * sin(theta * 22.0 + grain * 7.0 + t), 4.0);
        light = light * 0.55 + u.appearance.x * curtain * rel * (0.18 + level * 0.5);
        hue += rel * 0.18;
    } else if (u.material.w < 2.5) {                                                              // contour: line only
        light *= 0.08;
    } else {                                                                                      // liquid
        float gloss = smoothstep(0.55, 0.95, rel) * (0.5 + 0.5 * sin(theta * 9.0 - t + grain * 5.0));
        light = light * 1.15 + u.appearance.x * gloss * 0.22;
    }
    // the glow rounds a corner widely: measured from the plain distance it showed a crease along the diagonal
    float off = max(min(s, soft(nx, ny, round + spread * 1.5) - height), 0.0);
    float halo = u.material.z * exp(-off / spread) * (1.0 - clamp(0.5 - s, 0.0, 1.0))
               * (0.07 + level * 0.20 + u.activity.y * u.response.w * 0.14);
    float spark = 0.0;
    if (kind > 0.5 && kind < 1.5) spark = eff * pow(0.5 + 0.5 * sin(theta * 60.0 - 3.0 * t + grain * 9.0), 10.0) * (0.3 + treble);
    else if (kind >= 1.5 && kind < 2.5) halo += eff * exp(-pow((s - 9.0 - u.activity.y * 7.0) / 1.6, 2.0)) * (0.12 + level * 0.30);
    else if (kind >= 2.5 && kind < 3.5) hue += eff * 0.22 * sin(theta * 8.0 - t + rel * 3.0);
    else if (kind >= 3.5 && kind < 4.5) halo += eff * u.material.z * exp(-off / (spread * 2.2)) * (0.04 + 0.22 * u.activity.y) * step(0.0, s);
    else if (kind >= 4.5 && kind < 5.5) light += eff * pow(0.5 + 0.5 * sin(rel * 17.0 + theta * 20.0 - t + grain * 8.0), 6.0) * (0.10 + level * 0.34);
    else if (kind >= 5.5) halo += eff * exp(-pow((s - 3.0 - jump * depth * 0.30) / 4.0, 2.0)) * (0.05 + jump * 0.6);

    vec3 glowInk = palette(hue);
    c = over(c, glowInk, light * inside * lit);
    c = over(c, glowInk, halo * lit);

    // the frame's line, half its width into the frame like the resting one; it takes the music's colour as it lifts
    float mid = abs(s + u.line.x * 0.5);
    float wake = clamp(lit * u.appearance.y * (0.35 + level * 0.75 + u.activity.y * 0.2) + spark * lit, 0.0, 1.0);
    vec4 ink = mix(u.lineColor, vec4(glowInk, max(u.lineColor.a, 0.92)), wake * step(0.001, u.lineColor.a));
    if (u.line.w > 0.0) c = over(c, u.lineColor.rgb, u.line.w * clamp((u.line.x + 3.0) * 0.5 + 0.5 - mid, 0.0, 1.0) * show);
    if (u.line.y > 0.0) c = over(c, u.inkColor.rgb, u.line.z * ink.a * clamp(u.line.y * 0.5 + 0.5 - mid, 0.0, 1.0) * show);
    c = over(c, ink.rgb, ink.a * clamp(u.line.x * 0.5 + 0.5 - mid, 0.0, 1.0) * show);

    fragColor = c * u.qt_Opacity;
}
