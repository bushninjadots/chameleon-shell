#version 440
// wall-daybreak.frag — procedural wallpaper (port of the pen.dev sandbox wallpaper.js 'daybreak' style).
// Warm paper, a tilted cobalt ellipse (hue/saturation, 52% -> 25% lightness) cut by 32 pale contour rings that breathe
// with time, and a vermilion sun above its right shoulder. zoom scales the ellipse.
// Drawn by modules/wallpaper/ProceduralWallpaperContent.qml; every wall-*.frag shares this uniform block.
// res = rendered texture size in pixels (layer.textureSize); px constants are the sandbox's, scaled by res.y / 900.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;        // seconds, already multiplied by the speed param
    float seed;
    float hue;         // degrees
    float hueSpread;   // degrees
    float saturation;  // 0..1
    float bands;
    float zoom;        // sandbox "scale" (Item.scale is taken)
    float light;       // 1 = light scheme ramp (Theme.base is light)
    vec2 res;
    vec4 accent;       // Theme.signal  (sandbox accent)
    vec4 accent2;      // Theme.nominal (sandbox accent2)
    vec4 ink;          // Theme.base
    vec4 lens;         // faultline pointer lens: x, y (0..1 of the item), strength 0..1, unused
    vec4 pulse;        // faultline event ripple: x (0..1 of the width), strength 0..1, unused, unused
};

// hash without sin (stable on mobile GPUs), seeded value noise, the sandbox's 3-octave mix (0.55 / 0.3 / 0.15)
float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}
float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    vec2 s = vec2(seed * 17.13, seed * 31.71);
    float a = hash12(i + s);
    float b = hash12(i + vec2(1.0, 0.0) + s);
    float c = hash12(i + vec2(0.0, 1.0) + s);
    float d = hash12(i + vec2(1.0, 1.0) + s);
    return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y;
}
float fbm(vec2 p) {
    return vnoise(p) * 0.55 + vnoise(p * 2.1 + vec2(5.3, 1.7)) * 0.3 + vnoise(p * 4.3 + vec2(9.1, 3.3)) * 0.15;
}
// sandbox hsl2hex: h in degrees, s / l in 0..1
vec3 hsl(float h, float s, float l) {
    vec3 k = mod(vec3(0.0, 8.0, 4.0) + mod(h, 360.0) / 30.0, 12.0);
    float a = s * min(l, 1.0 - l);
    return l - a * clamp(min(k - 3.0, 9.0 - k), -1.0, 1.0);
}
// the 6-step ramp the sandbox builds from hue / hueSpread / saturation (dark or light scheme)
vec3 ramp(float i) {
    float l = light > 0.5 ? 0.92 - i * 0.07 : 0.07 + i * 0.075;
    return hsl(hue + (i / 5.0) * hueSpread, saturation * (0.5 + i / 10.0), l);
}
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, s, -s, c); }   // column-major: [c -s; s c]

void main() {
    vec2 p = qt_TexCoord0 * res;
    float w = res.x, h = res.y;
    vec2 pd = vec2(w * 0.65, h);
    float t = clamp(dot(p, pd) / dot(pd, pd), 0.0, 1.0);
    vec3 col = mix(vec3(0.969, 0.941, 0.894), vec3(0.910, 0.847, 0.765), t);

    vec2 c = vec2(w * 0.79, h * 0.48);
    float r = min(w * 0.42, h * 0.54) * zoom;
    float phase = sin(time * 0.17 + seed * 0.1);
    vec2 q = rot(0.49) * (p - c);                     // canvas: translate, rotate(-0.49) -> local = R(+0.49) * world
    vec2 e = q / vec2(r * 1.53, r * 0.77);
    float ed = length(e);
    float ew = max(fwidth(ed), 1e-4);
    float inside = 1.0 - smoothstep(1.0 - ew, 1.0 + ew, ed);
    if (inside > 0.0) {
        float k = clamp((q.y + r) / (2.0 * r), 0.0, 1.0);
        vec3 inkc = mix(hsl(hue, saturation, 0.52), hsl(hue, saturation, 0.25), k);
        vec2 q2 = rot(0.17) * (q - vec2(r * (-0.23 + phase * 0.04), r * -0.07));
        float ratio = length(q2 / vec2(1.36, 0.72)) / r;
        float f = (ratio - 0.14) / 0.046;
        float lw = max(0.7, h / 1320.0);
        float ring = 0.0;
        if (f > -0.5 && f < 31.5) {
            float dist = abs(fract(f + 0.5) - 0.5);
            float fw = max(fwidth(f), 1e-4);
            ring = 1.0 - smoothstep(0.5 * lw * fw, 0.5 * lw * fw + fw, dist);
        }
        inkc = mix(inkc, vec3(0.914, 0.918, 1.0), ring * 0.53);
        col = mix(col, inkc, inside);
    }
    vec2 sun = vec2(c.x + r * (0.66 + phase * 0.045), c.y - r * 0.56);
    float sd = length(p - sun) - r * 0.16;
    col = mix(col, vec3(0.875, 0.396, 0.247), 1.0 - smoothstep(-0.8, 0.8, sd));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
