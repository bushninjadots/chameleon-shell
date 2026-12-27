#version 440
#extension GL_GOOGLE_include_directive : require
// inkform-letter.frag — one letter off the screen on its way into the query (modules/launcher/InkformLetter.qml): only its own
// marks show, sharp also when it has grown, and it turns into ink. As a hole it is the bare paper where the letter was.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float soaked;
    float holeOn;
    vec4 place;     // the letter in the picture, 0..1; the item is half as large again
    vec4 ink;
    vec4 tint;
    vec4 paper;     // the colour it was written on
};
layout(binding = 1) uniform sampler2D shot;
#include "ink-soak.glsl"

void main() {
    vec2 at = (qt_TexCoord0 * 1.5 - 0.25), uv = place.xy + at * place.zw;
    vec3 c = textureLod(shot, uv, 0.0).rgb;
    // the strongest mark in it is the full colour of the letter
    vec3 full = paper.rgb; float most = 0.0;
    for (int i = 0; i < 25; i++) {
        vec3 k = textureLod(shot, place.xy + (vec2(mod(float(i), 5.0), floor(float(i) / 5.0)) + 0.5) / 5.0 * place.zw, 0.0).rgb;
        float d = distance(k, paper.rgb);
        if (d > most) { most = d; full = k; }
    }
    // its neighbours in the word stay where they are
    vec2 px = 0.09 + vec2(0.0, 0.05), in_ = smoothstep(-px, vec2(0.0), at) * smoothstep(-px, vec2(0.0), 1.0 - at);
    float d = distance(c, paper.rgb) / max(most, 0.05), only = in_.x * in_.y;
    if (holeOn > 0.5) {
        float a = smoothstep(0.03, 0.15, d) * only * qt_Opacity;
        fragColor = vec4(paper.rgb * a, a);
        return;
    }
    float a = mix(clamp(d, 0.0, 1.0), smoothstep(0.34, 0.62, d), soaked) * only * qt_Opacity;
    // on the way it shows the accent, so that the eye finds it among all the other writing
    vec3 col = mix(mix(full, soakInk(full, ink.rgb, tint.rgb), soaked), tint.rgb, 0.85 * smoothstep(0.0, 0.12, soaked) * (1.0 - smoothstep(0.75, 1.0, soaked)));
    fragColor = vec4(col * a, a);
}
