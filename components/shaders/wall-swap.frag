#version 440
// wall-swap — wallpaper switch effects for modules/WallpaperTransition.qml: from -> to over progress 0..1.
// kind 0 = pixels, 1 = dissolve, 2 = glitch, 3 = ink (edge-first stipple grain formation).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float kind;
    float aspect;
    float dir;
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
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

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
    } else if (kind < 2.5) {
        float band = floor(uv.y * 38.0);
        float tick = floor(p * 22.0);
        vec2 u2 = vec2(uv.x + (hash(vec2(band, tick)) - 0.5) * 0.10 * arc, uv.y);
        float s = 0.014 * arc;
        float switched = step(hash(vec2(band, 3.0)), p);
        c = mix(split(fromTex, u2, s), split(toTex, u2, s), p >= 0.999 ? 1.0 : switched);
    } else {
        vec2 grid = vec2(260.0, max(1.0, 260.0 / max(aspect, 0.01)));
        vec2 cid = floor(uv * grid);
        vec2 q = (cid + 0.5) / grid;
        vec2 jitter = vec2(hash(cid + vec2(3.1, 1.7)) - 0.5, hash(cid + vec2(7.7, 5.3)) - 0.5) * 0.55;
        vec2 f = fract(uv * grid) - 0.5 - jitter;
        vec2 stepUv = 1.0 / grid;

        float lL = luma(texture(toTex, clamp(q - vec2(stepUv.x, 0.0), vec2(0.002), vec2(0.998))).rgb);
        float lR = luma(texture(toTex, clamp(q + vec2(stepUv.x, 0.0), vec2(0.002), vec2(0.998))).rgb);
        float lU = luma(texture(toTex, clamp(q - vec2(0.0, stepUv.y), vec2(0.002), vec2(0.998))).rgb);
        float lD = luma(texture(toTex, clamp(q + vec2(0.0, stepUv.y), vec2(0.002), vec2(0.998))).rgb);
        float edge = smoothstep(0.06, 0.34, length(vec2(lR - lL, lD - lU)));

        float sweep = dir > 0.5 ? q.x : (dir < -0.5 ? (1.0 - q.x) : clamp(length((q - 0.5) * vec2(aspect, 1.0)) * 0.72, 0.0, 1.0));
        float h1 = hash(cid);
        float h2 = hash(cid + vec2(17.3, 9.1));
        float delay = mix(0.24, 0.03, edge) + sweep * 0.24 + h1 * 0.16;
        float u = clamp((p - delay) / 0.36, 0.0, 1.0);
        float ease = u * u * (3.0 - 2.0 * u);

        vec2 fly = vec2(cos(h2 * 6.28318), sin(h2 * 6.28318)) * (1.0 - ease) * (1.0 - ease) * 0.030;
        vec3 toGrain = texture(toTex, clamp(q + fly, vec2(0.002), vec2(0.998))).rgb;
        float boneFlash = edge * smoothstep(0.02, 0.14, u) * (1.0 - smoothstep(0.22, 0.44, u));
        vec3 grainCol = mix(toGrain, vec3(0.94, 0.92, 0.88), boneFlash * 0.75);

        float dotMask = smoothstep(0.42, 0.14, length(f)) * smoothstep(0.0, 0.18, u);
        vec3 fromCol = texture(fromTex, uv).rgb;
        vec3 toFull = texture(toTex, uv).rgb;
        float fillMix = smoothstep(0.42, 0.92, u);
        vec3 staged = mix(fromCol, grainCol, dotMask);
        vec3 resCol = mix(staged, toFull, fillMix);
        c = vec4(p >= 0.995 ? toFull : resCol, 1.0);
    }
    fragColor = vec4(c.rgb, 1.0) * qt_Opacity;
}
