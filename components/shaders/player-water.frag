#version 440
// player-water.frag — the music player's Water look (modules/music/LookWater.qml): the cover stands in a black sea at
// night and lights it. Louder music makes rougher water; a touch sends rings. Lengths are in the design's units.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float unit;          // px of the screen in one of the design's units
    float time;
    float loud;          // of the music, now
    float beat;
    float side;          // where the cover stands: -2.05 left of the middle, 0 in it
    float words;         // the design's x where the words begin; the water is darker behind them
    vec2 box;            // px of the screen
    vec2 shift;          // the design's place in the window
    vec4 light;
    vec4 ground;
    vec4 ring0;          // a touch: where on the water, when, how hard
    vec4 ring1;
    vec4 ring2;
    vec4 ring3;
};
layout(binding = 1) uniform sampler2D cover;
const float HZ = 548.0, FL = 1500.0, DD = 9.0, SD = 3.75;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 lamp(vec2 p) {
    float d = length(max(abs(p - vec2(side, SD * 0.5 - 0.1)) - SD * 0.5, 0.0));
    return light.rgb * (0.10 * exp(-d * 0.55) + 0.10 * exp(-d * 2.2));
}
vec3 sky(vec2 p) {
    float m = noise(vec2(p.x * 0.28 + time * 0.012, p.y * 0.8)) * 0.6 + noise(vec2(p.x * 0.9 - time * 0.02, p.y * 2.4)) * 0.4;
    float band = exp(-max(p.y, 0.0) * 1.1);
    return ground.rgb * 0.55 + lamp(p) * (0.45 + 0.75 * m) + light.rgb * band * (0.018 + 0.045 * m);
}
vec4 slab(vec2 p) {
    vec2 q = vec2((p.x - side) / SD + 0.5, 1.0 - (p.y + 0.1) / SD);
    if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec4(0.0);
    return vec4(textureLod(cover, q, 0.0).rgb, 1.0);
}
float wave(vec2 p, float far) {
    float a = sin(p.x * 1.3 + p.y * 2.1 + time * 0.9) * 0.30 + sin(p.x * -2.2 + p.y * 3.4 - time * 1.2) * 0.20;
    a += (noise(p * vec2(2.2, 4.0) + vec2(time * 0.35, -time * 0.5)) - 0.5) * 1.1 * far;
    a += (noise(p * vec2(6.0, 10.0) + vec2(-time * 0.6, time * 0.8)) - 0.5) * 0.42 * far;
    a += (noise(p * vec2(17.0, 26.0) + time) - 0.5) * 0.13 * far * far;
    return a;
}
float ring(vec2 p, vec4 k) {
    float age = time - k.z;
    if (k.w <= 0.0 || age > 5.0) return 0.0;
    float w = length((p - k.xy) * vec2(1.0, 0.8)) - age * 1.15;
    return sin(w * 13.0) * exp(-w * w * 7.0) * exp(-age * 0.8) * k.w;
}
float height(vec2 p, float far, float amp) { return wave(p, far) * amp + (ring(p, ring0) + ring(p, ring1) + ring(p, ring2) + ring(p, ring3)) * 0.045; }
vec3 water(vec2 s) {
    float y = max(s.y - HZ, 0.6), t = FL / y;
    vec2 p = vec2((s.x - 960.0) / FL * t, t);
    float far = clamp(3.6 / t, 0.0, 1.0), amp = 0.010 + 0.030 * loud + 0.012 * beat, e = 0.012 + 0.004 * t;
    float w0 = height(p, far, amp), wx = height(p + vec2(e, 0), far, amp), wz = height(p + vec2(0, e), far, amp);
    vec3 n = normalize(vec3((w0 - wx) / e, 1.0, (w0 - wz) / e)), d = normalize(vec3(p.x, -1.0, p.y)), r = reflect(d, n);
    r.y = abs(r.y) + 0.001;
    float fr = 0.03 + 0.97 * pow(1.0 - clamp(dot(-d, n), 0.0, 1.0), 4.0), q = (DD - p.y) / max(r.z, 0.05);
    vec3 c;
    if (p.y < DD && r.z > 0.0) {
        vec2 hit = vec2(p.x + r.x * q, r.y * q);
        vec4 k = slab(hit);
        c = mix(sky(hit), k.rgb * 1.05, k.a);
    } else c = sky(vec2(p.x + r.x * 3.0, r.y * 6.0));
    float g = exp(-max(DD - p.y, 0.0) * 0.25) * exp(-abs(p.x - side) * 0.35);
    return c * mix(0.25, 1.0, fr) * 0.9 + ground.rgb * 0.12 + light.rgb * g * 0.012;
}
void main() {
    vec2 s = qt_TexCoord0 * box / unit - shift;
    vec2 p = vec2((s.x - 960.0) / FL * DD, 1.0 + (HZ - s.y) / FL * DD);
    vec3 c;
    vec4 k = slab(p);
    float line = HZ + FL / DD + 1.5 + 1.2 * abs(sin(s.x * 0.05 + time * 1.4)) + 1.5 * (0.4 + loud) * abs(sin(s.x * 0.021 - time));      // never under the cover's foot
    if (k.a > 0.0 && s.y < line) {
        c = k.rgb * (1.0 - 0.35 * smoothstep(line - 26.0, line, s.y)) + vec3(0.10) * smoothstep(0.996, 1.0, abs(p.x - side) / SD * 2.0);
    } else if (s.y < HZ) c = sky(p);
    else {
        c = (water(s + vec2(-0.25, -0.2)) + water(s + vec2(0.25, 0.3))) * 0.5;
        c = mix(c, sky(vec2(p.x, 0.02)), exp(-(s.y - HZ) * 0.10));
    }
    c *= 1.0 - 0.55 * smoothstep(words - 120.0, words + 230.0, s.x) * smoothstep(500.0, 900.0, s.y);
    c += (hash(s + fract(time)) - 0.5) * 0.012;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
