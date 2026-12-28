#version 440
// A window in the dark room: its live picture, the light that follows the pointer, the shadow behind it, and the fine
// dust it comes together from (`gone` 0.62 to 0). The dust is the costly part and is drawn only while `gone` is above 0.
layout(location = 0) in vec2 at;
layout(location = 1) in vec3 there;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    float yaw; float eye; float pad; float shade; float blur; float gone; float seed; float hot; float steps; float corner; float lamp;
    vec2 size; vec2 mid; vec2 cam; vec2 light;
    vec4 pos; vec4 tint; vec2 part; float cost;
};
layout(binding = 1) uniform sampler2D src;
layout(binding = 2) uniform sampler2D opening;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// when a spot of the window lets go: the right side first, along a torn edge
float lets(vec2 q) {
    vec2 p = q / 170.0 + seed;
    return clamp(0.56 * (1.0 - q.x / size.x) + 0.75 * (noise(p) * 0.6 + noise(p * 2.7 + 7.0) * 0.3 - 0.24), 0.0, 1.0);
}
// one slow current, made of waves
vec2 current(vec2 q) {
    vec2 p = q / 420.0 + seed * 3.0;
    return vec2(1.0, -0.30) + 0.62 * vec2(sin(p.y * 4.3 + 1.4 * sin(p.x * 2.6 + 1.0)), sin(p.x * 3.9 + 2.0 + 1.3 * sin(p.y * 3.1)));
}
void main() {
    // the screen frame stays where it is: the room is only what it leaves open
    float inside = texture(opening, 0.5 + there.xy * eye / (eye + there.z) / (2.0 * cam)).a;
    vec2 aa = max(fwidth(at), 1e-4), e = min(at, size - at);
    if (inside <= 0.0) discard;

    // how far inside its edge, in pixels of the screen; its corners are round like the real window's
    float rim = min(e.x / aa.x, e.y / aa.y);
    if (corner > 0.0 && e.x < corner && e.y < corner) { vec2 k = corner - e; float l = max(length(k), 1e-4); rim = (corner - l) / dot(k / l, aa); }
    float solid = smoothstep(0.0, 1.0, rim + 0.5);
    float T = gone * 1.7;
    if (gone > 0.0 && solid > 0.0) solid *= smoothstep(0.0, 0.012, lets(at) - T + 0.02);
    vec3 col = texture(src, clamp(at / size, 0.0, 1.0) * part, blur).rgb;
    float a = solid;

    if (gone > 0.0 && solid < 1.0) {
        float stride = 540.0 / steps, jit = hash(at + seed) * stride, ga = 0.0;
        vec2 q = at;
        vec3 g = vec3(0.0);
        for (int i = 0; i < 90; i++) {
            if (float(i) >= steps) break;
            q -= normalize(current(q)) * stride * (1.0 + float(i) * 0.6 / steps);
            if (q.x < 0.0 || q.y < 0.0 || q.x > size.x || q.y > size.y) continue;
            vec2 c = floor(q / 1.7);
            float r2 = hash(c * 1.7 + 3.1);
            if (r2 < 0.60) continue;
            float go = T - lets(c * 1.7);
            if (go <= 0.0) continue;
            float r = hash(c + seed), w = 16.0 + 60.0 * r2;
            float on = smoothstep(w, 0.0, abs(go * (160.0 + 1900.0 * r * r) - float(i) * stride - jit));
            if (on <= 0.0) continue;
            on *= pow(1.0 - smoothstep(0.0, 0.62, go * (0.8 + 0.6 * r)), 1.5);
            vec3 t = textureLod(src, c * 1.7 / size * part, 1.0).rgb;
            g += (mix(t, vec3(dot(t, vec3(0.33))), 0.25) * 1.7 + 0.03) * on;
            ga += on;
        }
        g /= max(ga, 0.001);
        ga = 1.0 - exp(-0.62 * ga * 90.0 / steps);
        a = solid + ga * (1.0 - solid);
        col = a > 0.0 ? (col * solid + g * ga * (1.0 - solid)) / a : vec3(0.0);
    }

    // a cool lamp where the pointer is, falling away, and a hairline on the edge that faces it
    vec2 lp = (light - at) / 900.0;
    float lit = exp(-dot(lp, lp)) * lamp;
    col = (col * (1.0 - 0.05 * lamp + 0.35 * lit) + vec3(0.022, 0.024, 0.027) * solid * lamp) * shade;
    float edge = (1.0 - smoothstep(0.0, 1.2, rim)) * solid;
    col += edge * lamp * mix(vec3(0.20 + 0.35 * lit + 0.18 * smoothstep(3.0, 0.0, at.y / aa.y)) * shade, tint.rgb, hot);
    // what it costs the computer: a hairline inside its lower edge, a whole core is its whole width. A window turned to the
    // right starts it at the far side, the one the window in front leaves in view
    if (cost > 0.0) {
        float side = smoothstep(0.05, 0.3, yaw), room = size.x - 2.0 * corner, from = corner + room * (1.0 - cost) * side;
        float up = (size.y - at.y) / aa.y, along = min(at.x - from, from + room * cost - at.x) / aa.x;
        float on = smoothstep(-0.5, 0.5, along) * solid * lamp;
        col *= 1.0 - 0.6 * on * smoothstep(6.0, 4.0, up);
        col = mix(col, vec3(0.6 + 0.4 * cost) * min(shade, 1.0), on * smoothstep(0.5, 1.5, up) * smoothstep(3.8, 2.8, up));
    }
    // the shadow it throws on what is behind
    vec2 b = max(abs(at - size * 0.5 + vec2(0, -18)) - size * 0.5 + 30.0, 0.0);
    float A = a + (1.0 - a) * 0.62 * exp(-dot(b, b) / 9800.0) * (1.0 - min(1.0, gone * 1.7));
    fragColor = vec4(col * a, A) * qt_Opacity * inside;
}
