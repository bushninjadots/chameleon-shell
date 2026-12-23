// inkwell-turn.glsl — shared by inkwell-turn.vert and .frag: when the grain at `h` lets go of the first picture (0..1 on
// its way in) and lands on the second (0..1 on its way out). Both begin near `origin` and spread.
float near_(vec2 h) { return clamp(length(h - origin) / far, 0.0, 1.0); }
float leaves(vec2 h, float r) { float w = win.y - win.x; return clamp((q - win.x - w * 0.55 * (0.72 * near_(h) + 0.28 * r)) / (w * 0.45), 0.0, 1.0); }
float lands(vec2 h, float r) { float w = win.w - win.z; return clamp((q - win.z - w * 0.5 * (0.72 * near_(h) + 0.28 * r)) / (w * 0.5), 0.0, 1.0); }
vec4 show(sampler2D pic, vec2 u) { vec4 c = texture(pic, u); return c * mix(1.0, clamp((0.5 - length(u - 0.5)) * res.x + 0.5, 0.0, 1.0), disc); }
