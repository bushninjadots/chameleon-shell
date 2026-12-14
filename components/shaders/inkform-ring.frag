#version 440
// inkform-ring.frag — GPU Arrival circular living-ink ring: poised, calm contour that
// draws live background wallpaper pigment & inward radial strands directly into the C-arc.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    vec2 ringCenter;
    float ringRadius;
    float time;
    float ringAlpha;
    float mouseStrength;
    vec2 mousePos;
    vec4 baseColor;
    vec4 inkColor;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
    float hasBgTex;
};
layout(binding = 1) uniform sampler2D bgTex;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.54;
    for (int i = 0; i < 4; i++) {
        v += a * vnoise(p);
        p = p * 2.09 + vec2(13.7, 7.9);
        a *= 0.5;
    }
    return v;
}

float ringContour(float a, float lane, float t) {
    return 1.0
        + 0.008 * sin(t * 0.24)
        + 0.024 * sin(3.0 * a + 0.8 + t * 0.13)
        + 0.020 * sin(5.0 * a + 2.0 - t * 0.10)
        + 0.011 * cos(9.0 * a + t * 0.18)
        + (0.016 + 0.009 * sin(4.0 * a)) * sin(7.0 * a + lane * 3.0 + t * 0.28)
        + 0.009 * sin(13.0 * a + lane * 4.0 - t * 0.15);
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;

    float R = max(ringRadius, 36.0);

    // Pointer wake displacement: orb-scaled parting + subtle tangential curl under cursor
    vec2 md = px - mousePos;
    float mDist = length(md);
    float wakeR = clamp(R * 0.95, 28.0, 118.0);
    float wake = exp(-pow(mDist / wakeR, 2.0)) * clamp(mouseStrength, 0.0, 1.0);
    vec2 tang = mDist > 0.5 ? vec2(-md.y, md.x) / mDist : vec2(0.0, 1.0);
    vec2 samplePx = px - md * (0.42 * wake) + tang * (10.0 * wake * sin(time * 1.4 + mDist * 0.06));

    vec2 rel = samplePx - ringCenter;
    vec2 erel = vec2(rel.x, rel.y / 0.94);
    float r = length(erel);
    float a = atan(erel.y, erel.x);
    if (a < 0.0) a += 6.28318530718;

    // Calm open Arrival C crescent (gap facing right around angle 0 toward formed glyph + results)
    float gap = smoothstep(0.10, 0.62, a) * (1.0 - smoothstep(5.60, 6.18, a));
    float density = 0.62 + 0.34 * sin(a * 3.0 + 1.0) + 0.10 * sin(a * 11.0 - time * 0.14);
    float bandWidth = max(0.050, 0.070 + 0.14 * density);
    float lane = clamp((r / R - ringContour(a, 0.0, time)) / bandWidth, -2.5, 2.5);
    float targetR = R * ringContour(a, lane, time);
    float distR = abs(r - targetR);
    float halfW = R * bandWidth;

    vec2 uv = vec2(a * 4.2, lane * 2.1);
    vec2 warp = vec2(fbm(uv + vec2(time * 0.08, -time * 0.10)), fbm(uv + vec2(4.7 - time * 0.05, 2.1 + time * 0.06)));
    float swirl = fbm(uv + 1.8 * warp + vec2(time * 0.13, -time * 0.05));
    float fine = fbm(vec2(a * 15.0 - time * 0.14, lane * 6.5 + 1.3 * swirl));

    float mist = exp(-pow(distR / max(halfW * 1.15, 1.0), 2.0));
    float coreStroke = exp(-pow(distR / max(halfW * 0.62, 1.0), 2.0)) * smoothstep(0.16, 0.60, swirl);
    float filament = exp(-pow(distR / max(halfW * 0.94, 1.0), 2.0)) * smoothstep(0.24, 0.68, fine);
    float outerPull = exp(-pow(max(0.0, r - targetR) / max(halfW * 2.5, 1.0), 2.0)) * smoothstep(0.26, 0.72, swirl) * 0.25;
    float radialStrands = step(targetR, r)
                        * exp(-pow((r - targetR) / max(halfW * 3.4, 1.0), 2.0))
                        * smoothstep(0.38, 0.76, fbm(vec2(a * 28.0, (r / R) * 4.2 + time * 0.30)))
                        * 0.30 * clamp(hasBgTex, 0.0, 1.0);

    float speckA = hash21(floor((samplePx + vec2(sin(time * 0.16 + a) * 6.0, cos(time * 0.14 - a) * 5.0)) * 0.55));
    float outerBand = exp(-pow((distR - halfW * 0.72) / max(halfW * 0.98, 1.0), 2.0));
    float droplets = step(0.958, speckA) * outerBand * 0.64;

    float ringInk = gap * clamp(mist * 0.44 + coreStroke * 0.94 + filament * 0.60 + outerPull + radialStrands + droplets + wake * mist * 0.24, 0.0, 1.0) * clamp(ringAlpha, 0.0, 1.0);

    // Calm Matugen prismatic blend + outward radial background pigment suction
    float pMix = 0.5 + 0.5 * sin(a * 2.0 + time * 0.28 + swirl * 2.0);
    float tMix = 0.5 + 0.5 * cos(a * 3.0 - time * 0.22);
    vec3 prism = mix(mix(primaryColor.rgb, secondaryColor.rgb, pMix), tertiaryColor.rgb, tMix * 0.48);
    vec3 ringTone = mix(inkColor.rgb, prism, 0.48 + 0.28 * smoothstep(0.32, 0.78, swirl));
    ringTone = mix(ringTone, mix(inkColor.rgb, primaryColor.rgb, 0.65), wake * 0.42);

    float bgMix = clamp(hasBgTex, 0.0, 1.0);
    vec3 bgPigment = prism;
    if (bgMix > 0.05) {
        vec2 outDir = r > 1.0 ? (rel / r) : vec2(1.0, 0.0);
        vec2 drawUv = clamp(qt_TexCoord0 + outDir * (0.055 + 0.065 * swirl) + (warp - vec2(0.5)) * 0.045, vec2(0.01), vec2(0.99));
        vec3 bgRaw = texture(bgTex, drawUv).rgb;
        bgPigment = mix(bgRaw, max(bgRaw, vec3(0.22)), 0.28);
        ringTone = mix(ringTone, mix(bgPigment, inkColor.rgb, 0.24), 0.58 * bgMix);
    }

    float edgeX = smoothstep(0.0, 0.14, qt_TexCoord0.x) * smoothstep(1.0, 0.86, qt_TexCoord0.x);
    float edgeY = smoothstep(0.0, 0.16, qt_TexCoord0.y) * smoothstep(1.0, 0.84, qt_TexCoord0.y);
    float edgeFade = edgeX * edgeY;

    vec2 rDiff = (px - ringCenter) / max(R * 2.15, 1.0);
    float focusGlow = exp(-dot(rDiff, rDiff) * 1.45);
    vec2 lDiff = (px - vec2(size.x * 0.76, size.y * 0.50)) / max(size * vec2(0.24, 0.38), vec2(1.0));
    float listGlow = exp(-dot(lDiff, lDiff) * 1.25) * 0.85;
    float halo = clamp(max(focusGlow, listGlow), 0.0, 1.0) * edgeFade;

    vec3 haloColor = mix(prism, bgPigment, 0.42 * bgMix);
    vec3 bg = mix(baseColor.rgb, haloColor, clamp(focusGlow * 0.14 * edgeFade, 0.0, 0.20));
    float inkMask = clamp(ringInk * edgeFade, 0.0, 0.96);
    vec3 col = mix(bg, ringTone, inkMask);
    float haloA = halo * clamp(baseColor.a * 1.25, 0.16, 0.56);
    float outAlpha = clamp(max(haloA, inkMask * 0.95), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * outAlpha, outAlpha);
}
