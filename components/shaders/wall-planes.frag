#version 440
// wall-planes.frag — procedural wallpaper (port of the pen.dev sandbox wallpaper.js 'planes' style).
// 14 seeded translucent polygons (3-5 points, ramp colours, depth z) over ramp[0], each swaying sideways
// by sin(t*0.1 + z*4) * 6 * z px. Even-odd fill, anti-aliased by the distance to the nearest edge.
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

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 px = uv * res;
    float k = res.y / 900.0;
    vec3 col = ramp(0.0);
    for (int i = 0; i < 14; i++) {
        float fi = float(i);
        vec2 hb = vec2(fi * 7.31 + seed * 3.7, 11.9);
        float n = 3.0 + floor(hash12(hb) * 3.0);
        float ci = floor(hash12(hb + 1.0) * 6.0);
        float z = 0.2 + hash12(hb + 2.0) * 1.2;
        float a = 0.5 + hash12(hb + 3.0) * 0.5;
        float sway = sin(time * 0.1 + z * 4.0) * 6.0 * z * k;
        bool inside = false;
        float dmin = 1e9;
        vec2 prev = (hash22(hb + vec2(40.0 + (n - 1.0) * 5.0, 0.0)) * 1.4 - 0.2) * res + vec2(sway, 0.0);
        for (int j = 0; j < 5; j++) {
            float fj = float(j);
            if (fj >= n) break;
            vec2 cur = (hash22(hb + vec2(40.0 + fj * 5.0, 0.0)) * 1.4 - 0.2) * res + vec2(sway, 0.0);
            if (((cur.y > px.y) != (prev.y > px.y)) && (px.x < (prev.x - cur.x) * (px.y - cur.y) / (prev.y - cur.y) + cur.x))
                inside = !inside;
            dmin = min(dmin, segDist(px, prev, cur));
            prev = cur;
        }
        float cov = inside ? 0.5 + 0.5 * clamp(dmin, 0.0, 1.0) : 0.5 - 0.5 * clamp(dmin, 0.0, 1.0);
        col = mix(col, ramp(ci), a * cov);
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
