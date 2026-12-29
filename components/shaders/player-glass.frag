#version 440
// player-glass.frag — the music player's Glass look (modules/music/LookGlass.qml): the cover fills the window behind ribbed
// glass, and the song slides the glass away. The loud parts of the song bend the picture most.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float unit;          // px of the screen in one of the design's units
    float edge;          // the glass begins here, px of the screen
    float held;          // 0..1, the hand is on it
    vec2 box;            // px of the screen
    vec2 dim;            // it gets darker from here to there, for the words: px of the screen
    float down;          // 1: downwards (a narrow window), 0: to the right
    vec4 light;
    vec4 ground;
};
layout(binding = 1) uniform sampler2D cover;
layout(binding = 2) uniform sampler2D song;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 pic(vec2 s) {
    vec2 q = abs(vec2(0.5) + (s - box * 0.5) / max(box.x, box.y));
    return textureLod(cover, 1.0 - abs(1.0 - q), 0.0).rgb;
}
void main() {
    vec2 s = qt_TexCoord0 * box;
    float dark = mix(0.92, 0.30, smoothstep(dim.x, dim.y, down > 0.5 ? s.y : s.x)), rib = 38.0 * unit, g = s.x - edge;
    vec3 c;
    if (g < 0.0) c = pic(s) * (1.0 - 0.55 * exp(g / (26.0 * unit)));
    else {
        float id = floor(g / rib), l = (g / rib - id) * 2.0 - 1.0, at = edge + (id + 0.5) * rib;
        float L = texture(song, vec2(clamp(at / box.x, 0.0, 1.0), 0.5)).r;
        float bend = l * (0.55 + 2.2 * l * l) * rib * (1.0 + L * 4.2);
        vec3 a = vec3(0.0);
        for (int k = 0; k < 5; k++) {
            float o = float(k) - 2.0;
            a += pic(vec2(at - bend + o * (2.0 + L * 7.0) * unit, s.y + o * L * 5.0 * unit));
        }
        c = a / 5.0;
        c = mix(c, vec3(pic(vec2(at - bend * 1.05, s.y)).r, c.g, pic(vec2(at - bend * 0.95, s.y)).b), 0.5);
        c *= 0.80 - 0.50 * pow(abs(l), 6.0);
        float shine = exp(-pow((l + 0.52) / 0.10, 2.0)) * 0.10 + exp(-pow((l - 0.72) / 0.05, 2.0)) * 0.045;
        c += mix(vec3(1.0), light.rgb, 0.4) * shine * (0.35 + dot(c, vec3(0.4)) * 1.6) * smoothstep(1.2, -0.1, qt_TexCoord0.y);
        c += mix(vec3(1.0), light.rgb, 0.3) * exp(-g / (5.0 * unit)) * (0.16 + 0.10 * held);
    }
    c += vec3(0.68 + 0.3 * held) * exp(-g * g / 1.2);
    c *= dark;
    c = mix(c, c * c * 1.2 + ground.rgb * 0.4, 0.25);
    c += (hash(s) - 0.5) * 0.012;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
