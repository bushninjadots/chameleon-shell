#version 440
// canvas-grid.frag — Adaptive dense living-ink mesh, subtle Matugen aura & proportional cursor wake.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    vec2 cam;
    float zoom;
    float glowStrength;
    vec4 baseColor;
    vec4 accentColor;
    vec4 dotColor;
    float time;
    float inkStrength;
    float mouseStrength;
    float focusAlpha;
    vec2 mousePos;
    vec2 focusPos;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
};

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
    for (int i = 0; i < 3; i++) {
        v += a * vnoise(p);
        p = p * 2.09 + vec2(13.7, 7.9);
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 frag = qt_TexCoord0 * size;
    float inkAmt = clamp(inkStrength, 0.0, 1.0);

    // Singularity-free fluid lens cursor wake so mesh lines gently swell around pointer
    vec2 md = frag - mousePos;
    float mDist = length(md);
    float wake = exp(-pow(mDist / 320.0, 2.0)) * clamp(mouseStrength, 0.0, 1.0) * inkAmt;
    float wakeCore = exp(-pow(mDist / 150.0, 2.0)) * clamp(mouseStrength, 0.0, 1.0) * inkAmt;
    float ripple = 0.5 + 0.5 * sin(mDist * 0.040 - time * 3.0);
    vec2 sampleFrag = frag - md * (0.14 * wake);
    vec2 world = (sampleFrag - size * 0.5) / max(zoom, 0.05) + cam;

    // Subtle glowing Matugen living-ink aura around focused workspace
    vec2 fDiff = (sampleFrag - focusPos) / max(size.y * 0.66, 1.0);
    vec2 flowUv = fDiff * 2.0 + vec2(time * 0.14, -time * 0.11);
    float swirl = fbm(flowUv + 1.3 * vec2(fbm(flowUv + vec2(3.1, 1.7)), fbm(flowUv + vec2(5.4, 8.2))));
    float breath = 1.0 + 0.09 * sin(time * 0.72 + swirl * 3.5);
    float focusHalo = exp(-dot(fDiff, fDiff) * (1.10 / breath))
                    * (0.64 + 0.36 * smoothstep(0.22, 0.76, swirl))
                    * clamp(focusAlpha, 0.0, 1.0) * inkAmt;

    // Denser 24px adaptive grid (clamped 16..48px on screen)
    float stepW = 24.0;
    float z = max(zoom, 0.05);
    if (stepW * z < 16.0) stepW *= 2.0;
    if (stepW * z < 16.0) stepW *= 2.0;
    if (stepW * z > 48.0) stepW *= 0.5;
    if (stepW * z > 48.0) stepW *= 0.5;
    float sPx = stepW * z;
    float fade = clamp((sPx - 12.0) / 22.0, 0.0, 1.0);

    // Subtle smooth domain warp so the dense lattice bends organically without harsh folds
    vec2 warpVec = vec2(
        fbm(world * 0.0034 + vec2(time * 0.12, 0.0)),
        fbm(world * 0.0034 - vec2(0.0, time * 0.10) + vec2(4.3, 1.9))
    ) - vec2(0.5);
    vec2 worldWarp = world + warpVec * (7.5 + wake * 7.0 + focusHalo * 5.0) * inkAmt;

    vec2 cellMin = abs(mod(worldWarp + stepW * 0.5, stepW) - stepW * 0.5) * z;
    float dMinor = length(cellMin);
    float minorDot = (1.0 - smoothstep(0.70, 1.65, dMinor)) * 0.32 * fade;
    float minorEdge = min(cellMin.x, cellMin.y);
    float minorLine = (1.0 - smoothstep(0.32, 1.05, minorEdge)) * fade;
    float minorGlow = exp(-minorEdge / 2.6) * 0.08 * fade;

    float diagDist = min(abs(cellMin.x - cellMin.y), abs((cellMin.x + cellMin.y) - sPx * 0.5)) * 0.707;
    float diagLine = (1.0 - smoothstep(0.35, 1.15, diagDist)) * 0.34 * fade;
    float diagGlow = exp(-diagDist / 2.4) * 0.06 * fade;

    float bigStep = stepW * 4.0;
    vec2 cellMaj = abs(mod(worldWarp + bigStep * 0.5, bigStep) - bigStep * 0.5) * z;
    float dMajor = length(cellMaj);
    float majorDot = (1.0 - smoothstep(0.95, 2.25, dMajor)) * 0.58;
    float majEdge = min(cellMaj.x, cellMaj.y);
    float majLine = 1.0 - smoothstep(0.45, 1.35, majEdge);
    float majGlow = exp(-majEdge / 4.0) * 0.14;

    float veins = smoothstep(0.42, 0.78, swirl) * 0.18 * inkAmt;
    float meshEnergy = clamp(0.06 * inkAmt + veins + focusHalo * 0.28 + wake * 0.44 + wakeCore * ripple * 0.16, 0.0, 0.72);
    float meshWeb = max(max(minorLine * 0.62 + minorGlow, diagLine * 0.50 + diagGlow), majLine * 0.85 + majGlow);
    float meshMask = clamp(meshWeb * meshEnergy, 0.0, 0.56);

    vec2 ndc = (qt_TexCoord0 - vec2(0.5)) * vec2(size.x / max(size.y, 1.0), 1.0);
    float dist = length(ndc);
    float centerGlow = exp(-dist * dist * 3.2) * glowStrength;
    float vignette = smoothstep(0.48, 1.02, length(qt_TexCoord0 - vec2(0.5))) * 0.22;

    float pMix = smoothstep(0.22, 0.78, fbm(flowUv * 0.85 + vec2(1.7, -2.3)));
    float tMix = smoothstep(0.24, 0.76, fbm(flowUv * 1.15 - vec2(3.9, 1.1)));
    vec3 prism = mix(mix(primaryColor.rgb, secondaryColor.rgb, pMix), tertiaryColor.rgb, tMix * 0.52);
    vec3 pointerTone = mix(prism, accentColor.rgb, 0.44);

    vec3 bg = mix(baseColor.rgb, accentColor.rgb, clamp(centerGlow, 0.0, 0.18));
    bg = mix(bg, prism, clamp(focusHalo * 0.26 + veins * 0.16, 0.0, 0.32));
    bg = mix(bg, pointerTone, clamp(wake * 0.26 + wakeCore * ripple * 0.10, 0.0, 0.30));
    bg *= (1.0 - vignette);

    float dotMask = clamp(max(minorDot, majorDot) * (0.55 + wake * 0.75 + focusHalo * 0.40), 0.0, 0.78);
    float latticeMask = clamp(max(dotMask, meshMask), 0.0, 0.62);
    vec3 litLatticeCol = mix(dotColor.rgb, mix(prism, accentColor.rgb, 0.45), clamp(0.40 * inkAmt + wake * 0.40 + focusHalo * 0.35, 0.0, 0.85));
    vec3 col = mix(bg, litLatticeCol, latticeMask);

    float outAlpha = clamp(max(baseColor.a + vignette * 0.12, latticeMask * 0.46 + focusHalo * 0.18 + wake * 0.22), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * outAlpha, outAlpha);
}
