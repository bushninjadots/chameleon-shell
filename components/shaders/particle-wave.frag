#version 440
// particle-wave.frag — SilkField: four twisting silk ribbons stippled into a crisp dot field.
// Each ribbon spans two drifting edge curves; fibres run between them, folds and top edges glow.
// Reactive inputs: pointer wake, a travelling browse kick, an apply pulse, wallpaper pigment, music (audio) and a
// sideways flow glide (workspace switches on the Silk wallpaper).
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
layout(binding = 1) uniform sampler2D bgTex;

const float DOT = 2.0;       // stipple cell in px
const float FIBRES = 26.0;   // fibres per ribbon

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

// One edge curve of ribbon i, in px. side 0 = upper edge, 1 = lower edge (phases differ -> twists).
float edgeY(float x, float i, float side, float t, vec2 size) {
    // flow glides each ribbon sideways at its own rate (near ribbons further: parallax depth)
    float u = x / max(size.x, 1.0) + flow * (0.75 + 0.18 * i);
    float base = 0.20 + i * 0.20;
    float ph = i * 1.9 + side * (1.6 + 0.4 * i);
    float bass = audio.x;
    float y = base
        + 0.115 * (1.0 + 0.55 * bass) * sin(u * (3.1 + 0.5 * i) + ph + t * (0.11 + 0.03 * i))
        + 0.045 * (1.0 + 0.35 * bass) * sin(u * (7.3 - 0.9 * i) - ph * 0.7 - t * (0.17 + 0.02 * i))
        + 0.020 * sin(u * 13.0 + ph * 1.3 + t * 0.23);
    // browse / workspace kick: a broad, soft swell that rolls across in the switch direction; kickT eases 1 -> 0, and
    // sin(pi * kickT) fades it in and out so it never pops (ribbons lag each other a little)
    float uk = x / max(size.x, 1.0);
    float kt = clamp(kickT + 0.06 * i - 0.09, 0.0, 1.0);
    float front = kickDir > 0.0 ? (1.25 - 1.5 * kt) : (-0.25 + 1.5 * kt);
    float bump = exp(-pow((uk - front) / 0.22, 2.0)) * sin(3.14159 * kt);
    y -= bump * (0.045 + 0.015 * i) * (1.0 - 0.4 * side);
    return y * size.y * (1.0 + 0.04 * pulse * sin(u * 9.0 + t));
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;

    // pointer wake: fibres part around the cursor; a fast sweep drags them along (trail behind
    // the pointer), and nearby dots catch the crest colour like light on silk
    float ms = clamp(mouseStrength, 0.0, 1.0);
    vec2 md = px - mousePos;
    float wake = exp(-dot(md, md) / (120.0 * 120.0)) * ms;
    vec2 vel = mouseVel;
    float vl = length(vel);
    if (vl > 40.0) vel *= 40.0 / vl;
    vec2 mt = md + vel * 5.0;
    float trail = exp(-dot(mt, mt) / (150.0 * 150.0)) * ms;
    float light = exp(-dot(md, md) / (95.0 * 95.0)) * ms;
    vec2 sp = px + vec2(0.0, sign(md.y + 0.001) * -26.0 * wake) - vel * 3.2 * trail;

    vec2 cell = floor(px / DOT);
    float h = hash21(cell);
    float h2 = hash21(cell + 17.31);
    // highs: tips sparkle harder and faster
    float hi = clamp(audio.z, 0.0, 1.5);
    float twinkle = (0.65 - 0.2 * hi) + (0.35 + 0.35 * hi) * sin(time * (0.8 + 2.2 * h2) * (1.0 + 1.5 * hi) + h * 40.0);

    float ink = 0.0;
    float crest = 0.0;
    for (int k = 0; k < 4; k++) {
        float i = float(k);
        float a = edgeY(sp.x, i, 0.0, time, size);
        float b = edgeY(sp.x, i, 1.0, time, size);
        float w = b - a;
        float aw = max(abs(w), 0.75);
        float lane = (sp.y - a) / (abs(w) < 0.75 ? 0.75 * sign(w + 1e-4) : w);
        if (lane < -0.05 || lane > 1.05) continue;
        // fibres: thin lines between the edges, spacing shrinks where the ribbon folds
        float f = abs(fract(lane * FIBRES + 0.5) - 0.5) * aw / FIBRES;
        float fibre = 1.0 - smoothstep(0.35, 1.25, f);
        float fold = 1.0 - smoothstep(6.0, 90.0, aw);              // twist points glow
        float edge = exp(-pow(lane / 0.10, 2.0));                  // upper edge catches light
        float body = 0.22 + 0.78 * fibre;
        float density = clamp(body * (0.42 + 0.55 * fold + 0.45 * edge) * (1.0 + 0.7 * light) * (1.0 + 0.25 * audio.x), 0.0, 1.0);
        float lit = step(1.0 - density * (0.78 + 0.20 * pulse), h);
        float weight = 0.95 - i * 0.12;                            // back ribbons fainter
        ink = max(ink, lit * weight * twinkle * (0.55 + 0.45 * fibre));
        crest = max(crest, lit * clamp(fold * 1.1 + edge * 0.9 + 0.25 * fibre * (1.0 - i * 0.25) + 0.9 * light + 0.5 * hi * step(0.6, h2), 0.0, 1.0));
    }
    // sparse star dust between ribbons
    ink = max(ink, step(0.9975, h) * 0.35 * twinkle);

    vec3 tone = mix(bodyColor.rgb, crestColor.rgb, clamp(crest + 0.35 * pulse, 0.0, 1.0));
    if (hasBgTex > 0.5) {
        vec3 pig = texture(bgTex, clamp(qt_TexCoord0 + vec2(0.0, -0.04), vec2(0.01), vec2(0.99))).rgb;
        tone = mix(tone, max(pig, vec3(0.18)), 0.28 * (1.0 - crest));
    }

    float edgeFade = smoothstep(0.0, 0.10, qt_TexCoord0.x) * smoothstep(1.0, 0.90, qt_TexCoord0.x)
                   * smoothstep(0.0, 0.12, qt_TexCoord0.y) * smoothstep(1.0, 0.88, qt_TexCoord0.y);
    vec2 g = (px - vec2(size.x * 0.5, size.y * 0.35)) / size;
    float glow = exp(-dot(g, g) * 3.0) * (0.10 + 0.16 * pulse);

    float inkA = clamp(ink * edgeFade * (1.0 + 0.6 * pulse), 0.0, 0.95);
    vec3 bg = mix(baseColor.rgb, glowColor.rgb, glow * edgeFade);
    vec3 col = mix(bg, tone, inkA);
    float a = clamp(max(baseColor.a * edgeFade + glow * 0.5 * edgeFade, inkA), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * a, a);
}
