#version 440
// prism-rim.frag — the 1–1.5px prismatic chrome rim (design/master-spec.md §2.2). `source` is the rim's stroke as a mask
// (PrismRim.qml layer). The three theme colours run round the rim in OKLab, it is brightest where it faces the light,
// answers with a weaker glow on the side opposite the light, and a press sends one glint from the top left to the
// bottom right (pressGlint, §2.4; 0 or 1 = rest).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;     // px
    vec2 lightLocal;   // light in this item's px coords
    vec4 colorA;       // opaque sRGB: primary
    vec4 colorB;       // tertiary
    vec4 colorC;       // secondary
    float intensity;   // overall rim strength 0..1
    float baseLevel;   // rim alpha away from the light 0..1
    float echo;        // strength of the answering glow opposite the light 0..1
    float pressGlint;  // 0..1 one-shot rim sweep; 0 or 1 = off
};
layout(binding = 1) uniform sampler2D source;

const float PI = 3.14159265;

vec3 srgbToLinear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 linearToSrgb(vec3 c) {
    c = max(c, vec3(0.0));
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
vec3 linearToOklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    l = pow(max(l, 0.0), 1.0 / 3.0); m = pow(max(m, 0.0), 1.0 / 3.0); s = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s);
}
vec3 oklabToLinear(vec3 c) {
    float l = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z;
    float m = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z;
    float s = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z;
    l = l * l * l; m = m * m * m; s = s * s * s;
    return vec3( 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}

void main() {
    float mask = texture(source, qt_TexCoord0).a;
    if (mask <= 0.001) { fragColor = vec4(0.0); return; }

    vec2 size = max(itemSize, vec2(1.0));
    vec2 p = qt_TexCoord0 * size;
    vec2 q = qt_TexCoord0 * 2.0 - 1.0;                    // -1..1 across the item, whatever its proportions
    // Which way the rim faces: square to the nearest side, but leaning a third towards the straight line from the centre,
    // so along a wide bar the light runs on instead of standing still between the corners.
    vec2 side = q * q * q * q * q * size.yx;
    vec2 ray = length(q) > 1e-5 ? normalize(q) : vec2(0.0, -1.0);
    vec2 face = normalize(mix(length(side) > 1e-5 ? normalize(side) : vec2(0.0, -1.0), ray, 0.35));

    vec2 toLight = lightLocal - p;
    vec2 l = length(toLight) > 1e-3 ? normalize(toLight) : -face;
    float toward = dot(face, l);
    float facing = max(toward, 0.0);
    float answer = clamp(echo, 0.0, 1.0) * pow(max(-toward, 0.0), 8.0);
    float t = clamp(0.5 + 0.5 * (face.x * l.y - face.y * l.x), 0.0, 1.0);

    vec3 a = linearToOklab(srgbToLinear(colorA.rgb));
    vec3 b = linearToOklab(srgbToLinear(colorB.rgb));
    vec3 c = linearToOklab(srgbToLinear(colorC.rgb));
    vec3 lab = t < 0.5 ? mix(a, b, t * 2.0) : mix(b, c, t * 2.0 - 1.0);

    float glintHit = 0.0;
    if (pressGlint > 0.0 && pressGlint < 1.0) {
        float s = (p.x + p.y) / (size.x + size.y);         // 0 at the top-left corner, 1 at the bottom-right
        float band = mix(-0.15, 1.15, pressGlint);
        glintHit = exp(-pow((s - band) / 0.07, 2.0)) * 0.85;
    }

    float spec = clamp(pow(facing, 6.0) + answer * 0.35 + glintHit, 0.0, 1.0);
    lab = vec3(mix(lab.x, 0.97, spec * 0.55), lab.yz * (1.0 - spec * 0.45));
    vec3 rgb = clamp(linearToSrgb(oklabToLinear(lab)), 0.0, 1.0);

    float lobe = max(facing * facing, answer * 0.45);
    float alpha = mask * clamp(intensity * mix(baseLevel, 1.0, lobe) + glintHit * 0.55, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(rgb * alpha, alpha);
}
