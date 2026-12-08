#version 440
// silk-sea.frag — SilkField "sea" look: a perspective field of glowing particles rolling like a slow ocean
// under a soft horizon glow. Rows of dots sit on a wave surface; each pixel only tests the few rows that can reach it.
// Same uniform block as particle-wave.frag: bass lifts the swell, highs sparkle the crests, flow pans the camera
// sideways (workspace glide), the kick rolls one broad swell across, the pointer raises a soft mound.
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

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

const float DZ = 0.12;       // world spacing between rows
const float SX = 0.10;       // world spacing between dots in a row
const float CAM = 1.35;      // camera height
const float Z0 = 0.9;        // nearest row

float waveH(vec2 w, float t) {
    float b = 1.0 + 0.6 * audio.x;
    float h = 0.32 * b * sin(w.x * 0.55 + w.y * 0.35 + t * 0.55)
            + 0.20 * b * sin(w.x * -0.9 + w.y * 0.8 - t * 0.42)
            + 0.08 * sin(w.x * 2.1 + w.y * 1.7 + t * 0.9);
    // workspace / browse swell: a long, low roll across x
    float kt = clamp(kickT, 0.0, 1.0);
    float front = kickDir > 0.0 ? mix(-6.0, 6.0, 1.0 - kt) : mix(6.0, -6.0, 1.0 - kt);
    h += 0.35 * sin(3.14159 * kt) * exp(-pow((w.x - front) / 2.2, 2.0));
    return h;
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    float f = size.y * 0.95;
    float horizon = size.y * 0.24;
    float cx = size.x * 0.5;
    float t = time;
    float pan = flow * 9.0;                   // flow in screen widths -> world units of camera pan
    float scroll = t * 0.12;                  // the sea drifts slowly toward the viewer

    float hi = clamp(audio.z, 0.0, 1.5);
    float ms = clamp(mouseStrength, 0.0, 1.0);
    float ink = 0.0, crest = 0.0;

    // waves flatten with distance (h * min(1, C / z)), which keeps any row within ~10 row spacings of where it
    // would sit on a flat sea, so each pixel only tests the rows around its flat-sea guess
    float dy = max(px.y - horizon, 0.5);
    float off = fract(scroll / DZ) * DZ;
    float j0 = floor((f * CAM / dy - Z0 + off) / DZ);
    for (int k = -10; k <= 9; k++) {
        float j = j0 + float(k);
        float z = Z0 + j * DZ - fract(scroll / DZ) * DZ;
        if (z < 0.35) continue;
        float rowId = j + floor(scroll / DZ);
        // the dot nearest this pixel in this row (rows are staggered)
        float wx = (px.x - cx) * z / f + pan;
        float stag = fract(rowId * 0.5) * SX;
        float q = (floor((wx - stag) / SX) + 0.5) * SX + stag;
        vec2 w = vec2(q, z + floor(scroll / DZ) * DZ);
        // soft-limit the height so no row strays further than ~9 row spacings (what the loop covers), even with
        // heavy bass + a kick; s / sqrt(1 + s^2) keeps the crest round instead of clipping it flat
        float L = 9.0 * CAM * DZ / z;
        float s = waveH(w, t) * min(1.0, 1.8 / z) / L;
        float h = L * s / sqrt(1.0 + s * s);
        float sxp = cx + (q - pan) * f / z;
        float syp = horizon + f * (CAM - h) / z;
        // pointer: a soft mound lifts the dots under it
        vec2 md = vec2(sxp, syp) - mousePos;
        syp -= 22.0 * ms * exp(-dot(md, md) / (140.0 * 140.0));
        float r = clamp(f * 0.0085 / z, 0.75, 3.4);
        float d = length(px - vec2(sxp, syp));
        float dotA = smoothstep(r + 0.9, r * 0.3, d) + 0.35 * exp(-d * d / (r * r * 6.0));   // core + soft halo
        if (dotA <= 0.002) continue;
        float fog = smoothstep(20.0, 5.0, z) * smoothstep(0.35, 0.8, z);
        float id = hash21(vec2(q * 7.13, rowId));
        float tw = 0.7 + 0.3 * sin(t * (0.9 + 2.0 * id) * (1.0 + 1.5 * hi) + id * 40.0);
        float top = smoothstep(-0.1, 0.45, h);                  // crests catch the light
        float light = exp(-dot(md, md) / (110.0 * 110.0)) * ms;
        ink = max(ink, clamp(dotA, 0.0, 1.0) * fog * tw * (0.62 + 0.5 * top + 0.5 * light));
        crest = max(crest, dotA * clamp(top * 0.9 + 0.6 * hi * step(0.7, id) + light, 0.0, 1.0));
    }
    // a few distant stars above the horizon
    vec2 cell = floor(px / 2.0);
    float hs = hash21(cell);
    float star = step(0.9985, hs) * smoothstep(horizon, horizon * 0.2, px.y) * (0.5 + 0.5 * sin(t * 1.3 + hs * 60.0));
    ink = max(ink, star * 0.5);

    vec3 tone = mix(bodyColor.rgb, crestColor.rgb, clamp(crest + 0.3 * pulse, 0.0, 1.0));

    // background: base with a soft glow behind the horizon; the music flare lifts it a touch
    vec2 g = (px - vec2(size.x * 0.5, size.y * 0.32)) / size;
    float glow = exp(-dot(g, g) * 3.5) * (0.10 + 0.18 * pulse);
    vec3 bg = mix(baseColor.rgb, glowColor.rgb, glow);
    float inkA = clamp(ink * (1.0 + 0.5 * pulse), 0.0, 0.97);
    vec3 col = mix(bg, tone, inkA);
    float a = clamp(max(baseColor.a + glow * 0.5, inkA), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * a, a);
}
