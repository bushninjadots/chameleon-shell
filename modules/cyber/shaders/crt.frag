#version 440
// crt.frag — Neon Noir CRT overlay (modules/cyber/CrtLayer.qml): scanlines (1 dark px every `period` px, 32 %),
// an elliptic vignette (130 % × 110 %, clear to 55 %, 75 % dark at the corners) and a faint accent glow at the rim.
// Output is premultiplied; qt_Opacity carries the CRT intensity.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 glow;
    float period;
    vec2 px;
};
void main() {
    vec2 uv = qt_TexCoord0;
    float y = uv.y * px.y;
    float line = mod(floor(y), max(period, 1.0)) < 1.0 ? 0.32 : 0.0;
    vec2 d = (uv - 0.5) / vec2(0.65, 0.55);
    float r = length(d);
    float vig = smoothstep(0.55, 1.0, r) * 0.75;
    float rim = smoothstep(0.7, 1.05, r) * (1.0 - smoothstep(1.05, 1.4, r)) * 0.08;
    float a = 1.0 - (1.0 - line) * (1.0 - vig);
    vec3 c = glow.rgb * rim;
    float alpha = clamp(a + rim, 0.0, 1.0);
    fragColor = vec4(c, alpha) * qt_Opacity;
}
