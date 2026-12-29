#version 440
// skin-matte — the bars and widgets of one picture over another wallpaper: what differs from the wallpaper it was taken
// over stays, the rest becomes the other one (modules/skins/SkinPicture.qml). Only for looking at a mix before you keep it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 dot1;          // one pixel
};
layout(binding = 1) uniform sampler2D pic;
layout(binding = 2) uniform sampler2D its;
layout(binding = 3) uniform sampler2D wall;
layout(binding = 4) uniform sampler2D panels;

// how much a point differs from the wallpaper it lay on: the mean of a small neighbourhood, because a wallpaper scaled a
// little differently differs in single points along its edges
vec3 off(vec2 uv) {
    vec3 d = (texture(pic, uv).rgb - texture(its, uv).rgb) * 2.0;
    for (int i = 0; i < 8; i++) { float w = float(i) * 0.7853982; vec2 at = uv + vec2(cos(w), sin(w)) * dot1 * 1.6; d += texture(pic, at).rgb - texture(its, at).rgb; }
    return d / 10.0;
}
float most(vec3 v) { v = abs(v); return max(v.r, max(v.g, v.b)); }
void main() {
    vec2 uv = qt_TexCoord0;
    vec3 mine = texture(pic, uv).rgb, under = texture(its, uv).rgb, other = texture(wall, uv).rgb;
    vec2 glass = texture(panels, uv).rg;
    float own = smoothstep(0.022, 0.07, most(off(uv)));
    // a letter or a line on the bare wallpaper brings only its difference: no edge of the old wallpaper around it
    float strong = smoothstep(0.06, 0.24, most(mine - under));
    vec3 col = mix(other, mix(clamp(other + mine - under, 0.0, 1.0), mine, strong), own);
    // in a bar, what lies close to its letters and lines is its glass
    float near = 0.0;
    if (glass.g > 0.0) for (int i = 0; i < 24; i++) {
        float w = float(i) * 0.7853982 + float(i / 8) * 0.39, r = float(i / 8 + 1) * 3.0;
        vec2 at = uv + vec2(cos(w), sin(w)) * dot1 * r;
        near += smoothstep(0.03, 0.10, most(texture(pic, at).rgb - texture(its, at).rgb));
    }
    col = mix(col, mine, max(glass.r, glass.g * smoothstep(1.5, 5.0, near)));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
