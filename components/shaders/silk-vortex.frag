#version 440
// silk-vortex.frag — SilkField "vortex" look: ink dropped in water. A domain-warped flow field is drawn as
// long calligraphic currents of varying weight, with luminous motes drifting along them. The currents curl around
// the pointer (and lean with its velocity), a kick sends a surge through them, flow pans the water. Same uniform
// block and premultiplied output as silk-sea.frag.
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

float fbm(vec2 p) {
    return 0.62 * vnoise(p) + 0.38 * vnoise(p * 2.03 + vec2(3.1, 1.7));
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    vec2 p = px / size.y;
    float t = time * 0.12;
    float aspect = size.x / size.y;

    // pointer: the water swirls around it and leans the way it moved
    float ms = clamp(mouseStrength, 0.0, 1.0);
    vec2 m = mousePos / size.y;
    vec2 d = p - m;
    float near = ms * exp(-dot(d, d) * 10.0);
    float ang = 1.6 * near;
    d = mat2(cos(ang), -sin(ang), sin(ang), cos(ang)) * d;
    p = m + d - mouseVel / size.y * 0.35 * near;

    // kick: the whole current surges sideways for a moment
    float kt = clamp(kickT, 0.0, 1.0);
    float surge = sin(PI * kt);
    p.x += kickDir * 0.18 * surge * (1.0 - kt) + flow * 1.2;

    // two-level domain warp (Inigo Quilez style), cheap: 2-octave value noise
    vec2 s0 = p * 1.4;
    vec2 qw = vec2(fbm(s0 + vec2(0.0, t)), fbm(s0 + vec2(5.2, 1.3) - t));
    vec2 rw = vec2(fbm(s0 + 2.2 * qw + vec2(1.7, 9.2) + t * 0.6), fbm(s0 + 2.2 * qw + vec2(8.3, 2.8) - t * 0.5));

    // streamlines: level sets of a warped stream function, drawn as thin strokes whose weight swells and thins
    float sf = p.y * 1.6 + 1.5 * rw.x + 0.7 * rw.y + 0.25 * sin(p.x * 1.3 + t * 2.0);
    float v = sf * 7.0;
    float w = max(fwidth(v), 1e-4);
    float dd = abs(fract(v) - 0.5);                                  // 0.5 - dd: distance to the nearest level
    float weight = 0.08 + 0.22 * smoothstep(0.3, 0.8, qw.x);         // calligraphic: wider where the warp pools
    float stroke = 1.0 - smoothstep(weight * 0.5, weight * 0.5 + 1.2 * w, 0.5 - dd);
    stroke *= 0.55 + 0.45 * smoothstep(0.2, 0.8, rw.y);              // currents fade in and out along their length

    // motes: one per cell, carried along the warp, twinkling
    vec2 mp = p * 9.0 + rw * 2.5 + vec2(time * 0.18, 0.0);
    vec2 cell = floor(mp);
    float hs = hash21(cell);
    vec2 cpos = cell + 0.2 + 0.6 * vec2(hs, hash21(cell + 7.7));
    float md = length(mp - cpos);
    float tw = 0.5 + 0.5 * sin(time * (0.8 + 1.6 * hs) + hs * 40.0);
    float mote = step(0.72, hs) * smoothstep(0.16, 0.0, md) * tw * (1.0 + 0.8 * clamp(audio.z, 0.0, 1.5));

    float lift = 1.0 + 0.3 * clamp(audio.x, 0.0, 1.5) + 0.4 * pulse + 0.7 * surge + 0.6 * near;
    float ink = max(stroke * 0.62 * lift, mote * 0.9);
    float crest = clamp(mote + stroke * (0.25 * surge + 0.5 * near + smoothstep(0.6, 0.9, rw.x) * 0.6), 0.0, 1.0);

    vec3 tone = mix(bodyColor.rgb, crestColor.rgb, crest);
    float glow = (0.05 + 0.12 * pulse) * smoothstep(0.3, 0.9, qw.y) + 0.1 * near;
    vec3 bg = mix(baseColor.rgb, glowColor.rgb, glow);
    float inkA = clamp(ink, 0.0, 0.92);

    vec3 col = mix(bg, tone, inkA);
    float a = clamp(max(baseColor.a + glow * 0.5, inkA), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * a, a);
}
