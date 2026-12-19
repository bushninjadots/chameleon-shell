#version 440
// inkform-ring.frag — GPU Arrival circular living-ink ring: poised, calm contour that
// draws live background wallpaper pigment & inward radial strands directly into the C-arc.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    vec2 ringCenter;
    float ringRadius;
    float time;
    float ringAlpha;
    float mouseStrength;
    vec2 mousePos;
    vec4 baseColor;
    vec4 inkColor;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
    float hasBgTex;
    vec2 mouseVel;
    float glyphMode;
#ifdef ARRIVAL_CORE
    float rimBias; // keep agent arcs outside album artwork
    vec4 evolution; // previous glyph, blend, compression, burst progress
    vec4 echoData;  // memory, bass, transfer (-1 if absent), intensity
    vec4 strands;   // count, two bits per terminal, phase, notification
    float haloFloor; // least halo opacity behind the ring: 0 for desktop widgets (no backing), 0.16 elsewhere
#endif
};
layout(binding = 1) uniform sampler2D bgTex;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.54;
    for (int i = 0; i < 4; i++) {
        v += a * vnoise(p);
        p = p * 2.09 + vec2(13.7, 7.9);
        a *= 0.5;
    }
    return v;
}

float ringContour(float a, float lane, float t) {
    return 1.0
        + 0.008 * sin(t * 0.24)
        + 0.024 * sin(3.0 * a + 0.8 + t * 0.13)
        + 0.020 * sin(5.0 * a + 2.0 - t * 0.10)
        + 0.011 * cos(9.0 * a + t * 0.18)
        + (0.016 + 0.009 * sin(4.0 * a)) * sin(7.0 * a + lane * 3.0 + t * 0.28)
        + 0.009 * sin(13.0 * a + lane * 4.0 - t * 0.15);
}

const float TAU = 6.28318530718;
const int FORMS = 11;

// Radius, brush width and coverage in normalized ring space. Choose the
// nearest turn before applying the shared pigment, fibres and pointer wake.
vec3 stroke(int k, vec2 p, float a, float r, float t) {
    float u = a / TAU;
    if (k == 0) { // Crescent: broad back, two fine tips
        float tip = smoothstep(0.65, 1.65, min(a, TAU - a));
        return vec3(0.91, 0.18 + 1.22 * tip, smoothstep(0.60, 0.92, min(a, TAU - a)));
    }
    if (k == 1) return vec3(0.96, 0.76, 1.0); // Halo
    if (k == 2) { // Eclipse: opposing arcs on different orbits
        float s = sin(a + 0.22 * t);
        return vec3(s > 0.0 ? 1.01 : 0.68, 0.58 + 0.45 * abs(s), smoothstep(0.27, 0.56, abs(s)));
    }
    if (k == 3) { // Trilobe
        float petal = cos(3.0 * a - 0.26 * t);
        return vec3(0.82 + 0.255 * petal, 0.9 - 0.26 * petal, 1.0);
    }
    if (k == 4) { // Spiral: one continuous stroke over two turns
        float inner = 0.12 + 0.47 * u;
        float turn = step(inner + 0.235, r);
        float progress = (u + turn) * 0.5;
        return vec3(inner + turn * 0.47, 0.36 + 0.43 * progress, smoothstep(0.0, 0.05, progress));
    }
    if (k == 5) { // Fracture: seven offset shards
        float shard = u * 7.0 + 0.18 * sin(3.0 * a);
        float seed = hash21(vec2(floor(shard), 7.0));
        float f = fract(shard);
        return vec3(0.69 + seed * 0.39 + f * 0.08, 1.28 - 0.85 * f, smoothstep(0.09, 0.20, f) * (1.0 - smoothstep(0.78, 0.92, f)));
    }
    if (k == 6) { // Bloom: swept petals with an irregular reach
        float ray = 0.5 + 0.5 * cos(9.0 * a - 2.7 * r + 0.28 * t);
        return vec3(0.59 + ray * ray * (0.39 + 0.12 * sin(4.0 * a)), 0.72 + 0.29 * ray, 1.0);
    }
    if (k == 7) { // Vortex: three intertwined blades
        float blade = fract(u * 3.0 + 0.055 * t - r * 0.68);
        return vec3(0.10 + 0.98 * blade, 0.40 + 0.94 * blade, 1.0 - smoothstep(0.87, 1.0, blade));
    }
    if (k == 8) { // Binary: two interlocked elliptical orbits
        vec2 q = vec2(0.86 * p.x - 0.51 * p.y, 0.51 * p.x + 0.86 * p.y);
        vec2 axis = vec2(q.x, q.y * 1.18);
        float left = length(axis + vec2(0.39, 0.0)) - 0.61;
        float right = length(axis - vec2(0.39, 0.0)) - 0.61;
        float d = abs(left) < abs(right) ? left : right;
        return vec3(r - d, 0.72, 1.0);
    }
    if (k == 9) { // Logogram: a broken seal with a forked brush mark
        float seal = 0.86 + 0.082 * sin(5.0 * a) + 0.047 * cos(11.0 * a);
        float stem = abs(p.x + 0.22 * p.y + 0.10) + max(0.0, abs(p.y + 0.12) - 0.84);
        float fork = abs(p.y + 0.87 * p.x - 0.06) * 0.75 + max(0.0, abs(p.x - 0.19) - 0.51);
        float branch = min(stem, fork);
        if (branch < abs(r - seal)) return vec3(r - branch, stem < fork ? 0.66 : 0.41, 1.0);
        return vec3(seal, 0.82 + 0.42 * sin(a * 3.0), smoothstep(0.36, 0.61, min(a, TAU - a)));
    }
    // Nebula: scattered grains in a broken, drifting belt
    vec2 cell = p * 16.0 + vec2(sin(p.y * 13.0), cos(p.x * 11.0)) * 0.26;
    float seed = hash21(floor(cell));
    vec2 jitter = vec2(seed, hash21(floor(cell) + 37.0)) - 0.5;
    float dotInk = 1.0 - smoothstep(0.12, 0.55, length(fract(cell) - 0.5 - jitter * 0.56));
    float cloud = smoothstep(-0.88, 0.24, sin(3.0 * a + t * 0.3) + 0.53 * cos(8.0 * a));
    return vec3(0.82 + 0.10 * cos(4.0 * a), 1.72, cloud * (0.17 + 1.68 * dotInk * step(0.29, seed)));
}

