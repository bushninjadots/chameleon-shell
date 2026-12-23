// inkwell-stir.glsl — shared by inkwell-stir.vert and .frag: which grains of the cover the pointer has loosened, and how far.
float hash(vec2 p) { vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973)); a += dot(a, a.yzx + 33.33); return fract((a.x + a.y) * a.z); }
float mark(vec2 h, vec4 m) { return m.z * (1.0 - smoothstep(0.0, reach, length(h - m.xy))); }
float loose(vec2 h) {
    return 1.0 - (1.0 - mark(h, m0)) * (1.0 - mark(h, m1)) * (1.0 - mark(h, m2)) * (1.0 - mark(h, m3)) * (1.0 - mark(h, m4)) * (1.0 - mark(h, m5));
}
// 0: the grain lies in its place in the picture; 1: it is right off
float lift(vec2 h, float r) { return clamp((loose(h) - 0.06 - 0.46 * r) / 0.48, 0.0, 1.0); }
