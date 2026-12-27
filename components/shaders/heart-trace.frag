#version 440
// heart-trace.frag — one line of the agents' heart monitor (modules/widgets/herdr/HeartTrace.qml): a pulse that is drawn from
// left to right by a bright point, fades behind it, and starts again. The beat's shape is also in services/herdr/HeartBeat.js.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 box;            // width, height px; line width; how far apart the beats are, px
    vec4 pulse;          // sweep 0..1, height of a beat 0..1, unevenness 0..1, seed
    vec4 ink;
    vec4 tip;            // the bright point's colour
} u;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float bump(float p, float c, float w) { float d = (p - c) / w; return exp(-d * d); }

float value(float x) {
    float t = x / u.box.w + u.pulse.w, p = fract(t);
    float strong = u.pulse.y * (1.0 - u.pulse.z * 0.55 * hash(floor(t) + floor(u.pulse.w * 7.0)));
    p = clamp(p + u.pulse.z * 0.16 * (hash(floor(t) + 3.0) - 0.5), 0.0, 1.0);
    return strong * (0.16 * bump(p, 0.2, 0.035) - 0.2 * bump(p, 0.32, 0.018) + bump(p, 0.37, 0.024) - 0.36 * bump(p, 0.425, 0.02) + 0.26 * bump(p, 0.6, 0.05));
}
float high(float x) { return u.box.y * 0.66 - value(x) * u.box.y * 0.56; }

float near(vec2 p, vec2 a, vec2 b) {
    vec2 d = b - a, v = p - a;
    return length(v - d * clamp(dot(v, d) / max(dot(d, d), 1e-4), 0.0, 1.0));
}

void main() {
    vec2 p = qt_TexCoord0 * u.box.xy;
    float off = 1e4, was = high(p.x - 5.0);
    for (int i = -4; i <= 5; i++) {
        float x = p.x + float(i), now = high(x);
        off = min(off, near(p, vec2(x - 1.0, was), vec2(x, now)));
        was = now;
    }
    float w = u.box.z, age = u.pulse.x - p.x / u.box.x;
    age += step(age, 0.0);
    float trail = u.pulse.x > 1.0 ? 0.9 : max(0.16, 1.0 - age * 1.1) * smoothstep(1.0, 0.955, age);     // above 1: it stands still, all of it lit
    float ends = smoothstep(0.0, 8.0, p.x) * smoothstep(0.0, 8.0, u.box.x - p.x);
    float line = clamp(w * 0.5 + 0.5 - off, 0.0, 1.0) * trail;
    float glow = exp(-off / 3.0) * 0.32 * trail * trail;
    vec4 c = vec4(u.ink.rgb, 1.0) * clamp(line + glow * (1.0 - line), 0.0, 1.0) * u.ink.a;
    if (u.pulse.x <= 1.0) {
        float hx = u.pulse.x * u.box.x, d = length(p - vec2(hx, high(hx)));
        float halo = 0.5 * exp(-d / 4.5), dot_ = clamp(w * 0.9 + 0.8 - d, 0.0, 1.0);
        c = vec4(u.ink.rgb, 1.0) * halo + c * (1.0 - halo);
        c = u.tip * dot_ + c * (1.0 - dot_ * u.tip.a);
    }
    fragColor = c * ends * u.qt_Opacity;
}
