#version 440
// text-shade.frag — a soft shade that follows the letters (components/TextShade.qml). It reads only how covered the item is
// around a pixel, and draws the shade colour there: strong against a letter, gone a few pixels away, so no box ever shows.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float strength;
    float reach;     // px
    float lift;
    vec2 size;       // px
    vec4 shade;
};
layout(binding = 1) uniform sampler2D source;

void main() {
    // a soft blur of the cover: 48 taps on a sunflower spiral, the same distance apart, so neither rings nor steps show
    vec2 px = reach / size;
    float sum = 0.0, all = 0.0;
    for (int i = 0; i < 48; i++) {
        float r = sqrt((float(i) + 0.5) / 48.0), a = 2.39996323 * float(i), w = exp(-3.2 * r * r);
        sum += w * texture(source, qt_TexCoord0 + vec2(cos(a), sin(a)) * r * px).a;
        all += w;
    }
    // thin letters cover little: lift the blur so that it is nearly full between them and still ends softly
    float c = sum / all, a = (1.0 - exp(-c * lift)) * smoothstep(0.0, 0.035, c) * strength * qt_Opacity;
    fragColor = vec4(shade.rgb * a, a);
}
