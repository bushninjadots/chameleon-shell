#version 440
// The music in the dark room (modules/overview/room/RoomLine.qml): one thin line, its slower echo and a faint reflection.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float time; float reach;
    vec2 size; vec2 from; vec2 box; vec4 a0; vec4 a1; vec4 a2; vec4 b0; vec4 b1; vec4 b2; vec4 tone;
};
layout(binding = 1) uniform sampler2D opening;
float A(int i) { return i < 4 ? a0[i] : i < 8 ? a1[i - 4] : a2[i - 8]; }
float B(int i) { return i < 4 ? b0[i] : i < 8 ? b1[i - 4] : b2[i - 8]; }
// the bass in the middle, the high notes out at both ends, one smooth curve
vec2 swell(float x) {
    float c = (x - 0.5) * 23.0, p = sqrt(c * c + 0.5) - 0.35; vec2 s = vec2(0.0);
    for (int i = 0; i < 12; i++) { float d = (p - float(i)) / 0.95, g = exp(-d * d); s += g * vec2(A(i), B(i)); }
    return s / 1.7;
}
void main() {
    float inside = texture(opening, (from + qt_TexCoord0 * size) / box).a;      // the frame and its widgets stay in front
    if (inside <= 0.0) discard;
    vec2 u = qt_TexCoord0, px = u * size; float mid = size.y * 0.5;
    vec2 s = swell(u.x);
    float w = sin(px.x * 0.021 - time * 1.1) * 0.6 + sin(px.x * 0.0127 + time * 0.7) * 0.4;
    float w2 = sin(px.x * 0.017 - time * 0.8 + 1.7) * 0.6 + sin(px.x * 0.0101 + time * 0.5) * 0.4;
    float ends = smoothstep(0.0, 0.16, u.x) * smoothstep(1.0, 0.84, u.x);
    float y1 = mid - reach * s.x * (0.62 + 0.38 * w) * ends, y2 = mid - reach * 0.75 * s.y * (0.5 + 0.5 * w2) * ends;
    float g1 = max(1.0, length(vec2(1.0, dFdx(y1)))), g2 = max(1.0, length(vec2(1.0, dFdx(y2))));
    float l1 = 1.0 - smoothstep(0.55, 1.45, abs(px.y - y1) / g1), l2 = 1.0 - smoothstep(0.5, 1.5, abs(px.y - y2) / g2);
    float glow = exp(-abs(px.y - y1) / 16.0) * s.x;
    // its reflection, just below, as on still water
    float my = mid + (mid - y1) * 0.55 + 5.0, r = (1.0 - smoothstep(0.5, 2.6, abs(px.y - my))) * 0.20;
    float a = (l1 * (0.42 + 0.5 * s.x) + l2 * 0.16 + glow * 0.10 + r) * ends;
    fragColor = vec4(tone.rgb, 1.0) * min(a, 1.0) * qt_Opacity * inside;
}
