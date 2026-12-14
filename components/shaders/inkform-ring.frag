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
    vec2 mouseVel;
    float glyphMode;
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

float shapeScale(int k, float a, float t) {
    if (k == 1) return 1.0;
    if (k == 2) return 1.0 + 0.048 * cos(2.0 * a + t * 0.24);
    if (k == 3) return 0.96 + 0.088 * cos(3.0 * a - t * 0.26) - 0.025 * cos(6.0 * a + t * 0.14);
    if (k == 4) return 0.85 + 0.20 * clamp(a / 6.28318530718, 0.0, 1.0);
    return 1.0;
}

float shapeGap(int k, float a, float t, float ptrBias, float wake) {
    if (k == 1) return 0.88 + 0.12 * sin(2.0 * a + t * 0.28);
    if (k == 2) {
        float ae = mod(a + t * 0.16, 3.14159265359);
        return smoothstep(0.10, 0.44, ae) * (1.0 - smoothstep(2.70, 3.04, ae));
    }
    if (k == 3) return 0.86 + 0.14 * sin(3.0 * a - t * 0.22);
    if (k == 4) return smoothstep(0.05, 0.36, a) * (1.0 - smoothstep(5.82, 6.24, a));
    float ac = mod(a - ptrBias * wake * 0.45 + 6.28318530718, 6.28318530718);
    return smoothstep(0.10, 0.62 + 0.22 * wake, ac) * (1.0 - smoothstep(5.60 - 0.22 * wake, 6.18, ac));
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;

    float R = max(ringRadius, 36.0);

    // Fluid pointer wake: velocity-aligned sweep + trailing eddy curl + wider proximity sensing
    vec2 md = px - mousePos;
    float mDist = length(md);
    vec2 mv = clamp(mouseVel, vec2(-32.0), vec2(32.0));
    float mvNorm = clamp(length(mv) / 14.0, 0.0, 1.0);
    float wakeR = clamp(R * 1.28, 36.0, 158.0);
    float wake = exp(-pow(mDist / wakeR, 2.0)) * clamp(mouseStrength, 0.0, 1.0);
    float wakeWide = exp(-pow(mDist / (wakeR * 1.45), 2.0)) * clamp(mouseStrength, 0.0, 1.0);
    vec2 tang = mDist > 0.5 ? vec2(-md.y, md.x) / mDist : vec2(0.0, 1.0);
    vec2 samplePx = px - md * (0.48 * wake) - mv * (0.95 * wakeWide) + tang * (11.0 * wake * (0.55 + 0.85 * mvNorm) * sin(time * 1.45 + mDist * 0.055));

    vec2 rel = samplePx - ringCenter;
    vec2 erel = vec2(rel.x, rel.y / 0.94);
    float r = length(erel);
    float a = atan(erel.y, erel.x);
    if (a < 0.0) a += 6.28318530718;

    float ptrBias = sin(atan(mousePos.y - ringCenter.y, mousePos.x - ringCenter.x));
    float shapeR = 1.0;
    float gap = 1.0;
    if (glyphMode < 0.5) {
        float ph = mod(time * 0.085 + wake * 0.12 + mvNorm * 0.18, 5.0);
        int i0 = int(floor(ph));
        int i1 = (i0 + 1) % 5;
        float bm = smoothstep(0.15, 0.85, fract(ph));
        shapeR = mix(shapeScale(i0, a, time), shapeScale(i1, a, time), bm);
        gap = mix(shapeGap(i0, a, time, ptrBias, wake), shapeGap(i1, a, time, ptrBias, wake), bm);
    } else {
        int gi = clamp(int(round(glyphMode)) - 1, 0, 4);
        shapeR = shapeScale(gi, a, time);
        gap = shapeGap(gi, a, time, ptrBias, wake);
    }
    float density = 0.62 + 0.34 * sin(a * 3.0 + 1.0) + 0.10 * sin(a * 11.0 - time * 0.14);
    float bandWidth = max(0.050, 0.070 + 0.14 * density);
    float contour0 = shapeR * ringContour(a, 0.0, time);
    float lane = clamp((r / R - contour0) / bandWidth, -2.5, 2.5);
    float targetR = R * shapeR * ringContour(a, lane, time);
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
    float droplets = step(0.958 - wake * 0.055, speckA) * outerBand * 0.68;

    float ringInk = gap * clamp(mist * 0.44 + coreStroke * 0.94 + filament * 0.60 + outerPull + radialStrands + droplets + wake * mist * (0.28 + 0.22 * mvNorm), 0.0, 1.0) * clamp(ringAlpha, 0.0, 1.0);

    // Calm Matugen prismatic blend + outward radial background pigment suction
    float pMix = 0.5 + 0.5 * sin(a * 2.0 + time * 0.28 + swirl * 2.0);
    float tMix = 0.5 + 0.5 * cos(a * 3.0 - time * 0.22);
    vec3 prism = mix(mix(primaryColor.rgb, secondaryColor.rgb, pMix), tertiaryColor.rgb, tMix * 0.48);
    vec3 ringTone = mix(inkColor.rgb, prism, 0.48 + 0.28 * smoothstep(0.32, 0.78, swirl));
    ringTone = mix(ringTone, mix(inkColor.rgb, primaryColor.rgb, 0.72), clamp(wake * (0.45 + 0.30 * mvNorm), 0.0, 0.88));

    float bgMix = clamp(hasBgTex, 0.0, 1.0);
    vec3 bgPigment = prism;
    if (bgMix > 0.05) {
        vec2 outDir = r > 1.0 ? (rel / r) : vec2(1.0, 0.0);
        vec2 drawUv = clamp(qt_TexCoord0 + outDir * (0.055 + 0.065 * swirl) + (warp - vec2(0.5)) * 0.045, vec2(0.01), vec2(0.99));
        vec3 bgRaw = texture(bgTex, drawUv).rgb;
        bgPigment = mix(bgRaw, max(bgRaw, vec3(0.22)), 0.28);
        ringTone = mix(ringTone, mix(bgPigment, inkColor.rgb, 0.24), 0.58 * bgMix);
    }

    float edgeX = smoothstep(0.0, 0.08, qt_TexCoord0.x) * smoothstep(1.0, 0.92, qt_TexCoord0.x);
    float edgeY = smoothstep(0.0, 0.09, qt_TexCoord0.y) * smoothstep(1.0, 0.91, qt_TexCoord0.y);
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
