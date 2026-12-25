#version 440
// radio-host.frag — a radio host in the theme's ink (modules/radio/RadioHost.qml). `was` and `now` are sheets of three pictures under
// each other, mouth shut to open: alpha is how lit a point is, a red cast says it glows in the second ink. Between two hosts, and
// between two stations, the picture crumbles into ash and gathers again.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float mouth;     // 0 shut .. 2 open
    float turn;      // 0 the host before .. 1 this one
    float loose;     // 0 a clear station .. 1 only static
    float time;
    float grain;     // the size of a speck of ash, in the picture's own points
    vec2 size;
    vec4 ink;
    vec4 glow;
};
layout(binding = 1) uniform sampler2D was;
layout(binding = 2) uniform sampler2D now;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float soft(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y); }
// x: how lit, y: how much of it glows
vec2 lit(sampler2D sheet, vec2 uv) {
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec2(0.0);
    float m = clamp(mouth, 0.0, 2.0), a = min(1.0, floor(m)), y = clamp(uv.y, 0.003, 0.997);
    vec4 p = mix(textureLod(sheet, vec2(uv.x, (y + a) / 3.0), 0.0), textureLod(sheet, vec2(uv.x, (y + a + 1.0) / 3.0), 0.0), m - a);
    return vec2(p.a, p.a > 0.02 ? clamp((1.0 - p.g / p.a) * 4.0, 0.0, 1.0) : 0.0);
}

void main() {
    vec2 at = qt_TexCoord0 * size, cell = floor(at / grain);
    float h = hash(cell), k = hash(cell + 71.0), drift = soft(at / 26.0 + vec2(0.0, time * 0.25));
    // another host: patches let go one after the other, blow off to the side and settle as the new one
    float p = smoothstep(drift * 0.45, drift * 0.45 + 0.55, turn), away = sin(p * 3.14159);
    float fall = max(away, loose * loose);
    vec2 blown = vec2((drift - 0.35) * 60.0 + (h - 0.5) * 34.0, -(10.0 + 46.0 * k) * drift) * fall;
    blown.x += loose * 9.0 * sin(floor(at.y / 5.0) * 0.7 + time * 8.0) * step(0.55, soft(vec2(at.y / 9.0, time * 3.0)));      // the picture tears like a weak signal
    vec2 uv = (at - blown) / size;
    vec2 v = mix(lit(was, uv), lit(now, uv), step(k, p));
    // what has let go is loose specks, no longer a surface
    v.x *= mix(1.0, step(h, 0.62) * (0.35 + 0.9 * k), smoothstep(0.08, 0.5, fall)) * (1.0 - 0.9 * smoothstep(0.55, 1.0, loose));
    float beat = floor(time * 14.0), snow = step(0.93 - 0.05 * loose, hash(cell + beat * 7.13)) * (0.25 + 0.6 * k) * smoothstep(0.05, 0.9, loose) * smoothstep(0.0, 0.35, qt_TexCoord0.x);
    float a = clamp(max(v.x, snow), 0.0, 1.0) * qt_Opacity;
    vec3 paint = mix(ink.rgb, glow.rgb, v.y * step(snow, v.x));
    fragColor = vec4(paint * a, a);
}
