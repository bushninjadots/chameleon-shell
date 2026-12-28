#version 440
// news-edge.frag — "Talking edge", a look of the news pop-up (modules/news/NewsEdge.qml): an edge of the bar that the voice shakes.
// The sound starts in the middle and runs outwards. It only pushes away from the bar, so the bar's own line stays covered.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float flip;          // 1: a bottom bar
    vec2 box;            // px
    vec4 mood;           // loudness, time, how far it is open, height of a full wave (px)
    vec4 span;           // the edge's y; from the middle: where the wave starts and ends (px); 1: it runs along the frame and fades
    vec4 glass;          // what the wave is made of (no alpha: only the line)
    vec4 line;
    vec4 inkA;
    vec4 inkB;
    mat4 past0;          // the last 0.7 s, newest first: a column is one moment, in four bands
    mat4 past1;
    mat4 past2;
    mat4 past3;
};

vec4 moment(float i) {
    float g = floor(i / 4.0), k = i - g * 4.0;
    mat4 m = g < 0.5 ? past0 : g < 1.5 ? past1 : g < 2.5 ? past2 : past3;
    return k < 0.5 ? m[0] : k < 1.5 ? m[1] : k < 2.5 ? m[2] : m[3];
}
vec4 heard(float dx) {      // sound runs 760 px a second here
    float f = clamp(dx / 760.0 / 0.7 * 15.0, 0.0, 14.999), i = floor(f);
    return mix(moment(i), moment(i + 1.0), f - i);
}
float fade(float dx) {
    float u = (dx - span.y) / max(1.0, span.z - span.y);
    if (u >= 1.0 || u < 0.0) return 0.0;
    return span.w > 0.5 ? pow(1.0 - u, 1.6) * smoothstep(0.0, 18.0, dx - span.y) : pow(1.0 - u * u, 1.2);
}
float wave(float x) {
    float dx = sqrt(x * x + 16.0);
    vec4 v = heard(dx), k = vec4(0.0, 1.0, 2.0, 3.0);
    vec4 s = v * sin(dx * (0.055 + k * 0.052) - mood.y * (15.0 + k * 6.0) + k * 1.7) * (1.0 - k * 0.17);
    float h = 0.5 * (s.x + s.y + s.z + s.w + dot(v, 1.0 - k * 0.17));
    return h * 1.25 * fade(abs(x)) * mood.w * mood.z;      // as high as the troughs are deep, so they only touch the edge
}

void main() {
    float x = qt_TexCoord0.x * box.x - box.x * 0.5, y = mix(qt_TexCoord0.y, 1.0 - qt_TexCoord0.y, flip) * box.y - span.x;
    float m = fade(abs(x));
    if (m <= 0.0) { fragColor = vec4(0.0); return; }
    float h = wave(x), slope = wave(x + 0.5) - wave(x - 0.5), d = (y - h) / sqrt(1.0 + slope * slope);
    float loud = span.w > 0.5 ? dot(heard(abs(x)), vec4(0.35, 0.3, 0.2, 0.15)) * m : mood.x;
    float lit = clamp(0.25 + 1.2 * loud, 0.0, 1.0) * mood.z * (span.w > 0.5 ? min(1.0, m * 1.5) : smoothstep(0.0, 0.45, m));
    float wide = 1.0 + 0.5 * loud, a = abs(d);
    float glow = lit * (smoothstep(0.75 * wide + 0.5, 0.75 * wide - 0.5, a) + 0.38 * exp(-a / (1.6 * wide)) + 0.20 * exp(-a / (4.0 * wide)));
    vec3 ink = mix(inkA.rgb, inkB.rgb, clamp(loud * 0.7, 0.0, 1.0));
    float body = smoothstep(0.5, -0.5, d) * smoothstep(-1.6, -0.6, y) * glass.a * smoothstep(0.0, 0.6, h);
    vec4 o = vec4(glass.rgb * body, body);
    float own = smoothstep(1.0, 0.0, a) * line.a * smoothstep(0.2, 0.9, h) * step(0.01, glass.a);
    o = mix(o, vec4(line.rgb, 1.0), own);
    glow = clamp(glow, 0.0, 1.0);
    o = mix(o, vec4(ink, 1.0), glow);
    fragColor = o * qt_Opacity;
}