vec3 glyphStroke(float mode, vec2 erel, float R, float a, float r, float wake, float mvNorm) {
    vec3 brush;
    if (mode < 0.5) {
        float phase = mod(time * 0.085 + wake * 0.12 + mvNorm * 0.18, float(FORMS));
        int i = int(floor(phase));
        brush = stroke(i, erel / R, a, r / R, time);
        float blend = smoothstep(0.15, 0.85, fract(phase));
        if (blend > 0.0)
            brush = mix(brush, stroke(i + 1 == FORMS ? 0 : i + 1, erel / R, a, r / R, time), blend);
    } else {
        brush = stroke(clamp(int(round(mode)) - 1, 0, FORMS - 1), erel / R, a, r / R, time);
    }
    return brush;
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 px = qt_TexCoord0 * size;

    float R = max(ringRadius, 36.0);

    // Fluid pointer wake: velocity-aligned sweep + trailing eddy curl + wider proximity sensing
    vec2 md = px - mousePos;
    float mDist = length(md);
    vec2 mv = clamp(mouseVel, vec2(-32.0), vec2(32.0));
    float mvNorm = clamp(length(mv) / 14.0, 0.0, 1.0);
    float wakeR = clamp(R * 1.28, 36.0, 158.0);
    float wake = exp(-pow(mDist / wakeR, 2.0)) * clamp(mouseStrength, 0.0, 1.0);
    float wakeWide = exp(-pow(mDist / (wakeR * 1.45), 2.0)) * clamp(mouseStrength, 0.0, 1.0);
    vec2 tang = mDist > 0.5 ? vec2(-md.y, md.x) / mDist : vec2(0.0, 1.0);
    vec2 samplePx = px - md * (0.48 * wake) - mv * (0.95 * wakeWide) + tang * (11.0 * wake * (0.55 + 0.85 * mvNorm) * sin(time * 1.45 + mDist * 0.055));

    vec2 rel = samplePx - ringCenter;
    vec2 erel = vec2(rel.x, rel.y / 0.94);
    float r = length(erel);
    float a = atan(erel.y, erel.x);
    if (a < 0.0) a += 6.28318530718;

    vec3 brush = glyphStroke(glyphMode, erel, R, a, r, wake, mvNorm);
#ifdef ARRIVAL_CORE
    if (evolution.y < 1.0)
        brush = mix(glyphStroke(evolution.x, erel, R, a, r, wake, mvNorm), brush, evolution.y);
    float pulse = sin(3.14159265 * evolution.w);
    float energy = echoData.w;
    float bass = echoData.y * energy;
    brush.x *= 1.0 - 0.74 * evolution.z + 0.15 * pulse * energy;
    brush.x += bass * (0.068 + 0.075 * sin(13.0 * a + time)) + 0.05 * echoData.x * energy * sin(6.0 * a - strands.z);
    brush.y *= 1.0 + 0.28 * bass - 0.43 * pulse * energy;
    if (rimBias > 0.0) {
        brush.x = 0.83 + 0.25 * smoothstep(0.12, 1.15, brush.x);
        brush.y *= 0.72;
    }
    if (echoData.z >= 0.0) {
        float arc = fract(a / TAU + 0.25);
        brush.z *= 0.16 + 0.84 * (1.0 - smoothstep(echoData.z, echoData.z + 0.012, arc));
    }
#endif
    float shapeR = brush.x;
    float gap = brush.z;
    float density = 0.62 + 0.34 * sin(a * 3.0 + 1.0) + 0.10 * sin(a * 11.0 - time * 0.14);
    float bandWidth = max(0.050, 0.070 + 0.14 * density);
    float contour0 = shapeR * ringContour(a, 0.0, time);
    float lane = clamp((r / R - contour0) / bandWidth, -2.5, 2.5);
    float targetR = R * shapeR * ringContour(a, lane, time);
    float distR = abs(r - targetR);
    float halfW = max(1.0, R * bandWidth * brush.y);

    vec2 uv = vec2(a * 4.2, lane * 2.1);
    vec2 warp = vec2(fbm(uv + vec2(time * 0.08, -time * 0.10)), fbm(uv + vec2(4.7 - time * 0.05, 2.1 + time * 0.06)));
    float swirl = fbm(uv + 1.8 * warp + vec2(time * 0.13, -time * 0.05));
    float fine = fbm(vec2(a * 15.0 - time * 0.14, lane * 6.5 + 1.3 * swirl));

    float mist = exp(-pow(distR / max(halfW * 1.15, 1.0), 2.0));
    float coreStroke = exp(-pow(distR / max(halfW * 0.62, 1.0), 2.0)) * smoothstep(0.16, 0.60, swirl);
    float filament = exp(-pow(distR / max(halfW * 0.94, 1.0), 2.0)) * smoothstep(0.24, 0.68, fine);
    float outerPull = exp(-pow(distR / max(halfW * 2.5, 1.0), 2.0)) * smoothstep(0.26, 0.72, swirl) * 0.25;
    float radialStrands = step(targetR, r)
                        * exp(-pow((r - targetR) / max(halfW * 3.4, 1.0), 2.0))
                        * smoothstep(0.38, 0.76, fbm(vec2(a * 28.0, (r / R) * 4.2 + time * 0.30)))
                        * 0.30 * clamp(hasBgTex, 0.0, 1.0);

    float speckA = hash21(floor((samplePx + vec2(sin(time * 0.16 + a) * 6.0, cos(time * 0.14 - a) * 5.0)) * 0.55));
    float outerBand = exp(-pow((distR - halfW * 0.72) / max(halfW * 0.98, 1.0), 2.0));
    float droplets = step(0.958 - wake * 0.055, speckA) * outerBand * 0.68;

    float ringInk = gap * clamp(mist * 0.44 + coreStroke * 0.94 + filament * 0.60 + outerPull + radialStrands + droplets + wake * mist * (0.28 + 0.22 * mvNorm), 0.0, 1.0) * clamp(ringAlpha, 0.0, 1.0);

#ifdef ARRIVAL_CORE
    // Each terminal owns one angular sector, avoiding a loop over all agents per pixel.
    float unitR = r / R;
    float extra = 0.0;
    float attention = 0.0;
    if (strands.x < 0.0) { // compact waiting indicator
        attention = 1.0;
        extra = 1.0 - smoothstep(0.10, 0.21, unitR);
    } else if (strands.x > 0.0) {
        float sector = a / TAU * strands.x;
        float id = floor(sector);
        float state = mod(floor(strands.y / exp2(2.0 * id)), 4.0);
        float u = fract(sector);
        float wave = sin(TAU * u + id * 1.7 - strands.z);
        float strandR = 0.52 + 0.075 * wave;
        float width = 0.044;
        if (state < 0.5) { strandR = 0.43; width = 0.03; } // idle
        else if (state < 1.5) strandR += 0.12 * sin(TAU * u - strands.z); // working
        else if (state < 2.5) { strandR = 0.58; width = 0.065; } // finished
        else { strandR = 0.52 + 0.23 * abs(wave); width = 0.078; attention = 1.0; }
        strandR = mix(strandR, 0.84 + 0.34 * (strandR - 0.43), rimBias);
        float arc = smoothstep(0.025, 0.11, min(u, 1.0 - u));
        extra = arc * (1.0 - smoothstep(width * 0.4, width + 0.028, abs(unitR - strandR)));
    }
    if (echoData.x > 0.0) {
        float arc = sin(2.0 * a + strands.z);
        float scar = abs(unitR - (0.69 + 0.18 * arc));
        extra = max(extra, echoData.x * smoothstep(0.12, 0.85, arc) * (1.0 - smoothstep(0.01, 0.08, scar)));
    }
    if (strands.w > 0.0) {
        vec2 satellite = vec2(cos(strands.z), sin(strands.z)) * mix(0.78, 0.97, rimBias);
        float d = abs(length(erel / R - satellite) - mix(0.20, 0.12, rimBias));
        extra = max(extra, strands.w * (1.0 - smoothstep(0.025, 0.083, d)));
    }
    if (evolution.w > 0.0 && evolution.w < 1.0) {
        float front = 0.18 + 1.15 * evolution.w;
        float seed = hash21(vec2(floor(a * 6.0), 0.5));
        float drop = abs(unitR - front + 0.32 * seed);
        extra = max(extra, pulse * (1.0 - smoothstep(0.015, 0.075, drop)) * smoothstep(0.28, 0.66, seed));
    }
    extra *= energy * ringAlpha;
    ringInk = max(ringInk, extra);
    // Keep the cutout fixed even when the pointer distorts the ink.
    if (rimBias > 0.0)
        ringInk *= smoothstep(0.73, 0.82, length(px - ringCenter) / R);
#endif

    // Calm Matugen prismatic blend + outward radial background pigment suction
    float pMix = 0.5 + 0.5 * sin(a * 2.0 + time * 0.28 + swirl * 2.0);
    float tMix = 0.5 + 0.5 * cos(a * 3.0 - time * 0.22);
    vec3 prism = mix(mix(primaryColor.rgb, secondaryColor.rgb, pMix), tertiaryColor.rgb, tMix * 0.48);
    vec3 ringTone = mix(inkColor.rgb, prism, 0.48 + 0.28 * smoothstep(0.32, 0.78, swirl));
    ringTone = mix(ringTone, mix(inkColor.rgb, primaryColor.rgb, 0.72), clamp(wake * (0.45 + 0.30 * mvNorm), 0.0, 0.88));

#ifdef ARRIVAL_CORE
    ringTone = mix(ringTone, mix(secondaryColor.rgb, inkColor.rgb, 0.34 + 0.52 * attention), extra);
#endif
    float bgMix = clamp(hasBgTex, 0.0, 1.0);
    vec3 bgPigment = prism;
    if (bgMix > 0.05) {
        vec2 outDir = r > 1.0 ? (rel / r) : vec2(1.0, 0.0);
        vec2 drawUv = clamp(qt_TexCoord0 + outDir * (0.055 + 0.065 * swirl) + (warp - vec2(0.5)) * 0.045, vec2(0.01), vec2(0.99));
        vec3 bgRaw = texture(bgTex, drawUv).rgb;
        bgPigment = mix(bgRaw, max(bgRaw, vec3(0.22)), 0.28);
        ringTone = mix(ringTone, mix(bgPigment, inkColor.rgb, 0.24), 0.58 * bgMix);
    }

    float edgeX = smoothstep(0.0, 0.08, qt_TexCoord0.x) * smoothstep(1.0, 0.92, qt_TexCoord0.x);
    float edgeY = smoothstep(0.0, 0.09, qt_TexCoord0.y) * smoothstep(1.0, 0.91, qt_TexCoord0.y);
    float edgeFade = edgeX * edgeY;

    vec2 rDiff = (px - ringCenter) / max(R * 2.15, 1.0);
    float focusGlow = exp(-dot(rDiff, rDiff) * 1.45);
    vec2 lDiff = (px - vec2(size.x * 0.76, size.y * 0.50)) / max(size * vec2(0.24, 0.38), vec2(1.0));
    float listGlow = exp(-dot(lDiff, lDiff) * 1.25) * 0.85;
    float halo = clamp(max(focusGlow, listGlow), 0.0, 1.0) * edgeFade;

    vec3 haloColor = mix(prism, bgPigment, 0.42 * bgMix);
    vec3 bg = mix(baseColor.rgb, haloColor, clamp(focusGlow * 0.14 * edgeFade, 0.0, 0.20));
    float inkMask = clamp(ringInk * edgeFade, 0.0, 0.96);
    vec3 col = mix(bg, ringTone, inkMask);
#ifdef ARRIVAL_CORE
#define HALO_FLOOR haloFloor
#else
#define HALO_FLOOR 0.16
#endif
    float haloA = halo * clamp(baseColor.a * 1.25, HALO_FLOOR, 0.56);
    float outAlpha = clamp(max(haloA, inkMask * 0.95), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(col * outAlpha, outAlpha);
}
