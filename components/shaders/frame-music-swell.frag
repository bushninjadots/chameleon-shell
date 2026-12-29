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
    vec4 corner;         // how far down an open panel at the top reaches, chamfer, blend, joined
    vec4 material;       // thickness, detail, glow, materialIndex
    vec4 appearance;     // bodyOpacity, crestStrength, glowSpread, audioRange
    vec4 response;       // bassDrive, trebleDrive, transientStrength, beatGlow
    vec4 effects;        // effectIndex, effectStrength, colorModeIndex, shapeIndex
    vec4 motion;         // phase, idleMotion, colorSpeed, direction
    vec4 activity;       // energy, pulse, onset, presence (0 = resting frame)
    vec4 line;           // width, keyline width, keyline alpha, halo alpha
    vec4 frame;          // how far a resting line takes the music's colours, swell strength, the swell's height at an open panel's mouth px, reach of a panel at the bottom
    vec4 hold;           // spans an open panel grows out of: top x0, x1, bottom x0, x1
    vec4 holdAmount;     // top, bottom, corner radius at the top, at the bottom (a tab near a corner leaves it less room)
    vec4 cover;          // where an open panel starts, px off the opening: top, bottom (it hangs from a bay's floor); room beside a floating bar's notch; how deep the plate is filled here, for the line
    vec4 barTop;         // a floating bar the frame flows round while it plays (same layout as a bay)
    vec4 barBottom;
    vec4 fillet;         // rounding of the bays' shoulders on the top, bottom, left and right edge
    vec4 lineColor;
    vec4 inkColor;       // keyline
    vec4 plateColor;     // the frame's fill, top and bottom of the screen
    vec4 plateColorEnd;
    vec4 top0;           // bays: centre along the edge, half width at the floor, depth, slope run per px of depth (negative: S-curved shoulders)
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
    vec4 drop0;          // broken-off drops: x, y, radius, stretch along the way they fly
    vec4 drop1;
    vec4 drop2;
    vec4 drop3;
    vec4 drop4;
    vec4 drop5;
    vec4 pull0;          // the edge raised round a point of it: x, y, half width, height
    vec4 pull1;
    vec4 bolt0;          // lightning from one point of the frame to another
    vec4 bolt1;
    vec4 bolt2;
    vec4 boltGlow;       // strength of each
    vec4 boltSeed;
    vec4 spark;          // the song: place on the loop, strength (0 = off), and that place as a point: x, y
    vec4 crest;          // an alert: place on the loop, how far off it its two crests are (loop), height px, urgent
    vec4 drain;          // battery: how much of the frame is lit from the bottom up, on; seconds; rounding of the widgets below
    vec4 alertColor;
    vec4 panel0;         // widgets that hang from the frame: centre along the edge, half width, depth, edge (0 top, 1 right, 2 bottom, 3 left)
    vec4 panel1;
    vec4 panel2;
    vec4 panel3;
    vec4 panel4;
    vec4 panel5;
    vec4 panel6;
    vec4 panel7;
    vec4 pointA;         // sharp points on the lower edge (the dark room's numbers): three places along it, how wide they are
    vec4 pointB;         // three more places
    vec4 riseA;          // their heights px
    vec4 riseB;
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
// Its shoulders are rounded like Geometry.filleted: a quadratic curve that leaves both lines r px from their corner.
float bay(vec4 b, float at, float outward, float r) {
    if (b.z <= 0.01) return FAR;
    if (b.w < 0.0) {                                              // Geometry._cutoutBay's cubic, solved for its height at "at"
        float run = -b.w * b.z, past = abs(at - b.x) - b.y;
        float want = clamp(1.0 - past / run, 0.0, 1.0), k = want;
        for (int i = 0; i < 3; i++) {
            float x = k * (1.35 - k * (1.05 - 0.7 * k));
            k = clamp(k - (x - want) / (1.35 - k * (2.1 - 2.1 * k)), 0.0, 1.0);
        }
        float rise = 6.0 * k * (1.0 - k) / (1.35 - k * (2.1 - 2.1 * k)) * b.z / run;
        return (outward - b.z * k * k * (3.0 - 2.0 * k)) / sqrt(1.0 + rise * rise) + max(past - run, 0.0) * 0.3;
    }
    float dx = (abs(at - b.x) - b.y - max(b.z - outward, 0.0) * b.w) / sqrt(1.0 + b.w * b.w);
    float dy = outward - b.z;
    float k = max(r / sqrt(1.0 + b.w * b.w), 0.001), h = max(k - abs(dx - dy), 0.0);
    float rest = length(max(vec2(dx, dy), vec2(0.0))) + min(max(dx, dy), 0.0) + h * h / (4.0 * k) * (1.0 - smoothstep(0.0, k * 1.5, max(dx, dy)));
    // further out a plain round corner: the curve above creases there
    vec2 q = vec2(dx, dy) + r;
    float out_ = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
    return mix(rest, out_, smoothstep(1.0, 9.0, out_));
}

