#version 440
// wall-card — SDF card mask shader for Inkplate spatial views:
// 0=round rect, 1=chamfer, 2=pointy hex, 3=skew blade, 4=diamond, 5=rhombus, 6=tri-up, 7=tri-down.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    float shapeKind;
    float cornerRadius;
    float borderWidth;
    float skewPx;
    float dimFactor;
    float glowMix;
    vec4 borderColor;
    vec4 glowColor;
};

layout(binding = 1) uniform sampler2D source;

float sdRoundRect(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - max(b - r, vec2(0.0));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sdChamferRect(vec2 p, vec2 b, float c) {
    vec2 a = abs(p);
    float box = max(a.x - b.x, a.y - b.y);
    float diag = (a.x + a.y - (b.x + b.y - c)) * 0.70710678;
    return max(box, diag);
}

float sdPointyHex(vec2 p, vec2 b, float r) {
    const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
    vec2 q = abs(p.yx);
    float rad = max(4.0, min(b.x / 0.866025404, b.y) * 0.96 - r);
    q -= 2.0 * min(dot(k.xy, q), 0.0) * k.xy;
    q -= vec2(clamp(q.x, -k.z * rad, k.z * rad), rad);
    return length(q) * sign(q.y) - r;
}

float sdDiamond(vec2 p, vec2 b, float r) {
    vec2 q = abs(p);
    vec2 hb = max(b - r, vec2(2.0));
    float nd1 = q.x * hb.x - q.y * hb.y;
    float nd2 = hb.x * hb.x - hb.y * hb.y;
    float h = clamp((-2.0 * nd1 + nd2) / max(dot(hb, hb), 1e-4), -1.0, 1.0);
    float d = length(q - 0.5 * hb * vec2(1.0 - h, 1.0 + h));
    return d * sign(q.x * hb.y + q.y * hb.x - hb.x * hb.y) - r;
}

float sdTri(vec2 p, vec2 b, float flip, float r) {
    vec2 hb = max(b - r, vec2(2.0));
    vec2 pt = vec2(abs(p.x), p.y * flip);
    vec2 q = pt - vec2(0.0, -hb.y);
    vec2 e = vec2(hb.x, 2.0 * hb.y);
    vec2 w1 = q - e * clamp(dot(q, e) / max(dot(e, e), 1e-4), 0.0, 1.0);
    vec2 w2 = vec2(max(q.x - hb.x, 0.0), q.y - 2.0 * hb.y);
    float s = max(q.x * e.y - q.y * e.x, q.y - 2.0 * hb.y);
    float d = sqrt(min(dot(w1, w1), dot(w2, w2)));
    return (s > 0.0 ? d : -min(length(w1), abs(q.y - 2.0 * hb.y))) - r;
}

void main() {
    vec2 sz = max(itemSize, vec2(4.0));
    vec2 halfSz = sz * 0.5;
    vec2 p = (qt_TexCoord0 - 0.5) * sz;
    float r = clamp(cornerRadius, 0.0, min(halfSz.x, halfSz.y) * 0.45);
    float d;
    if (shapeKind < 0.5) {
        d = sdRoundRect(p, halfSz - 0.5, r);
    } else if (shapeKind < 1.5) {
        d = sdChamferRect(p, halfSz - 0.5, r);
    } else if (shapeKind < 2.5) {
        d = sdPointyHex(p, halfSz - 0.5, min(r, 8.0));
    } else if (shapeKind < 3.5) {
        float sk = clamp(skewPx, -halfSz.x * 0.55, halfSz.x * 0.55);
        vec2 sp = vec2(p.x + (p.y / max(halfSz.y, 1.0)) * sk, p.y);
        vec2 bh = vec2(max(4.0, halfSz.x - abs(sk) - 0.5), halfSz.y - 0.5);
        d = sdRoundRect(sp, bh, min(r, bh.x * 0.5));
    } else if (shapeKind < 4.5) {
        d = sdDiamond(p, halfSz - 0.5, min(r, 6.0));
    } else if (shapeKind < 5.5) {
        d = sdDiamond(p, vec2(halfSz.x, halfSz.y * 0.84) - 0.5, min(r, 6.0));
    } else if (shapeKind < 6.5) {
        d = sdTri(p, halfSz - 0.5, 1.0, min(r, 4.0));
    } else {
        d = sdTri(p, halfSz - 0.5, -1.0, min(r, 4.0));
    }

    float aa = max(1.0, fwidth(d));
    float mask = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec4 tex = texture(source, qt_TexCoord0);
    vec3 col = tex.rgb * (1.0 - clamp(dimFactor, 0.0, 0.8));
    col = mix(col, glowColor.rgb, clamp(glowMix, 0.0, 1.0) * 0.14);

    float bw = max(0.0, borderWidth);
    float bBand = bw > 0.0 ? smoothstep(-bw - aa, -bw + aa * 0.5, d) * borderColor.a : 0.0;
    vec3 outCol = mix(col, borderColor.rgb, bBand);
    float alpha = mask * max(tex.a, bBand) * qt_Opacity;
    fragColor = vec4(outCol * alpha, alpha);
}
