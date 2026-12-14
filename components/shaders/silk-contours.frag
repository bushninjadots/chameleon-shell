#version 440
// silk-contours.frag — SilkField "contours" look: a breathing topographic map in liquid ink. A smooth
// multi-octave height field is drawn as crisp, fwidth-antialiased isolines, every fifth one a brighter crest line.
// The pointer lifts a soft dome that bends the nearby lines, a kick rolls an elevation ripple across, flow pans the
// map. Same uniform block and premultiplied output as silk-sea.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    float time;
    float mouseStrength;
    vec2 mousePos;
    vec2 mouseVel;
    float kickT;
    float kickDir;
    float pulse;
    float hasBgTex;
    vec4 baseColor;
    vec4 bodyColor;
    vec4 crestColor;
    vec4 glowColor;
    vec4 audio;     // x bass, y mids, z highs (0..~1.5, smoothed by the host); w unused
    float flow;     // sideways glide in screen widths (workspace switches push it; never snaps back)
};

const float PI = 3.14159265;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

// value noise, smooth (C1) between lattice points: 4 hashes
float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float height(vec2 q, float t) {
    float h = 0.55 * sin(q.x * 1.1 + sin(q.y * 0.9 + t * 0.21) * 1.3 + t * 0.13)
            + 0.45 * sin(q.y * 1.3 + sin(q.x * 0.8 - t * 0.17) * 1.5 - t * 0.11)
            + 0.25 * sin((q.x + q.y) * 2.3 + t * 0.23)
            + 0.12 * sin((q.x - q.y) * 4.1 - t * 0.31);
    return h + 0.35 * (vnoise(q * 1.7 + vec2(t * 0.05, -t * 0.04)) - 0.5);
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    vec2 p = px / size.y;
    float t = time;
    vec2 q = (p + vec2(flow * 1.5, 0.0)) * 1.6;

    float h = height(q, t) + 0.08 * sin(t * 0.4);          // the whole map breathes
    float ms = clamp(mouseStrength, 0.0, 1.0);
    vec2 d = (px - mousePos) / size.y;
    float dome = ms * exp(-dot(d, d) * 9.0);
    h += 0.9 * dome;

    // kick: one ripple of elevation rolling across x
    float aspect = size.x / size.y;
    float kt = clamp(kickT, 0.0, 1.0);
    float front = kickDir > 0.0 ? mix(-0.3, aspect + 0.3, 1.0 - kt) : mix(aspect + 0.3, -0.3, 1.0 - kt);
    float r = p.x - front;
    h += 0.45 * sin(PI * kt) * sin(r * 14.0) * exp(-r * r * 7.0);

    // isolines: distance to the nearest level, in pixels via fwidth, for a ~1.2 px antialiased line
    float v = h * (6.0 + 1.5 * clamp(audio.y, 0.0, 1.5));
    float w = max(fwidth(v), 1e-4);
    float dd = abs(fract(v + 0.5) - 0.5);
    float idx = floor(v + 0.5);
    float major = 1.0 - step(0.5, abs(mod(idx, 5.0)));
    float line = 1.0 - smoothstep(0.45 + 0.5 * major, 1.3 + 0.7 * major, dd / w);

    float fill = 0.07 * smoothstep(-1.0, 1.4, h);          // higher ground carries a faint wash
    float ink = max(line * (0.5 + 0.35 * major + 0.25 * dome + 0.2 * pulse), fill);
    float crest = clamp(major * line + dome * 0.8 + 0.3 * clamp(audio.z, 0.0, 1.5) * line, 0.0, 1.0);

    vec3 tone = mix(bodyColor.rgb, crestColor.rgb, crest);
    vec2 g = (px - mousePos) / size;
    float glow = (0.06 + 0.12 * pulse) * smoothstep(-1.0, 1.6, h) + 0.12 * dome * exp(-dot(g, g) * 12.0);
    vec3 bg = mix(baseColor.rgb, glowColor.rgb, glow);
    float inkA = clamp(ink * (1.0 + 0.4 * pulse), 0.0, 0.92);

    vec3 col = mix(bg, tone, inkA);
    float a = clamp(max(baseColor.a + glow * 0.5, inkA), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * a, a);
}
