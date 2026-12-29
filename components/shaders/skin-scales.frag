#version 440
// skin-scales — the desktop changes its skin the way a chameleon does: small six-sided scales turn over one after the
// other in a wave from `origin`, the old picture on their front, the new one on their back (modules/skins/SkinScales.qml).
// Both pictures may have holes (alpha 0): the last wave turns a picture away from the real desktop. progress 0 = a, 1 = b.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float cell;         // px from one scale to the next
    vec2 size;          // px
    vec2 origin;        // px
    vec4 hot;           // the light that runs along with the wave
};
layout(binding = 1) uniform sampler2D a;
layout(binding = 2) uniform sampler2D b;

float hash(vec2 v) { v = fract(v * vec2(123.34, 456.21)); v += dot(v, v + 45.32); return fract(v.x * v.y); }
// the middle of the scale a point lies in, and how far out a point lies in one (0.5 = its edge)
vec2 middle(vec2 x) {
    vec2 r = vec2(1.0, 1.7320508), g = (floor(x / r) + 0.5) * r, k = (floor((x - r * 0.5) / r) + 1.0) * r;
    return dot(x - g, x - g) < dot(x - k, x - k) ? g : k;
}
float rim(vec2 q) { q = abs(q); return max(q.x, dot(q, vec2(0.5, 0.8660254))); }

void main() {
    vec2 uv = qt_TexCoord0, x = uv * size, c = middle(x / cell) * cell, q = (x - c) / cell;
    float far = length(max(origin, size - origin)), band = far * 0.30 + 60.0;
    float d = length(c - origin) + hash(floor(c)) * band * 0.28;
    float t = clamp((progress * (far + band * 1.3) - d) / band, 0.0, 1.0);
    t = t * t * (3.0 - 2.0 * t);
    if (t <= 0.0) { fragColor = texture(a, uv) * qt_Opacity; return; }
    if (t >= 1.0) { fragColor = texture(b, uv) * qt_Opacity; return; }
    vec2 n = normalize(c - origin + 0.01);
    float turn = cos(t * 3.14159265), lift = sin(t * 3.14159265);
    float along = dot(q, n);
    vec2 f = q - n * along + n * along / max(abs(turn), 0.02);          // where on the turning scale this point is
    float e = rim(f);
    vec4 under = mix(texture(a, uv), texture(b, uv), t);
    under.rgb *= 1.0 - 0.72 * lift;
    float back = step(0.5, t);
    vec2 at = (c + f * cell) / size;
    vec4 col = mix(texture(a, at), texture(b, at), back);
    float glint = pow(max(0.0, 1.0 - abs(t - 0.62) * 5.0), 2.0);
    col.rgb *= 1.0 - 0.45 * lift * (1.0 - back * 0.4);
    col.rgb += hot.rgb * col.a * glint * (0.16 + 0.5 * smoothstep(0.34, 0.5, e));
    fragColor = mix(under, col, 1.0 - smoothstep(0.47, 0.5 + 0.4 / cell, e)) * qt_Opacity;
}
