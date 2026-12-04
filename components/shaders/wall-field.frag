#version 440
// wall-field.frag — procedural wallpaper (port of the pen.dev sandbox wallpaper.js 'field' style).
// Flow field: the sandbox moves ~1000 particles along a noise angle field and lets their trails fade. A fragment
// shader has no trail buffer, so each pixel walks the field upstream and lights up when it passes a seeded particle
// (one per grid cell): a comet head travels downstream along every streamline, tail fading behind it.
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
// distance from p to segment ab
float segDist(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

const float PI = 3.14159265;
const int STEPS = 14;
vec2 flow(vec2 uv) {
    float a = fbm(vec2(uv.x * 3.0 * zoom + 3.0, uv.y * 3.0 * zoom + time * 0.02)) * PI * 4.0;
    return vec2(cos(a), sin(a));
}
void main() {
    vec2 uv = qt_TexCoord0;
    float k = res.y / 900.0;
    float stepPx = 6.0 * k;
    float cell = 34.0 * k;
    float lw = max(0.6, res.x / 1200.0);
    vec3 col = ramp(0.0);
    vec2 p = uv * res;
    float best = 0.0;
    float bestC = 0.0;
    for (int s = 0; s < STEPS; s++) {
        vec2 dir = flow(p / res);
        vec2 q = p - dir * stepPx;
        vec2 c = floor((p + q) * 0.5 / cell);
        vec2 h = hash22(c + seed);
        vec2 sp = (c + 0.2 + h * 0.6) * cell;
        float d = segDist(sp, p, q);
        if (d < lw) {
            // the head runs downstream through the STEPS samples; the pixel is s steps downstream of this seed
            float head = fract(time * 0.35 + hash12(c + seed + 7.0)) * float(STEPS + 6);
            float behind = head - float(s);
            float lit = behind >= 0.0 ? exp(-behind * 0.28) : 0.0;
            lit *= 1.0 - smoothstep(lw * 0.5, lw, d);
            if (lit > best) { best = lit; bestC = 2.0 + floor(hash12(c + seed + 3.0) * 4.0); }
        }
        p = q;
    }
    col = mix(col, ramp(bestC), best * 0.9);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
