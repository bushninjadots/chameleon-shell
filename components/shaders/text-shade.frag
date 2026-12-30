#version 440
#extension GL_GOOGLE_include_directive : require
// text-shade.frag — a soft shade that follows the letters (components/TextShade.qml). It reads only how covered the item is
// around a pixel, and draws the shade colour there: strong against a letter, gone a few pixels away, so no box ever shows.
// With a picture of what lies behind (behindOn), the shade is made from that very colour and only as strong as the place
// needs: next to nothing on a calm ground the ink already stands out from, full where the ground is busy or near the ink.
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
    vec4 ink;
    vec4 place;      // this item in the picture behind: x, y, width, height, 0..1
    vec4 sharpPlace; // and in the sharp one
    float behindOn;
    float faint;     // what covers less than this gets no shade: a thin tint is not writing
    float parting;   // 1: the mouse parts it (shadow-part.glsl)
    float drift;
    vec2 at;         // this item's place in the global layout
    mat4 holesA;
    mat4 holesB;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D behind;
layout(binding = 3) uniform sampler2D sharp;     // the same to the pixel, to tell writing from its paper
#include "ink-soak.glsl"
#include "screen-paper.glsl"
#include "shadow-part.glsl"

vec3 ground(vec2 at, float lod) { return textureLod(behind, clamp(at, 0.002, 0.998), lod).rgb; }

void main() {
    // a soft blur of the cover: 48 taps on a sunflower spiral, the same distance apart, so neither rings nor steps show
    vec2 px = reach / size, from = qt_TexCoord0;
    float left = 1.0;
    if (parting > 0.5) {
        vec3 way = parted(at + from * size, holesA, holesB, drift);
        from -= way.xy * 0.35 / size;            // small letters: a nudge
        left = 1.0 - 0.9 * way.z;
    }
    float sum = 0.0, all = 0.0;
    for (int i = 0; i < 48; i++) {
        float r = sqrt((float(i) + 0.5) / 48.0), a = 2.39996323 * float(i), w = exp(-3.2 * r * r);
        sum += w * max(0.0, texture(source, from + vec2(cos(a), sin(a)) * r * px).a - faint) / (1.0 - faint);
        all += w;
    }
    float c = sum / all, need = 1.0, written = 0.0;
    vec3 tone = shade.rgb;
    if (behindOn > 0.5) {
        vec2 at = place.xy + qt_TexCoord0 * place.zw, d = 14.0 * place.zw / size;
        vec3 mid = ground(at, 4.0);
        float il = inkLuma(ink.rgb), worst = 1.0, lo = 1.0, hi = 0.0;
        for (int i = 0; i < 12; i++) {
            float a = 0.5235988 * float(i), l = inkLuma(ground(at + vec2(cos(a), sin(a)) * d * (0.5 + 0.5 * mod(float(i), 2.0)), 0.0));
            worst = min(worst, abs(l - il)); lo = min(lo, l); hi = max(hi, l);
        }
        need = clamp(max(1.0 - smoothstep(0.36, 0.62, worst), smoothstep(0.05, 0.17, hi - lo)), 0.0, 1.0);
        // the ground's own colour, moved towards the shade just as far as the ink needs
        tone = mix(mid, shade.rgb, 0.45 + 0.43 * need);
        need = 0.10 + 0.90 * need;
        if (c > 0.001) {                     // over other writing: its bare paper, so that only this text is left to read
            vec4 paper = paperAt(sharp, sharpPlace.xy + qt_TexCoord0 * sharpPlace.zw, 20.0 * sharpPlace.zw / size);
            written = paper.a;
            tone = mix(tone, paper.rgb, written);
            need = max(need, written);
        }
    }
    // over other text it has to cover, not only to tint
    float s = behindOn > 0.5 ? mix(strength, 0.98, need) : strength;
    // thin letters cover little: lift the blur so that it is nearly full between them and still ends softly
    float a = (1.0 - exp(-c * lift * (1.0 + 2.5 * written))) * smoothstep(0.0, 0.035, c) * s * need * left * qt_Opacity;
    fragColor = vec4(tone * a, a);
}
