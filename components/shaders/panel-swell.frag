#version 440

// panel-swell.frag — an open panel's outline (PopoutOutline or PrismRim, drawn into "source") carrying on the screen frame's
// swell: the picture's sides and far edge are pushed outward by the same bands and phase as frame-music-swell.frag, still at the
// mouth, whose shoulders come down to where the swollen frame meets them. Waves run from the frame down both sides and meet at the middle of the far edge.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 box;            // the panel at rest: x0, mouth y, x1, far y (far above the mouth when it opens upward)
    vec4 reach;          // most px the sides and the far edge may move, corner size, corner is cut (1) or round (0)
    vec4 place;          // the frame's loop position at the left and right end of the mouth, loop per px, mouth ramp px
    vec4 joint;          // how far the shoulders come down px, unused
    vec4 look;           // light inside, line colour strength, glow, glow spread px
    vec4 wave;           // detail, shape index, colour mode index, strength (0 = only bend, no light)
    vec4 motion;         // phase, colour speed, direction, line width
    vec4 activity;       // energy, pulse, onset, presence
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
} u;
layout(binding = 1) uniform sampler2D source;

const float TAU = 6.28318530718;

float band(int i) {
    i = i - (i / 12) * 12;
    vec4 v = i < 4 ? u.bandsA : i < 8 ? u.bandsB : u.bandsC;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}

float spectrum(float at) {
    float p = fract(at) * 12.0;
    int i = int(floor(p));
    return clamp(mix(band(i), band(i + 1), smoothstep(0.0, 1.0, fract(p))), 0.0, 1.0);
}

vec3 palette(float t) {
    t = fract(t) * 3.0;
    float f = smoothstep(0.0, 1.0, fract(t));
    if (t < 1.0) return mix(u.primaryColor.rgb, u.secondaryColor.rgb, f);
    if (t < 2.0) return mix(u.secondaryColor.rgb, u.tertiaryColor.rgb, f);
    return mix(u.tertiaryColor.rgb, u.primaryColor.rgb, f);
}

vec4 over(vec4 below, vec3 color, float alpha) {
    alpha = clamp(alpha, 0.0, 1.0);
    return vec4(color * alpha, alpha) + below * (1.0 - alpha);
}

