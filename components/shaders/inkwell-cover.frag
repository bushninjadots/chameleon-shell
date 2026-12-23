#version 440
// inkwell-cover.frag — a picture in the music player (modules/inkwell). dots 0: a round cover. dots > 0: that many grains
// across, square (InkwellArt lays them down once, for the "always ink" and "theme ink" covers).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 inkA;         // the theme's ink, and the floor and the light it runs between
    vec4 floorCol;
    vec4 textCol;
    vec2 crop;         // the part of the picture that is shown: 1 on its short side
    float qt_Opacity;
    float side;        // px
    float dots;
    float themed;
};
layout(binding = 1) uniform sampler2D cover;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec3 look(vec2 u) { return texture(cover, (u - 0.5) * crop + 0.5).rgb; }

void main() {
    if (dots < 0.5) {
        float a = clamp((0.5 - length(qt_TexCoord0 - 0.5)) * side + 0.5, 0.0, 1.0) * qt_Opacity;
        fragColor = vec4(look(qt_TexCoord0) * a, a);
        return;
    }
    vec3 c = floorCol.rgb;
    vec2 g = qt_TexCoord0 * dots, cell = floor(g);
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
        vec2 q = cell + vec2(i, j), at = q + 0.5 + (vec2(h(q), h(q + 7.3)) - 0.5) * 0.7;
        vec3 s = look(clamp(at / dots, 0.0, 1.0));
        float l = dot(s, vec3(0.299, 0.587, 0.114));
        s = mix(s, l < 0.5 ? mix(floorCol.rgb, inkA.rgb, l * 2.0) : mix(inkA.rgb, textCol.rgb, l * 2.0 - 1.0), themed);
        c = mix(c, s, clamp((mix(0.48, 0.72, l) - length(g - at)) * side / dots + 0.5, 0.0, 1.0));
    }
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
