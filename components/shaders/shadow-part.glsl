// shadow-part.glsl — shadows that part around the mouse (services/ShadowLight.qml): each column of a and b is one soft hole,
// x, y and how open it is. -> how far to push the shadow (xy) and how much of it is gone (z), at the global point p.
float partHash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float partNoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(partHash(i), partHash(i + vec2(1.0, 0.0)), f.x), mix(partHash(i + vec2(0.0, 1.0)), partHash(i + 1.0), f.x), f.y);
}
vec3 parted(vec2 p, mat4 a, mat4 b, float drift) {
    float gone = 0.0;
    vec2 push = vec2(0.0);
    for (int i = 0; i < 8; i++) {
        vec4 h = i < 4 ? a[i] : b[i - 4];
        vec2 d = p - h.xy;
        float g = h.z * exp(-dot(d, d) / 8100.0);
        push += d / (length(d) + 8.0) * g;
        gone = max(gone, g);
    }
    push = push / max(1.0, length(push)) * 34.0;
    push -= (vec2(partNoise(p * 0.018 + drift * 0.35), partNoise(p * 0.018 + 9.0 - drift * 0.3)) - 0.5) * 44.0 * gone;
    return vec3(push, gone);
}
