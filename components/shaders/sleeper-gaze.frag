#version 440
// sleeper-gaze.frag — his eyes: two white points with a faint glow, in the wallpaper's colour when he wears it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec2 res;
    vec2 eyeL;         // the two eyes, item px
    vec2 eyeR;
    float qt_Opacity;
    float lit;
    float rad;
    vec4 glint;        // the glow's colour; w: 0 pale .. 1 this colour
};

void main() {
    vec2 p = qt_TexCoord0 * res;
    float l = min(length(p - eyeL), length(p - eyeR));
    if (l > rad * 14.0) discard;
    float core = smoothstep(rad + 0.6, rad - 0.6, l);
    float o = (core + 0.30 * exp(-l / rad * 0.62) + 0.05 * exp(-l / rad * 0.20)) * lit * smoothstep(rad * 14.0, rad * 8.0, l);
    vec3 hue = mix(vec3(0.93, 0.985, 1.0), mix(glint.rgb, vec3(1.0), 0.7 * core), glint.w);
    fragColor = vec4(hue * o, core * lit) * qt_Opacity;
}