// min of two distances with the crease between them filled over k px
float soft(float a, float b, float k) {
    if (k <= 0.01) return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

// adds a bay to an edge: the resting one (x), and the one that swells, its valleys filled k px wide (y)
vec2 withBay(vec2 edge, vec4 b, float at, float outward, float r, float k) {
    if (b.z <= 0.01) return edge;
    float d = bay(b, at, outward, r), own = b.w < 0.0 ? 0.0 : r / sqrt(1.0 + b.w * b.w);
    return vec2(soft(edge.x, d, own), soft(edge.y, d, max(own, k)));
}

// a widget hanging from the frame, added to its edge
void hang(vec4 b, vec2 p, vec2 q, inout vec2 t, inout vec2 r, inout vec2 bo, inout vec2 l) {
    if (b.z <= 0.01) return;
    float round_ = min(u.drain.w, b.z * 0.5);
    vec4 a = vec4(b.xyz, 0.0);
    if (b.w < 0.5) t = withBay(t, a, p.x, p.y, round_, 0.0);
    else if (b.w < 1.5) r = withBay(r, a, p.y, q.x, round_, 0.0);
    else if (b.w < 2.5) bo = withBay(bo, a, p.x, q.y, round_, 0.0);
    else l = withBay(l, a, p.y, p.x, round_, 0.0);
}
// how far a point is off it, for the way out of the empty middle
float beside(vec4 b, vec2 p, vec2 q) {
    if (b.z <= 0.01) return FAR;
    float at = b.w < 0.5 || b.w > 1.5 && b.w < 2.5 ? p.x : p.y;
    float outward = b.w < 0.5 ? p.y : b.w < 1.5 ? q.x : b.w < 2.5 ? q.y : p.x;
    return max(abs(at - b.x) - b.y, outward - b.z);
}

// cut or round corner nearest the point. Geometry.filleted rounds with sqrt x + sqrt y = sqrt r, not with a circle.
float cornerEdge(vec2 near, float r) {
    if (u.corner.y > 0.0) return (near.x + near.y - u.corner.y) * 0.70710678;
    if (r <= 0.0 || near.x >= r || near.y >= r) return FAR;
    // over the slope, for px. The slope is endless on the two edges: held there, or the line would run on into a square corner
    vec2 n = max(near, vec2(0.0)), g = max(near, vec2(r * 0.06));
    return (sqrt(n.x) + sqrt(n.y) - sqrt(r)) * 2.0 * sqrt(g.x * g.y / (g.x + g.y));
}

// one cell: round, its joint a narrow valley (a plain sqrt is a crack there, and the glow showed it as a ray)
float scallop(float s) { return sqrt(sqrt(s * s + 0.02)); }

float deepOf(vec4 a, vec4 b, vec4 c) { return max(a.z, max(b.z, c.z)); }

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
    return amount * smoothstep(x0 - 80.0, x0, x) * (1.0 - smoothstep(x1, x1 + 80.0, x));
}

// the same for the span an open panel hangs from; one close to a side of the screen keeps that corner and the side beside
// it calm as well, so the swollen side never runs into the panel
float heldAt(float x, vec2 at, float amount, float width) {
    float l = mix(at.x, -80.0, 1.0 - smoothstep(100.0, 180.0, at.x));
    float r = mix(at.y, width + 80.0, 1.0 - smoothstep(100.0, 180.0, width - at.y));
    return held(x, l, r, amount);
}

