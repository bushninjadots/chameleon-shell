#version 440
// wall-faultline.frag — procedural wallpaper (port of the pen.dev sandbox wallpaper.js 'faultline' style).
// A dot grid on Theme.base; only the dots near a bent diagonal fault light up, sized and graded by a standing wave
// across the fault, with one accent seam (hue/saturation at 65% lightness) along part of it. Drifts with time.
// imprint (binding 1): window blocks from modules/wallpaper/WallImprint.qml (alpha = pressure); the dots sink, shrink and
// lose the seam under windows, like the sandbox's imprints. lens / pulse (sandbox wallpaper.js interaction): the dots near
// the pointer bend toward it (exp(-d²) * strength), and a sine pulse runs along the fault after a workspace switch or a
// new notification; ProceduralWallpaperContent.qml smooths both and leaves them at 0 when idle or in reduced motion.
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
layout(binding = 1) uniform sampler2D imprint;

void main() {
    vec2 px = qt_TexCoord0 * res;
    float pitch = max(4.0, floor(res.x / 190.0 + 0.5));
    vec2 g = max(vec2(pitch), floor(px / pitch + 0.5) * pitch);      // nearest grid dot (the sandbox starts at pitch)
    float sc = min(res.x, res.y) * zoom;
    float phase = time * 0.21 + seed * 0.02;
    float u = (g.x - res.x * 0.66) / sc;
    float v = (g.y - res.y * 0.50) / sc;
    float along = u * 0.88 - v * 0.48;
    float across = u * 0.48 + v * 0.88;
    float bend = sin(along * 7.0 - phase) * 0.12 + along * along * 0.17;
    float pressure = texture(imprint, g / res).a;
    float radius = max(1.0, min(res.x, res.y) * 0.18);
    vec2 local = (g - lens.xy * res) / radius;
    float dist = dot(local, local);
    float lensK = (lens.z > 0.0 && dist < 6.0) ? exp(-dist) * lens.z : 0.0;
    float rx = (g.x - pulse.x * res.x) / (radius * 0.7);
    float ripple = (pulse.y > 0.0 && abs(rx) < 3.0) ? sin(rx * 5.0) * exp(-rx * rx) * pulse.y : 0.0;
    float offset = across - bend - lensK * (local.y * 0.10 + local.x * 0.05 + 0.045) - ripple * 0.035 + pressure * 0.024;
    float edge = exp(-3.2 * (along * along + offset * offset * 5.0));
    float wave = 0.5 + 0.5 * sin(offset * 83.0 + sin(along * 12.0 + phase) * 6.0);
    float intensity = min(1.0, edge * (0.32 + wave * 0.68) * (1.0 + lensK * 0.17) * (1.0 - pressure * 0.58));
    bool red = pressure < 0.55 && abs(offset - 0.07) < 0.016 && along > -0.33 && along < 0.51;
    vec3 col = ink.rgb;
    if (intensity >= 0.25) {
        vec3 dot = red ? hsl(hue, saturation, 0.65)
                 : intensity > 0.76 ? vec3(0.769, 0.722, 0.773)
                 : intensity > 0.52 ? vec3(0.412, 0.384, 0.439)
                 : vec3(0.208, 0.196, 0.243);
        float r = red ? pitch * 0.35 : pitch * intensity * 0.38;
        float d = length(px - g);
        col = mix(col, dot, 1.0 - smoothstep(r - 0.6, r + 0.6, d));
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
