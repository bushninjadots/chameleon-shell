// sleeper.glsl — shared by sleeper-grains.vert and sleeper-breath.vert: the slow current the ash moves in, and three random numbers per grain.
vec2 wave(vec2 p, float t) {
    p *= 0.011;
    vec2 a = vec2(sin(p.y * 1.3 + t * 0.7 + 1.5 * sin(p.x * 0.8 - t * 0.4)), cos(p.x * 1.1 - t * 0.6 + 1.5 * sin(p.y * 0.9 + t * 0.3)));
    vec2 b = p * 2.9 + a;
    return a + 0.5 * vec2(sin(b.y + t), cos(b.x - t * 0.8));
}
vec3 rnd3(float q, float block) {
    vec3 p = fract(vec3(q, block + 0.37, q) * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yzz) * p.zyx);
}
// the lock's breath: how far the grain at `h` is along its way, 0..1. It starts near the mouth and spreads outward.
float along(vec2 h, vec2 mouth, vec2 res, float q, float dir, float r) {
    float far = clamp(length(h - mouth) / (res.x * 0.62), 0.0, 1.0), w = 0.72 * far + 0.28 * r;
    return dir < 1.5 ? clamp((q - 0.16 - 0.242 * w) / 0.198, 0.0, 1.0)       // in: 0.16 .. 0.60
                     : clamp((q - 0.12 - 0.390 * w) / 0.390, 0.0, 1.0);      // out: 0.12 .. 0.90
}
