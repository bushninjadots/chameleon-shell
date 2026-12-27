// ink-soak.glsl — ink made from what lies behind it: a colour of the screen, thickened as pigment is. It is stronger than on
// the screen, and deeper under dark ink or brighter under light ink, so it still shows on the very place it was drawn from.
// Where the screen is grey it takes some of the theme's tint instead.
float inkLuma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec3 soakInk(vec3 b, vec3 ink, vec3 tint) {
    float l = inkLuma(b), chroma = max(b.r, max(b.g, b.b)) - min(b.r, min(b.g, b.b));
    vec3 c = clamp(mix(vec3(l), b, 2.7), 0.0, 1.0);
    c = mix(mix(c, tint * (0.35 + 0.65 * l), 0.42), c, smoothstep(0.03, 0.20, chroma));
    if (inkLuma(ink) < 0.5) return c * mix(0.78, 0.56, smoothstep(0.25, 0.85, l));
    // brighter without going pale: raise its strongest channel, and only then lift it towards white
    c = mix(vec3(inkLuma(c)), c, 0.80);
    float top = max(c.r, max(c.g, c.b));
    vec3 lit = c * (mix(0.80, 1.0, l) / max(top, 0.08));
    return clamp(mix(lit, vec3(1.0), 0.10 + 0.22 * smoothstep(0.25, 0.75, l)), 0.0, 1.0);
}
