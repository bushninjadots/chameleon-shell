// news-light.glsl — what the lights of the news pop-up share (modules/news): the voice in eight bands from low to high, and noise.
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float flip;          // 1: a bottom bar, everything hangs upwards
    vec2 box;            // px
    vec4 mood;           // loudness 0..1, time, how far it is open 0..1, 1: on a light surface
    vec4 more;           // Split: half the width of the crack. Eclipse: the edge it hangs from (y), how far the story is
    vec4 bandsA;
    vec4 bandsB;
    vec4 inkA;
    vec4 inkB;
    vec4 glass;          // the bar's own colour
};
float band(float i) {
    vec4 v = i < 4.0 ? bandsA : bandsB;
    float k = mod(i, 4.0);
    return k < 0.5 ? v.x : k < 1.5 ? v.y : k < 2.5 ? v.z : v.w;
}
float level(float x) {
    float f = clamp(x, 0.0, 1.0) * 7.0, i = min(floor(f), 6.0);
    return mix(band(i), band(i + 1.0), smoothstep(0.0, 1.0, f - i));
}
float h2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
