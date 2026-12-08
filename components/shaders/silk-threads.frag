#version 440
// silk-threads.frag — SilkField "threads" look: dozens of fine dotted threads flowing across the screen like
// combed silk or wind lines. One slow shared flow field bends them all, so they never tangle; each pixel only
// tests the few threads near it. Same uniform block as particle-wave.frag (bass deepens the bends, highs sparkle,
// flow glides the field sideways, the kick rolls a soft swell through, the pointer parts the threads).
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

const float N = 46.0;        // threads across the height

// the shared displacement of the thread field at (u, v), in screen heights
float field(float u, float v, float t) {
    float b = 1.0 + 0.6 * audio.x;
    float d = 0.070 * b * sin(u * 2.3 + v * 3.1 + t * 0.21)
            + 0.040 * b * sin(u * 4.7 - v * 5.3 - t * 0.17)
            + 0.016 * sin(u * 9.1 + v * 11.0 + t * 0.31);
    float kt = clamp(kickT, 0.0, 1.0);
    float front = kickDir > 0.0 ? (1.3 - 1.6 * kt) : (-0.3 + 1.6 * kt);
    d -= 0.05 * sin(3.14159 * kt) * exp(-pow((u - front) / 0.26, 2.0));
    return d;
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;
    float t = time;
    float u = px.x / size.x + flow * 0.9;
    float hi = clamp(audio.z, 0.0, 1.5);
    float ms = clamp(mouseStrength, 0.0, 1.0);

    // pointer: threads part around it
    vec2 md = px - mousePos;
    float wake = exp(-dot(md, md) / (130.0 * 130.0)) * ms;
    float py = px.y + sign(md.y + 0.001) * -24.0 * wake;
    float v = py / size.y;

    float sp = 1.0 / N;
    // first guess: undo the field at this height, then test neighbours
    // solve base + field(u, base) = v by fixed-point iteration, so the guess holds where threads bunch or spread
    float bg0 = v;
    for (int n = 0; n < 4; n++) bg0 = v - field(u, bg0, t);
    float i0 = floor(bg0 / sp);
    float ink = 0.0, crest = 0.0;
    for (int k = -3; k <= 3; k++) {
        float i = i0 + float(k);
        float base = (i + 0.5) * sp;
        float yv = base + field(u, base, t);
        float dpx = abs(v - yv) * size.y;
        // a dotted thread: dots every ~5 px along x, crisp 1.6 px core
        float along = px.x / 5.0 + i * 0.37 + t * 0.6 * (0.5 + hash21(vec2(i, 3.1)));
        float dotOn = smoothstep(0.42, 0.18, abs(fract(along) - 0.5));
        float core = smoothstep(2.2, 0.5, dpx) + 0.25 * exp(-dpx * dpx / 18.0);   // crisp core + faint halo
        // steeper parts of a thread (where the field bends) catch the light
        float slope = abs(field(u + 0.01, base, t) - field(u - 0.01, base, t)) * 50.0;
        float id = hash21(vec2(i, 9.7));
        float band = 0.6 + 0.4 * sin(i * 0.45 + t * 0.15);        // threads come and go in soft bands
        // light running along each thread, so the field visibly streams
        float stream = 0.55 + 0.45 * sin(u * 5.0 - t * 0.7 + i * 0.33);
        float tw = 0.75 + 0.25 * sin(t * (1.0 + 2.0 * id) * (1.0 + 1.5 * hi) + along * 0.7);
        float fade = smoothstep(0.02, 0.14, base) * smoothstep(0.98, 0.86, base);
        float a = clamp(core, 0.0, 1.0) * mix(0.5, 1.0, dotOn) * band * tw * fade * stream;
        ink = max(ink, a * (1.05 + 0.7 * clamp(slope, 0.0, 1.0) + 0.6 * wake));
        crest = max(crest, a * clamp(slope * 0.9 + 0.5 * stream - 0.2 + 0.6 * hi * step(0.75, id) + wake, 0.0, 1.0));
    }
    // soft haze between threads so the field reads as cloth, not lines
    float haze = 0.06 * (0.5 + 0.5 * sin(v * 18.0 + u * 4.0 + t * 0.2));
    ink = max(ink, haze * smoothstep(0.05, 0.3, v) * smoothstep(0.95, 0.7, v));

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
