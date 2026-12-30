#version 440
// shadow-lamp.frag — the mouse as a lamp on a dark wallpaper (components/ShadowLamp.qml): it brings out what the wallpaper has
// there. Its alpha is its brightest channel, so that it adds light and never washes out what is under it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 view;       // this item on the display: x, y, width, height, 0..1
    vec4 glow;       // the wallpaper's hue
};
layout(binding = 1) uniform sampler2D wall;
float grain(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5; }

void main() {
    vec2 q = qt_TexCoord0 * 2.0 - 1.0;
    float r = dot(q, q), pool = exp(-3.4 * r) * smoothstep(1.0, 0.55, r);
    vec3 light = texture(wall, view.xy + qt_TexCoord0 * view.zw).rgb * pool * 1.15 + glow.rgb * pool * 0.055;
    light = max(light + grain(gl_FragCoord.xy) / 255.0 * step(0.002, pool), 0.0) * qt_Opacity;
    light = min(light, 0.9);
    fragColor = vec4(light, max(light.r, max(light.g, light.b)));
}