void main() {
    vec2 p = qt_TexCoord0 * u.resolution;
    float dir = u.box.w >= u.box.y ? 1.0 : -1.0;
    float W = u.box.z - u.box.x, H = (u.box.w - u.box.y) * dir;
    float x = p.x - u.box.x, y = (p.y - u.box.y) * dir;             // y runs from the mouth to the far edge
    float side = min(x, W - x), below = H - y;                       // distance in from the nearest side and the far edge
    float most = max(u.reach.x, u.reach.y);
    if (y <= (u.joint.x > 0.0 ? -3.0 : 0.0) || W < 8.0 || H < 8.0 || side < -most - 24.0 || below < -most - 24.0) { fragColor = texture(source, qt_TexCoord0) * u.qt_Opacity; return; }

    // which way is out, and how far in from the edge: a widely rounded copy of the panel, so corners turn without a crease
    float wide = max(4.0, min(3.0 * most + 2.0, min(W, H) * 0.5));
    vec2 q = max(vec2(wide - side, wide - below), vec2(0.0));
    float len = length(q);
    vec2 n = len > 0.001 ? q / len : vec2(0.0);
    float inner = wide - len;

    // along the outline from the left end of the mouth; both edges agree on a corner's diagonal
    float corr = 1.0 - smoothstep(wide, wide * 2.0, max(side, below));
    float down = y + clamp(side, -40.0, 40.0) * corr;
    float across = clamp(x, -40.0, W + 40.0);
    across += below * corr * (x < W * 0.5 ? -1.0 : 1.0);
    float total = 2.0 * H + W;
    float s = side < below ? (x < W * 0.5 ? down : total - down) : H + across;
    float half_ = total * 0.5;
    float run = half_ - sqrt((s - half_) * (s - half_) + 1600.0);    // from the nearer end, turning softly in the middle
    float local = mix(u.place.x, u.place.y, smoothstep(0.0, 1.0, s / total)) + run * u.place.z;

    float t = u.motion.x * TAU;
    float flow = local - u.motion.x * u.motion.z;
    float theta = local * TAU;
    float level = pow(spectrum(flow), 0.8);
    float ripple = 0.6 * sin(theta * 5.0 - 2.0 * t) + 0.4 * sin(theta * 11.0 + t);
    if (u.wave.y > 0.5 && u.wave.y < 1.5) ripple = 1.1 * sin(theta * 13.0 - 2.0 * t) + 0.5 * sin(theta * 5.0 + t); // ribbon
    else if (u.wave.y > 1.5 && u.wave.y < 2.5) {                                      // cells
        float cell = sin(theta * 7.0 - t);
        ripple = 2.0 * sqrt(sqrt(cell * cell + 0.02)) - 1.3;
    }
    else if (u.wave.y >= 2.5) ripple = sin(theta * 17.0 + 2.0 * t) * sin(theta * 6.0 - t) + 0.4 * ripple; // filament

    float still = smoothstep(u.joint.x, u.joint.x + u.place.w, y);
    float push = 0.08 + level * 0.62 + ripple * (0.03 + u.wave.x * 0.04 + level * 0.12) + u.activity.y * 0.12 + u.activity.z * 0.08;
    float room = dot(n * n, u.reach.xy);
    float height = room * u.activity.w * still * clamp(push, 0.0, 1.0);

    // the picture moves whole at and beyond its edge, and less and less further in, where only the fill is
    float carry = 1.0 - smoothstep(0.0, wide, inner);
    vec2 out_ = vec2(x < W * 0.5 ? -n.x : n.x, n.y * dir);
    // the shoulders ride on the swollen frame: the top of the picture moves down whole, eased out further below, and what
    // opens above it is the row just inside the bar, which has no line
    float drop = u.joint.x * (1.0 - smoothstep(u.joint.x + 20.0, u.joint.x * 3.0 + 40.0, y));
    float from = max(y - drop, u.joint.x > 0.0 ? -1.0 : y);
    vec4 c = texture(source, (vec2(p.x, u.box.y + from * dir) - out_ * height * carry) / u.resolution);
    // the fill right below, not the middle's: a glass panel is brightest there
    vec4 plain = texture(source, vec2(clamp(p.x, u.box.x + 4.0, u.box.z - 4.0), u.box.y + 3.0 * dir) / u.resolution);
    if (u.joint.x > 0.0 && y - drop < 0.5) {
        c = mix(plain * smoothstep(-12.0, -1.0, side) * smoothstep(0.0, 0.3, texture(source, vec2(p.x, u.box.y - dir) / u.resolution).a), c, clamp(y - drop + 0.5, 0.0, 1.0));
    }

    if (u.wave.w > 0.0 && u.activity.w > 0.0) {
        float edge = min(side, below), r = u.reach.z;
        if (u.reach.w > 0.5) edge = min(edge, (side + below - r) * 0.70710678);
        else if (side < r && below < r) edge = r - pow(pow(r - side, 2.5) + pow(r - below, 2.5), 0.4);   // ContinuousCorner's curve, not a circle
        float in_ = edge + height;                                   // > 0 inside the moved outline
        float lit = u.wave.w * u.activity.w * (u.joint.x > 0.0 ? smoothstep(u.joint.x - 6.0, u.joint.x, y) : still);
        float hue = flow + sin(t) * u.motion.y * 0.16;
        if (u.wave.z > 0.5 && u.wave.z < 1.5) hue = local + level * 0.08;
        else if (u.wave.z >= 1.5 && u.wave.z < 2.5) hue = local + u.activity.y * 0.24 + u.activity.z * 0.18;
        else if (u.wave.z >= 2.5) hue = 0.08 - 0.08 * cos(theta);
        vec3 ink = palette(hue);

        float inside = clamp(in_ + 0.5, 0.0, 1.0);
        // the line takes the music's colour, like the frame's
        float onLine = clamp(u.motion.w * 0.5 + 1.0 - abs(in_ - u.motion.w * 0.5), 0.0, 1.0) * step(0.01, u.motion.w);
        // beside a shoulder the fill goes on: there is no line and no glow on the panel's side yet
        float flare = u.joint.x > 0.0 && y < u.joint.x + 40.0 ? smoothstep(0.55, 0.95, texture(source, (vec2(x < W * 0.5 ? u.box.x - u.motion.w - 2.5 : u.box.z + u.motion.w + 2.5, u.box.y + max(from, 1.0) * dir)) / u.resolution).a / max(plain.a, 0.01)) : 0.0;
        onLine *= 1.0 - flare;
        float glows = lit * (1.0 - flare);
        // the shoulders reach out past the sides: there the line is whatever is not the fill
        if (u.joint.x > 0.0 && side < 1.0) onLine = max(onLine, clamp(length(c.rgb - plain.rgb * c.a / max(plain.a, 0.01)) * 4.0, 0.0, 1.0) * step(0.01, u.motion.w));
        c.rgb = mix(c.rgb, ink * c.a, onLine * clamp(lit * u.look.y * (0.35 + level * 0.75), 0.0, 1.0));
        c = over(c, ink, u.look.x * glows * inside * (1.0 - onLine) * exp(-max(in_, 0.0) / (4.0 + height)) * (0.25 + level * 0.55));
        // glow off the edge, gone before the window ends
        float off = max(-in_, 0.0), left = max(room - height, 0.0);
        c = over(c, ink, u.look.z * glows * (1.0 - inside) * exp(-off / u.look.w) * (1.0 - smoothstep(left * 0.4, left + 1.0, off)) * (0.10 + level * 0.28));
    }
    fragColor = c * u.qt_Opacity;
}
