#version 440
// canvas-grid.frag — Adaptive multi-level spatial dot-grid backdrop + radial glow & vignette for Workspace Canvas.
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
};

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 frag = qt_TexCoord0 * size;
    vec2 world = (frag - size * 0.5) / max(zoom, 0.05) + cam;

    // Pick grid spacing so screen step stays comfortably between 24 and 96 px
    float stepW = 40.0;
    float z = max(zoom, 0.05);
    if (stepW * z < 24.0) stepW *= 4.0;
    if (stepW * z < 24.0) stepW *= 4.0;
    if (stepW * z > 96.0) stepW *= 0.25;
    if (stepW * z > 96.0) stepW *= 0.25;

    float sPx = stepW * z;
    float fade = clamp((sPx - 24.0) / 40.0, 0.0, 1.0);

    vec2 cellMin = abs(mod(world + stepW * 0.5, stepW) - stepW * 0.5) * z;
    float dMinor = length(cellMin);
    float minorDot = (1.0 - smoothstep(0.75, 1.55, dMinor)) * 0.16 * fade;

    float bigStep = stepW * 4.0;
    vec2 cellMaj = abs(mod(world + bigStep * 0.5, bigStep) - bigStep * 0.5) * z;
    float dMajor = length(cellMaj);
    float majorDot = (1.0 - smoothstep(1.0, 2.0, dMajor)) * 0.32;

    // Center ambient accent glow + soft edge vignette
    vec2 ndc = (qt_TexCoord0 - vec2(0.5)) * vec2(size.x / max(size.y, 1.0), 1.0);
    float dist = length(ndc);
    float centerGlow = exp(-dist * dist * 3.8) * glowStrength;
    float vignette = smoothstep(0.42, 0.96, length(qt_TexCoord0 - vec2(0.5))) * 0.38;

    vec3 bg = mix(baseColor.rgb, accentColor.rgb, clamp(centerGlow, 0.0, 0.25));
    bg *= (1.0 - vignette);
    float dotMask = clamp(max(minorDot, majorDot), 0.0, 1.0);
    vec3 col = mix(bg, dotColor.rgb, dotMask);

    float outAlpha = clamp(baseColor.a + vignette * 0.22, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * outAlpha, outAlpha);
}