// where an open panel covers the frame: nothing of the frame may shine through it
float covered(float x, float outward, float x0, float x1, float from, float reach, float amount) {
    return amount * step(from, outward) * smoothstep(x0 + 8.0, x0 + 16.0, x) * (1.0 - smoothstep(x1 - 16.0, x1 - 8.0, x))
         * (1.0 - smoothstep(reach - 14.0, reach - 2.0, outward));
}

// a drop as a distance: round, longer the way it flies, its skin never quite still
float blob(vec4 d, vec2 p, vec2 size) {
    if (d.z <= 0.1) return FAR;
    vec2 v = p - d.xy, e = min(d.xy, size - d.xy);
    v *= min(e.x, e.y) == e.y ? vec2(1.0 + d.w, 1.0 - d.w) : vec2(1.0 - d.w, 1.0 + d.w);
    float a = atan(v.y, v.x);
    return length(v) - d.z * (1.0 + 0.05 * sin(a * 2.0 + u.drain.z * 7.0 + d.z) + 0.04 * sin(a * 3.0 - u.drain.z * 5.0));
}

// the nearest drop: its distance, and which one it is
void nearer(vec4 d, vec2 p, vec2 size, inout float drop, inout vec4 which) {
    float at = blob(d, p, size);
    if (at < drop) { drop = at; which = d; }
}

// a raised point: h in e = h * exp(-(x*x + e*e) / (w*w)) is "height" at x = 0
float raised(vec4 b, vec2 p) {
    if (b.w <= 0.1) return 0.0;
    vec2 v = p - b.xy;
    float w = max(b.z, b.w * 1.15);
    return b.w * exp(b.w * b.w / (w * w)) * exp(-dot(v, v) / (w * w));
}

