#version 440
// The dark room behind the windows (modules/overview/room/RoomBackdrop.qml): the wallpaper as it is on the desktop
// (`dark` 0) or with the lights off and one cool lamp at the pointer (`dark` 1), with the music as faint smoke.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float dark; float smoke; float quiet;
    vec2 box; vec2 light; vec2 shift;
};
layout(binding = 1) uniform sampler2D wall;
layout(binding = 2) uniform sampler2D music;
layout(binding = 3) uniform sampler2D opening;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void main() {
    vec2 u = qt_TexCoord0, s = u * box;
    float inside = texture(opening, u).a;                    // the frame, its notches and widgets stay in view
    if (inside <= 0.0) discard;
    vec3 w = texture(wall, (u - 0.5) * mix(1.0, 0.92, dark) + 0.5 + shift).rgb;
    vec2 d = (u - light) * vec2(box.x / box.y, 1.0);
    float lamp = exp(-dot(d, d) * 2.2), v = 1.0 - smoothstep(0.35, 1.15, length((u - 0.5) * vec2(1.5, 1.2)));
    // a bright wallpaper is turned down further, so the windows stay the brightest thing in the room
    float lum = dot(textureLod(wall, vec2(0.5), 20.0).rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 col = w * mix(1.0, (0.34 + 0.50 * lamp) * (0.55 + 0.45 * v) * mix(1.0, 0.42, smoothstep(0.22, 0.75, lum)), dark);
    col *= 1.0 - 0.45 * quiet * dark;
    if (smoke > 0.0) {
        vec3 m = texture(music, u).rgb;
        col += mix(vec3(dot(m, vec3(0.33))), m, 0.25) * smoke * dark * (0.4 + 0.6 * v);
    }
    col += (hash(s) - 0.5) * 0.02 * dark;
    fragColor = vec4(col, 1.0) * qt_Opacity * inside;
}
