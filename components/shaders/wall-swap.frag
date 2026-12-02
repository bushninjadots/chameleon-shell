#version 440
// wall-swap — wallpaper switch effects for modules/WallpaperTransition.qml: from -> to over progress 0..1.
// kind 0 = pixels (blocks grow, swap, shrink), 1 = dissolve (noise burn with a soft edge), 2 = glitch (sliced
// bands with RGB split that switch to the new picture at random moments).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float kind;
    float aspect;
};
layout(binding = 1) uniform sampler2D fromTex;
layout(binding = 2) uniform sampler2D toTex;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec4 split(sampler2D t, vec2 uv, float s) {
    return vec4(texture(t, uv + vec2(s, 0.0)).r, texture(t, uv).g, texture(t, uv - vec2(s, 0.0)).b, 1.0);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float p = clamp(progress, 0.0, 1.0);
    float arc = sin(p * 3.14159265);
    vec4 c;
    if (kind < 0.5) {
        float cells = mix(1600.0, 16.0, arc);
        vec2 grid = vec2(cells, max(1.0, cells / max(aspect, 0.01)));
        vec2 q = (floor(uv * grid) + 0.5) / grid;
        c = mix(texture(fromTex, q), texture(toTex, q), smoothstep(0.4, 0.6, p));
    } else if (kind < 1.5) {
        float n = noise(uv * vec2(aspect, 1.0) * 7.0) * 0.75 + hash(floor(uv * 900.0)) * 0.25;
        float t = p * 1.25 - 0.15;
        float keepOld = smoothstep(t - 0.06, t, n);
        vec4 burn = vec4(1.0, 0.55, 0.2, 1.0) * (1.0 - smoothstep(0.0, 0.05, abs(n - t + 0.03))) * arc;
        c = mix(texture(toTex, uv), texture(fromTex, uv), keepOld) + burn * 0.6;
    } else {
        float band = floor(uv.y * 38.0);
        float tick = floor(p * 22.0);
        vec2 u2 = vec2(uv.x + (hash(vec2(band, tick)) - 0.5) * 0.10 * arc, uv.y);
        float s = 0.014 * arc;
        float switched = step(hash(vec2(band, 3.0)), p);
        c = mix(split(fromTex, u2, s), split(toTex, u2, s), p >= 0.999 ? 1.0 : switched);
    }
    fragColor = vec4(c.rgb, 1.0) * qt_Opacity;
}
