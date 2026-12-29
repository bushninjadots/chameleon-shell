#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-skull-bone.frag — the Skull look: one bone. Its drawing holds no colours but shares: red bone, green lamp light, blue
// the ground's colour round the edge; so it takes any wallpaper's. Relief: green the eye sockets, blue the mouth or the jaw's front.
layout(location = 0) in vec2 vTex;
layout(location = 1) in vec3 vFace;
layout(location = 2) in vec2 vUnit;
layout(location = 0) out vec4 fragColor;
#include "visuals-skull.glsl"
layout(binding = 1) uniform sampler2D art;
layout(binding = 2) uniform sampler2D relief;

void main() {
    vec4 pic = texture(art, vTex);
    if (pic.a < 0.004) { fragColor = vec4(0.0); return; }
    vec3 x = pic.rgb / pic.a;
    vec3 m = texture(relief, vTex).rgb;
    vec2 p = vTex * at.zw - pivot.xy;
    float kick = exp(-beat * 7.0), loudly = finger.w;
    // a light where the pointer is
    vec3 l = normalize(vec3(clamp((finger.xy - at.xy) / 420.0, vec2(-1.6, -1.4), vec2(1.6, 1.4)), 0.75));
    float lit = max(dot(normalize(vFace), l), 0.0), key = 0.80 + 0.5 * lit + 0.25 * pow(lit, 6.0);
    float g = x.g * lamp.w;
    if (pivot.z > 0.5) {                     // an ember deep in each socket, and the lamp in the mouth
        vec2 a = p - eyes.xy, b = p - eyes.zw;
        float d = min(dot(a, a), dot(b, b)), eye = 0.60 + 0.55 * loudly + 0.45 * kick + 0.5 * shock.w;
        g = mix(g, g * (0.35 + 0.5 * eye) + eye * (0.9 * exp(-d / 700.0) * (0.12 + 1.2 * x.r + 0.6 * x.g) + 0.55 * exp(-d / 60.0)), m.g);
        float far = length(vUnit - lamp.xy);
        g += m.b * exp(-far * far / (lamp.z * lamp.z * 7.0 + 1.0)) * (0.35 + 0.9 * x.r) * lamp.w;
        g = max(g, m.b * smoothstep(1.0, -1.0, far - lamp.z) * 1.2);
    }
    g = min(g, 1.0);
    vec3 glow = light.rgb * mix(vec3(0.74, 0.90, 0.92), vec3(1.0), smoothstep(0.0, 0.8, g));
    vec3 c = mix(x.r * bone.rgb * key + x.b * ground.rgb, glow, g);
    float on = pivot.w > 0.5 ? m.b : 1.0;
    fragColor = vec4(min(c, vec3(1.0)), 1.0) * pic.a * on * qt_Opacity;
}
