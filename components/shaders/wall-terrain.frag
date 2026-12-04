#version 440
// wall-terrain.frag — procedural wallpaper (port of the pen.dev sandbox wallpaper.js 'terrain' style).
// Overcast terrain: sky gradient, drifting cloud bands, five fogged ridge layers (contour hairlines on the nearest),
// a dashed route with three waypoint diamonds in accent (Theme.signal), a marker hopping along it in accent2
// (Theme.nominal), and slanted rain.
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

float ridgeN(float u, float kf) {
    return vnoise(vec2(u * (2.4 + kf * 0.9) + kf * 7.3, kf * 3.1)) + 0.22 * vnoise(vec2(u * (11.0 + kf * 3.0) + kf, 5.5 + kf)) - 0.11;
}
vec2 routeAt(float t, float W, float H) {
    return vec2(W * (0.08 + t * 0.84), H * (0.86 - t * 0.2) + sin(t * 7.0 + 1.0) * H * 0.025);
}
void main() {
    vec2 uv = qt_TexCoord0;
    float W = res.x;
    float H = res.y;
    float k = H / 900.0;
    vec2 px = uv * res;
    float hu = hue;
    float sat = saturation;
    float t = uv.y;
    vec3 col = t < 0.55 ? mix(hsl(hu, sat * 0.6, 0.13), hsl(hu, sat * 0.5, 0.3), t / 0.55)
                        : mix(hsl(hu, sat * 0.5, 0.3), hsl(hu, sat * 0.4, 0.2), (t - 0.55) / 0.45);
    // drifting cloud bands (radial, upper 60 %)
    if (px.y < H * 0.6) {
        vec3 cc = hsl(hu, sat * 0.3, 0.55);
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float cy = H * (0.08 + fi * 0.07);
            float cx = mod(time * (4.0 + fi * 2.0) * k + fi * 397.0 * k, W * 1.6) - W * 0.3;
            float a = 0.09 * max(0.0, 1.0 - length(px - vec2(cx, cy)) / (W * 0.4));
            col = mix(col, cc, a);
        }
    }
    // ridge layers, far to near, each followed by its fog band
    for (int l = 0; l < 5; l++) {
        float kf = float(l);
        float f = kf / 4.0;
        float base = H * (0.4 + f * 0.24);
        float amp = H * (0.2 - f * 0.07);
        float ry = base - pow(max(0.0, ridgeN(uv.x, kf)), 1.25) * amp;
        float aa = smoothstep(ry - 0.7, ry + 0.7, px.y);
        float g = clamp((px.y - (base - amp)) / (H - (base - amp)), 0.0, 1.0);
        vec3 lc = mix(hsl(hu, sat * 0.5, 0.34 - f * 0.22), hsl(hu, sat * 0.5, 0.2 - f * 0.14), g);
        col = mix(col, lc, aa);
        if (l == 4 && aa > 0.0) {
            // contour hairlines on the near ground: only the few lines whose band can reach this row
            float rel = px.y - (base - amp * 0.6);
            float hl = 0.0;
            for (int c = 0; c < 22; c++) {
                float fc = float(c);
                float off = fc * (14.0 + fc * 0.9) * k;
                if (rel < off - 1.0 || rel > off + 35.0 * k) continue;
                float yy = off + vnoise(vec2(uv.x * 3.0 + fc * 0.25, 9.7)) * 34.0 * k;
                hl = max(hl, 1.0 - smoothstep(0.3, 1.2, abs(rel - yy)));
            }
            col = mix(col, hsl(hu, sat, 0.75), 0.1 * hl * aa);
        }
        float fy = clamp((px.y - (base - amp)) / (amp + 40.0 * k), 0.0, 1.0);
        float inBand = step(base - amp, px.y) * step(px.y, base + 40.0 * k);
        col = mix(col, hsl(hu, sat * 0.3, 0.61), fy * (0.26 - f * 0.17) * inBand);
    }
    // the route: y is a function of x, so the distance is |dy| over the local slope
    float rt = clamp((px.x / W - 0.08) / 0.84, 0.0, 1.0);
    float ryR = routeAt(rt, W, H).y;
    float slope = (-0.2 * H + cos(rt * 7.0 + 1.0) * 7.0 * H * 0.025) / (0.84 * W);
    float norm = sqrt(1.0 + slope * slope);
    float dR = abs(px.y - ryR) / norm;
    float onRoute = step(0.08 * W, px.x) * step(px.x, 0.92 * W);
    float dash = step(mod(px.x * norm, 8.0 * k), 2.0 * k);
    col = mix(col, accent.rgb, 0.55 * dash * onRoute * (1.0 - smoothstep(0.4, 1.2, dR)));
    for (int j = 0; j < 3; j++) {
        float wt = j == 0 ? 0.125 : (j == 1 ? 0.425 : 0.7);
        vec2 wpt = routeAt(wt, W, H);
        vec2 d = abs(px - wpt);
        float dd = abs((d.x + d.y) - 5.0 * k) * 0.7071;
        col = mix(col, accent.rgb, 0.85 * (1.0 - smoothstep(0.4, 1.2, dd)));
    }
    // marker hops point to point (the sandbox steps through the 41 route samples at 0.8 per second)
    vec2 mk = routeAt(floor(mod(time * 0.8, 40.0)) / 40.0, W, H);
    float mr = (2.6 + sin(time * 4.0)) * k;
    col = mix(col, accent2.rgb, 0.9 * (1.0 - smoothstep(mr - 0.7, mr + 0.7, length(px - mk))));
    // rain: drops on a sheared grid that falls at ~520 px/s and drifts right; two layers at different speeds
    vec3 rc = hsl(hu, sat * 0.3, 0.85);
    vec2 rdir = normalize(vec2(-4.0, 14.0));
    for (int r = 0; r < 2; r++) {
        float fr = float(r);
        vec2 cellSz = vec2(38.0, 64.0) * k * (1.0 + fr * 0.35);
        vec2 q = px - vec2(time * 60.0 * (0.7 + fr * 0.2), time * 520.0 * (0.75 + fr * 0.15)) * k;
        q.x += q.y * (4.0 / 14.0);
        vec2 c = floor(q / cellSz);
        vec2 h = hash22(c + vec2(fr * 13.0, seed));
        vec2 head = (c + vec2(h.x, h.y * 0.7)) * cellSz;
        vec2 rel = q - head;
        float along = rel.y;
        float across = abs(rel.x) ;
        float drop = step(0.0, along) * step(along, 14.5 * k) * (1.0 - smoothstep(0.3, 0.9, across));
        col = mix(col, rc, 0.14 * drop);
    }
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