// lightning between two points: how near its thread is (x), and its glow (y)
vec2 strike(vec4 ends, float power, float seed, vec2 p, vec2 size) {
    if (power <= 0.01) return vec2(0.0);
    vec2 a = ends.xy, d = ends.zw - a;
    float len = max(length(d), 1.0);
    d /= len;
    float x = dot(p - a, d) / len, y = dot(p - a, vec2(-d.y, d.x));
    if (x < -0.02 || x > 1.02 || abs(y) > len * 0.35) return vec2(0.0);
    vec2 inward = size * 0.5 - (a + ends.zw) * 0.5;
    float lean = sign(dot(inward, vec2(-d.y, d.x)));               // it bows into the screen
    float arch = 4.0 * x * (1.0 - x), at = 0.0, w = 0.5, f = 5.0;
    for (int i = 0; i < 6; i++) { at += (noise(vec2(x * f + seed, float(i) * 3.1 + seed)) - 0.5) * w; w *= 0.58; f *= 2.05; }
    float off = abs(y - arch * len * (0.05 * lean + at * 0.24));
    float fork = abs(y - arch * len * (0.05 * lean + at * 0.24) - lean * max(x - 0.45, 0.0) * len * (0.32 + at * 0.6)) + step(x, 0.45) * FAR + smoothstep(0.62, 0.86, x) * 60.0;
    float ends_ = smoothstep(-0.02, 0.02, x) * smoothstep(1.02, 0.98, x);
    float core = max(smoothstep(1.9, 0.5, off), 0.6 * smoothstep(1.4, 0.3, fork));
    float halo = 9.0 / (off + 7.0) - 0.12 + 0.5 * max(6.0 / (fork + 7.0) - 0.12, 0.0);
    return vec2(core, max(halo, 0.0) * (1.0 - smoothstep(60.0, 150.0, off))) * ends_ * power;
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

    // most of the screen is the empty middle: out before any of the work, past the deepest tab and the glow's tail
    float spread = mix(5.0, 26.0, u.appearance.z);
    float reachMax = depth * 0.74 + 12.0 + spread * (u.effects.x >= 3.5 && u.effects.x < 4.5 ? 9.0 : 5.0);   // the glow's tail
    float deepest = max(max(max(deepOf(u.top0, u.top1, u.top2), deepOf(u.top3, u.top4, u.top5)), max(deepOf(u.bottom0, u.bottom1, u.bottom2), deepOf(u.bottom3, u.bottom4, u.bottom5))),
                        max(max(deepOf(u.left0, u.left1, u.right0), u.right1.z), max(u.barTop.z, u.barBottom.z)));
    // the effects reach further in, each only where it is
    float drop = FAR;
    vec4 which = vec4(0.0);
    nearer(u.drop0, p, size, drop, which);
    nearer(u.drop1, p, size, drop, which);
    nearer(u.drop2, p, size, drop, which);
    nearer(u.drop3, p, size, drop, which);
    nearer(u.drop4, p, size, drop, which);
    nearer(u.drop5, p, size, drop, which);
    vec2 flash = strike(u.bolt0, u.boltGlow.x, u.boltSeed.x, p, size);
    flash = max(flash, strike(u.bolt1, u.boltGlow.y, u.boltSeed.y, p, size));
    flash = max(flash, strike(u.bolt2, u.boltGlow.z, u.boltSeed.z, p, size));
    bool alone = drop > reachMax - depth * 0.74 && flash.y < 0.004;
    reachMax += max(u.pull0.w, u.pull1.w) + u.crest.z;
    float hung = min(min(min(beside(u.panel0, p, q), beside(u.panel1, p, q)), min(beside(u.panel2, p, q), beside(u.panel3, p, q))),
                     min(min(beside(u.panel4, p, q), beside(u.panel5, p, q)), min(beside(u.panel6, p, q), beside(u.panel7, p, q))));
    if (alone && hung > reachMax && min(min(p.x, p.y), min(q.x, q.y)) > reachMax + deepest * 1.5 + depth * 0.1) { fragColor = vec4(0.0); return; }

    // ── the frame's edge ────────────────────────────────────────────────────────────────────────
    float fill = u.corner.z * depth * 0.22 * presence;          // how far valleys between tabs fill up
    float kt = fill * u.edges.x, kb = fill * u.edges.z;
    float top = p.y, bottom = q.y, left = p.x, right = q.x;
    vec4 barT = u.barTop, barB = u.barBottom;
    float lift = smoothstep(0.0, 0.7, presence);
    barT.z *= lift;
    barB.z *= lift;
    top = soft(top, bay(barT, p.x, p.y, 0.0), kt);
    bottom = soft(bottom, bay(barB, p.x, q.y, 0.0), kb);
    vec2 t2 = vec2(p.y, top), b2 = vec2(q.y, bottom), l2 = vec2(left), r2 = vec2(right);
    t2 = withBay(t2, u.top0, p.x, p.y, u.fillet.x, kt);
    t2 = withBay(t2, u.top1, p.x, p.y, u.fillet.x, kt);
    t2 = withBay(t2, u.top2, p.x, p.y, u.fillet.x, kt);
    t2 = withBay(t2, u.top3, p.x, p.y, u.fillet.x, kt);
    t2 = withBay(t2, u.top4, p.x, p.y, u.fillet.x, kt);
    t2 = withBay(t2, u.top5, p.x, p.y, u.fillet.x, kt);
    b2 = withBay(b2, u.bottom0, p.x, q.y, u.fillet.y, kb);
    b2 = withBay(b2, u.bottom1, p.x, q.y, u.fillet.y, kb);
    b2 = withBay(b2, u.bottom2, p.x, q.y, u.fillet.y, kb);
    b2 = withBay(b2, u.bottom3, p.x, q.y, u.fillet.y, kb);
    b2 = withBay(b2, u.bottom4, p.x, q.y, u.fillet.y, kb);
    b2 = withBay(b2, u.bottom5, p.x, q.y, u.fillet.y, kb);
    l2 = withBay(l2, u.left0, p.y, p.x, u.fillet.z, 0.0);
    l2 = withBay(l2, u.left1, p.y, p.x, u.fillet.z, 0.0);
    r2 = withBay(r2, u.right0, p.y, q.x, u.fillet.w, 0.0);
    r2 = withBay(r2, u.right1, p.y, q.x, u.fillet.w, 0.0);
    hang(u.panel0, p, q, t2, r2, b2, l2);
    hang(u.panel1, p, q, t2, r2, b2, l2);
    hang(u.panel2, p, q, t2, r2, b2, l2);
    hang(u.panel3, p, q, t2, r2, b2, l2);
    hang(u.panel4, p, q, t2, r2, b2, l2);
    hang(u.panel5, p, q, t2, r2, b2, l2);
    hang(u.panel6, p, q, t2, r2, b2, l2);
    hang(u.panel7, p, q, t2, r2, b2, l2);
    top = t2.y; bottom = b2.y; left = l2.y; right = r2.y;

    float corner = cornerEdge(min(p, q), p.y < q.y ? u.holdAmount.z : u.holdAmount.w);
    float edge = min(min(min(top, bottom), min(left, right)), corner);
    float root = min(min(min(t2.x, b2.x), min(l2.x, r2.x)), corner);   // the edge as the resting frame draws it
    if (alone && edge > reachMax || edge < -10.0 - u.cover.z) { fragColor = vec4(0.0); return; }

    // ── where on the loop: clockwise from the top left corner. Across a corner's diagonal both edges give one value ──
    float loop = 2.0 * (size.x + size.y);
    // (the correction is whole within reach of a corner and fades out along the edge between them)
    float zone = min(depth * 0.74 + 90.0, min(size.x, size.y) * 0.4);
    // measured from the edges as they are, so a widget that hangs deep near a corner takes the corner with it
    vec2 room = vec2(left + right, top + bottom), z2 = min(vec2(zone), room * 0.4);
    float x_ = mix(left, size.x - right, clamp((left - z2.x) / max(room.x - 2.0 * z2.x, 1.0), 0.0, 1.0));
    float y = mix(top, size.y - bottom, clamp((top - z2.y) / max(room.y - 2.0 * z2.y, 1.0), 0.0, 1.0));
    float nx = min(left, right), ny = min(top, bottom);
    float at, len, env, start, mouth = 0.0;
    bool joined = u.corner.w > 0.5 && u.geometry.y > 0.995;
    if (ny <= nx) {
        bool isTop = top <= bottom;
        float x = x_ + ny * clamp((left - right) / max(room.x - 2.0 * z2.x, 1.0), -1.0, 1.0);
        len = size.x;
        at = isTop ? x : len - x;
        start = isTop ? 0.0 : size.x + size.y;
        float sideL = joined ? u.edges.w : 0.0, sideR = joined ? u.edges.y : 0.0;
        env = (isTop ? u.edges.x : u.edges.z) * envelope(at, len, isTop ? sideL : sideR, isTop ? sideR : sideL);
        mouth = isTop ? heldAt(p.x, u.hold.xy, u.holdAmount.x, size.x) : heldAt(p.x, u.hold.zw, u.holdAmount.y, size.x);
    } else {
        bool isRight = right <= left;
        float v = y + nx * clamp((top - bottom) / max(room.y - 2.0 * z2.y, 1.0), -1.0, 1.0);
        len = size.y;
        at = isRight ? v : len - v;
        start = isRight ? size.x : 2.0 * size.x + size.y;
        float sideT = joined ? u.edges.x : 0.0, sideB = joined ? u.edges.z : 0.0;
        env = (isRight ? u.edges.y : u.edges.w) * envelope(at, len, isRight ? sideT : sideB, isRight ? sideB : sideT);
        float side = isRight ? size.x : 0.0;
        mouth = max(heldAt(side, u.hold.xy, u.holdAmount.x, size.x) * (1.0 - smoothstep(u.corner.x, u.corner.x + 140.0, p.y)),
                    heldAt(side, u.hold.zw, u.holdAmount.y, size.x) * (1.0 - smoothstep(u.frame.w, u.frame.w + 140.0, q.y)));
    }
    float local = u.corner.w > 0.5 ? (start + at) / loop : clamp(at / len, 0.0, 1.0);

    // ── how far the sound pushes it ─────────────────────────────────────────────────────────────
    float t = u.motion.x * TAU;
    float flow = local - u.motion.x * u.motion.w;                // the spectrum travels round the frame
    float theta = (start + at) / loop * TAU;                     // waves are one size, joined or not
    float live = spectrum(u.bandsA, u.bandsB, u.bandsC, flow);
    float peak = spectrum(u.peaksA, u.peaksB, u.peaksC, flow);
    float level = pow(mix(live, peak, 0.15), 0.8);
    float jump = max(0.0, peak - live) + u.activity.z * live;
    float bass = max(u.bandsA.x, u.bandsA.y) * u.response.x;
    float treble = (u.bandsC.x + u.bandsC.y + u.bandsC.z + u.bandsC.w) * 0.25 * u.response.y;
    float detail = u.material.y;
    float still = 0.08 - 0.08 * cos(theta);                       // "static" colours: they meet where the loop closes
    vec2 ring = vec2(cos(theta), sin(theta)), drift = vec2(cos(t), sin(t));
    float grain = noise(ring * (2.0 + detail * 7.0) + drift * 0.8 + 11.0) * 0.65
                + noise(ring * (5.0 + detail * 15.0) - drift * 0.5 + 37.0) * 0.35 - 0.5;

    float wave;
    if (u.effects.w < 0.5) wave = grain * 1.5;                                                   // flow
    else if (u.effects.w < 1.5) wave = 1.1 * sin(theta * 13.0 - 2.0 * t) + 0.5 * sin(theta * 5.0 + t) + grain * 0.3;   // ribbon: long even folds
    else if (u.effects.w < 2.5) wave = 2.0 * scallop(sin(theta * 14.0 - t)) - 1.3 + grain * 0.3;                     // cells
    else wave = sin(theta * 34.0 + 2.0 * t) * sin(theta * 13.0 - t) * (0.7 + treble) + grain * 0.6;                  // filament

    float gain = mix(0.4, 1.1, u.appearance.w);
    float push = 0.04 + u.material.x * 0.20
               + level * 0.44 * gain
               + wave * min(1.0, 220.0 / depth) * (0.016 + detail * 0.02 + u.motion.y * 0.05 + level * 0.09)
               + u.activity.y * (0.025 + 0.05 * bass)
               + (jump * 0.07 + u.activity.z * 0.03) * u.response.z;
    float height = mix(depth * presence * env * clamp(push, 0.0, 0.74), u.frame.z, mouth);   // PanelSwell lowers the panel's shoulders as far

    // the frame's own movements, on top of the sound's: reaching for the pointer, and an alert's crests running to its card
    float lap = (start + at) / loop, away = abs(fract(lap - u.crest.x + 0.5) - 0.5);
    float pull = raised(u.pull0, p) + raised(u.pull1, p);
    float crest = u.crest.z * exp(-pow((away - u.crest.y) * loop / 120.0, 2.0));
    float own = (pull + crest) * (1.0 - mouth);
    height += own;
    // the points: hollow sides that end in a tip and run out flat; no light of their own, the frame just stands higher there
    if (p.y > size.y * 0.5) {
        vec3 tips = u.riseA.xyz * exp(-abs(p.x - u.pointA.xyz) / u.pointA.w) + u.riseB.xyz * exp(-abs(p.x - u.pointB.xyz) / u.pointA.w);
        height += (tips.x + tips.y + tips.z) * (1.0 - mouth);
    }

    // rounded where two swollen edges meet, by as much as they are swollen
    float round = 2.0 * u.corner.z * height;
    edge = min(soft(nx, ny, round), corner);
    if (corner < FAR) edge = soft(soft(nx, ny, round), corner, round * 0.6);
    float over_ = edge - height;                                  // < 0 inside the swollen frame
    float free = smoothstep(-10.0, 16.0, over_ - drop);           // 1 on a drop, 0 on the frame
    over_ = soft(over_, drop, 34.0);                              // a neck holds the drop until it tears
    float slope = clamp(length(vec2(dFdx(over_), dFdy(over_))), 0.75, 2.2);
    float s = over_ / slope;

    // ── paint: the frame's fill, light inside it, glow off it, its line on top ──────────────────
    float inside = clamp(0.5 - s, 0.0, 1.0) * clamp(root + 0.5 + u.cover.w, 0.0, 1.0);
    // how deep in the swell, 0 where the resting frame begins; it turns a corner as widely as the line does
    float deep = min(soft(min(l2.x, r2.x), min(t2.x, b2.x), round), root);
    float rel = height > 0.5 ? clamp(deep / height, 0.0, 1.0) : 1.0;
    float lit = u.frame.y * max(presence * env, smoothstep(1.0, 14.0, own)) * smoothstep(0.5, 4.0, height);
    if (free > 0.0) {                                             // a drop is lit at its skin and dark in the middle
        rel = mix(rel, clamp(1.0 + s / 16.0, 0.0, 1.0), free);
        lit = mix(lit, u.frame.y, free);
    }
    // the battery's level: light stands in the frame up to there
    float level_ = size.y * (1.0 - u.drain.x) + 5.0 * sin(p.x * 0.012 + p.y * 0.02);
    float charged = u.drain.y > 0.5 ? smoothstep(-26.0, 26.0, p.y - level_) : 1.0;
    lit *= mix(0.12, 1.0, charged);
    float eff = u.effects.y, kind = u.effects.x;

    float hue = flow + grain * 0.06 + sin(t) * u.motion.z * 0.16;
    if (u.effects.z > 0.5 && u.effects.z < 1.5) hue = local + level * 0.08;                       // spectrum
    else if (u.effects.z >= 1.5 && u.effects.z < 2.5) hue = local + u.activity.y * 0.24 + u.activity.z * 0.18;   // pulse
    else if (u.effects.z >= 2.5) hue = still;                                                     // static

    vec4 plate = mix(u.plateColor, u.plateColorEnd, clamp(qt_TexCoord0.y, 0.0, 1.0));
    vec4 c = over(vec4(0.0), plate.rgb, plate.a * inside);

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
    float off = max(min(s, min(soft(nx, ny, round + spread * 1.5) - height, drop)), 0.0);
    float halo = u.material.z * exp(-off / spread) * (1.0 - clamp(0.5 - s, 0.0, 1.0))
               * (0.07 + level * 0.20 + u.activity.y * u.response.w * 0.14);
    float spark = 0.0;
    if (kind > 0.5 && kind < 1.5) {                                                          // shimmer: glints that run along the line
        spark = clamp(eff * 1.8 * pow(0.5 + 0.5 * sin(theta * 60.0 - 3.0 * t + grain * 9.0), 8.0) * (0.55 + treble), 0.0, 1.0);
        halo += spark * exp(-off / 5.0) * 0.45 * step(0.0, s);
    }
    else if (kind >= 1.5 && kind < 2.5) halo += eff * exp(-pow((s - 9.0 - u.activity.y * 7.0) / 1.6, 2.0)) * (0.12 + level * 0.30);
    else if (kind >= 2.5 && kind < 3.5) hue += eff * 0.22 * sin(theta * 8.0 - t + rel * 3.0);
    else if (kind >= 3.5 && kind < 4.5) halo += eff * u.material.z * exp(-off / (spread * 2.2)) * (0.10 + 0.45 * u.activity.y) * step(0.0, s);
    else if (kind >= 4.5 && kind < 5.5) light += eff * smoothstep(0.0, 0.3, rel) * pow(0.5 + 0.5 * sin(rel * 17.0 + theta * 20.0 - t + grain * 8.0), 6.0) * (0.10 + level * 0.34);
    else if (kind >= 5.5) halo += eff * exp(-pow((s - 3.0 - jump * depth * 0.30) / 4.0, 2.0)) * (0.05 + jump * 0.6);

    vec3 glowInk = palette(hue);
    if (own > 0.5) glowInk = mix(glowInk, u.alertColor.rgb, u.crest.w * smoothstep(0.0, 12.0, crest));
    c = over(c, glowInk, light * inside * lit);
    c = over(c, glowInk, halo * lit);

    if (free > 0.0) {                                             // liquid metal: light from above on a round skin, the glow back from below
        vec2 n = clamp((p - which.xy) / max(which.z, 1.0), vec2(-1.0), vec2(1.0));
        float tall = sqrt(max(1.0 - dot(n, n), 0.0)), wet = free * inside * u.frame.y;
        float shine = pow(max(dot(vec3(n, tall), normalize(vec3(-0.45, -0.62, 0.64))), 0.0), 26.0);
        float sweep = smoothstep(0.25, 0.75, n.y + 0.25 * sin(n.x * 3.0 + u.drain.z * 3.0)) * smoothstep(0.0, 0.5, tall);
        c = over(c, glowInk, wet * (0.55 * sweep + 0.22 * smoothstep(0.1, -0.7, n.y) * (1.0 - tall)));
        c = over(c, mix(glowInk, vec3(1.0), 0.8), wet * shine * 0.9);
    }

    // the frame's line, half its width into the frame like the resting one; it takes the music's colour as it lifts
    float mid = abs(s + u.line.x * 0.5);
    float wake = clamp(lit * u.appearance.y * (0.35 + level * 0.75 + u.activity.y * 0.2) + spark * lit, 0.0, 1.0);
    wake = max(wake, u.frame.x * mix(0.25, 1.0, charged));

    // the song: a hot spark where it is, a tail behind it, and the part already played stays faintly lit
    float head = 0.0;
    if (u.spark.y > 0.0) {
        float ahead = (lap - u.spark.x) * loop, behind = max(-ahead, 0.0);
        ahead = min(abs(ahead), loop - abs(ahead));
        head = u.spark.y * exp(-ahead * ahead / 180.0);
        float tail = u.spark.y * step(lap, u.spark.x) * exp(-behind / 260.0);
        float bright = head + tail * 0.55;
        vec2 to = abs(p - u.spark.zw);                            // round the spark, wherever the edge stands
        bool flat_ = min(u.spark.w, size.y - u.spark.w) < 0.5;
        float round_ = length(vec2(flat_ ? to.x : to.y, max(off, (flat_ ? to.y : to.x) - height - deepest)));
        vec3 ember = palette(0.0);
        c = over(c, mix(ember, vec3(1.0), head * 0.6), (u.spark.y * (0.75 * exp(-round_ / 9.0) + 0.3 * exp(-round_ / 24.0)) + tail * 0.3 * exp(-off / 6.0)) * (1.0 - clamp(0.5 - s, 0.0, 1.0)));
        glowInk = mix(glowInk, ember, max(bright, step(lap, u.spark.x) * (1.0 - wake)));
        wake = clamp(max(wake, max(bright, 0.5 * u.spark.y * step(lap, u.spark.x))), 0.0, 1.0);
    }
    glowInk = mix(glowInk, vec3(1.0), max(spark * 0.6, clamp(head, 0.0, 1.0) * 0.8));
    vec4 ink = mix(u.lineColor, vec4(glowInk, max(u.lineColor.a, 0.92)), wake * step(0.001, u.lineColor.a));
    if (u.drain.y > 0.5) {
        ink.a *= mix(0.3, 1.0, charged);
        c = over(c, glowInk, 0.5 * exp(-pow((p.y - level_) / 7.0, 2.0)) * exp(-abs(s) / 7.0));          // the surface it stands at
    }
    if (u.line.w > 0.0) c = over(c, u.lineColor.rgb, u.line.w * clamp((u.line.x + 3.0) * 0.5 + 0.5 - mid, 0.0, 1.0));
    if (u.line.y > 0.0) c = over(c, u.inkColor.rgb, u.line.z * ink.a * clamp(u.line.y * 0.5 + 0.5 - mid, 0.0, 1.0));
    c = over(c, ink.rgb, ink.a * clamp(u.line.x * 0.5 + 0.5 - mid, 0.0, 1.0));

    if (flash.y > 0.0) {                                          // lightning leaves the edge, never the frame's middle
        float out_ = smoothstep(-6.0, 2.0, s);
        c = over(c, mix(u.primaryColor.rgb, u.secondaryColor.rgb, 0.35), (1.0 - exp(-flash.y * 1.1)) * out_ * 0.8);
        c = over(c, mix(u.primaryColor.rgb, vec3(1.0), 0.85), flash.x * out_);
    }

    float barDeep = u.cover.z > 0.0 ? u.cover.z + 12.0 : 0.0;     // nor through the notch of a floating bar
    c *= 1.0 - max(covered(p.x, p.y, u.hold.x, u.hold.y, u.cover.x - barDeep, u.corner.x, u.holdAmount.x), covered(p.x, q.y, u.hold.z, u.hold.w, u.cover.y - barDeep, u.frame.w, u.holdAmount.y));
    fragColor = c * u.qt_Opacity;
}
