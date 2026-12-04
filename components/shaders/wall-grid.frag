#version 440
// wall-grid.frag — procedural wallpaper (port of the pen.dev sandbox wallpaper.js 'grid' style).
// Synthwave horizon: sky gradient with twinkling stars, striped sun (stripes scroll down) behind a faceted
// wireframe ridge, neon perspective floor whose cross lines roll toward the viewer, bright horizon line.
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

vec3 sky3(float t, float hu) {
    vec3 a = hsl(hu + 80.0, 0.6, 0.03);
    vec3 b = hsl(hu + 100.0, 0.7, 0.10);
    vec3 c = hsl(hu + 130.0, 0.8, 0.22);
    return t < 0.7 ? mix(a, b, t / 0.7) : mix(b, c, (t - 0.7) / 0.3);
}
float ridgeAt(float xn, float vx) {
    float n = fbm(vec2(xn * 4.0 + 10.0, 2.5));
    return pow(n, 1.6) * 0.2 * (0.35 + abs(xn - vx) * 1.4);    // in units of H
}
void main() {
    vec2 uv = qt_TexCoord0;
    float W = res.x;
    float H = res.y;
    float k = H / 900.0;
    vec2 px = uv * res;
    float hu = hue;
    float hz = H * 0.58;
    float vx = W * 0.5;
    vec3 col;
    if (px.y < hz) {
        col = sky3(px.y / hz, hu);
        // stars: one candidate per cell in the upper sky
        float cs = 46.0 * k;
        vec2 c = floor(px / cs);
        vec2 h = hash22(c + seed * 1.3);
        vec2 sp = (c + h) * cs;
        if (sp.y < hz * 0.52 && hash12(c + seed + 5.0) < 0.62) {
            float tw = 0.25 + 0.5 * abs(sin(time * 1.3 + hash12(c) * 40.0));
            vec2 dd = abs(px - sp);
            float st = (1.0 - smoothstep(0.6 * k, 1.2 * k + 0.6, max(dd.x, dd.y)));
            col = mix(col, vec3(1.0), st * tw);
        }
        // striped sun with glow, clipped to the sky
        float sr = H * 0.2;
        float sy = hz - H * 0.07;
        float dsun = length(px - vec2(vx, sy)) - sr;
        vec3 glowC = hsl(hu + 150.0, 1.0, 0.6);
        col += glowC * exp(-max(dsun, 0.0) / (22.0 * k)) * 0.55 * step(0.0, dsun);
        float gt = clamp((px.y - (sy - sr)) / (2.0 * sr), 0.0, 1.0);
        vec3 sunC = gt < 0.55 ? mix(hsl(hu - 140.0, 1.0, 0.62), hsl(hu + 150.0, 1.0, 0.58), gt / 0.55)
                              : mix(hsl(hu + 150.0, 1.0, 0.58), hsl(hu + 120.0, 1.0, 0.45), (gt - 0.55) / 0.45);
        float sunA = 1.0 - smoothstep(-0.8, 0.8, dsun);
        float gap = sr * 0.14;
        float cut = 0.0;
        for (int i = 0; i < 7; i++) {
            float fi = float(i);
            float gy = sy + sr * (0.05 + fi * 0.14) + mod(time * 6.0 * k, gap);
            float gh = (1.5 + fi * 1.6) * k;
            cut = max(cut, step(gy, px.y) * step(px.y, gy + gh));
        }
        col = mix(col, sunC, sunA * (1.0 - cut));
        // faceted ridge: the sandbox samples the noise every W/60 and joins the points with straight lines
        float xs = uv.x * 60.0;
        float x0 = floor(xs) / 60.0;
        float x1 = x0 + 1.0 / 60.0;
        float r0 = ridgeAt(x0, 0.5) * H;
        float r1 = ridgeAt(x1, 0.5) * H;
        float ry = hz - mix(r0, r1, fract(xs));
        float slope = (r1 - r0) / (W / 60.0);
        float dl = (px.y - ry) / sqrt(1.0 + slope * slope);
        col = mix(col, hsl(hu + 100.0, 0.6, 0.05), smoothstep(-0.6, 0.6, dl));
        col = mix(col, hsl(hu + 150.0, 1.0, 0.6), 0.8 * (1.0 - smoothstep(0.6 * k, 0.6 * k + 1.0, abs(dl))));
    } else {
        float s = (px.y - hz) / (H - hz);
        col = mix(hsl(hu + 100.0, 0.7, 0.10), hsl(hu + 80.0, 0.5, 0.02), s);
        vec3 lineC = hsl(hu, 1.0, 0.6);
        // cross lines y = hz + (H - hz) * ((n + phase) / 18)^2.4, rolling toward the viewer
        float phase = fract(time * 0.35);
        float tn = pow(max(s, 0.0), 1.0 / 2.4) * 18.0 - phase;
        float dt = abs(fract(tn + 0.5) - 0.5);
        float dyPx = dt / max(fwidth(tn), 1e-4);
        // radial lines from (vx + i*W*0.006, hz) to (vx + i*W*0.11, H)
        float span = W * (0.006 + 0.104 * s);
        float iv = (px.x - vx) / span;
        float di = abs(iv - clamp(floor(iv + 0.5), -24.0, 24.0));
        float dxPx = di * span / sqrt(1.0 + pow(iv * W * 0.104 / (H - hz), 2.0));
        float d = min(dyPx, dxPx);
        float core = 1.0 - smoothstep(0.6 * k, 0.6 * k + 1.0, d);
        float glow = exp(-d / (5.0 * k)) * 0.35;
        col = mix(col, lineC, clamp(core * 0.85 + glow, 0.0, 1.0));
    }
    // horizon line
    col = mix(col, hsl(hu + 150.0, 1.0, 0.7), 0.9 * (1.0 - smoothstep(1.0 * k, 1.0 * k + 1.0, abs(px.y - hz))));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
