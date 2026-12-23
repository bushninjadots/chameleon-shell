#version 440
// inkwell-grains.vert — the ink in Inkwell's well (modules/inkwell/InkwellBody.qml): up to 16000 grains in one draw.
// GridMesh (cols x 1): quad q owns vertex columns 2q and 2q+1; the cell between two quads is a connector the fragment
// shader discards. Nothing is stored per grain: each one's place in the cover, the pool, the wall and the swirl is a
// closed-form function of its number, and the CPU only moves the blend between them. So a change of mind half-way (play,
// pause, play) turns round from where the ink is, and a settled well costs nothing.
// The cover's grains sit on a sunflower lattice: even spacing at every size, so the picture reads as clearly as the grain allows.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;     // rgb + straight alpha
layout(location = 1) out float vCol;      // column, for the connector discard
layout(location = 2) out vec3 vDot;       // px from the grain's centre, and its radius

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float count;       // grains in use (of the mesh's MAX)
    float cols;        // GridMesh columns (2 per grain)
    float rad;         // the well's radius, px
    vec2 centre;       // its centre, item px
    vec2 mouth;        // where ink leaves and enters on a song change, in radii from the centre
    vec4 shape;        // how much of each shape: cover, pool, wall, swirl
    vec2 cut;          // the missing quarter: its size 0..1, its corner by the signs
    vec2 signAt;       // where a sign stands, clear of that quarter
    float glyphK;      // how much the sign / the time / the number holds
    float level;       // the pool: 0 empty, 1 full
    float wave;        // the pool's surface, 0 still
    float pour;        // 0 in place, 1 all out by the mouth
    float side;        // which way it curls: 1 next, -1 previous
    float drain;       // the sleep timer: grains that have fallen away
    float front;       // the beat's ripple: its radius
    float kick;        // and its strength
    float sway;        // 0 paused, 1 playing
    float time;
    float spin;        // the swirl's angle
    float ptrK;        // the pointer's strength
    vec2 ptr;          // the pointer, in radii
    vec2 ptrV;         // and its speed
    float themed;      // 1: the theme's own ink instead of the cover's colours
    float light;       // 1: a light theme
    float grain;       // grain size, px
    vec4 textCol;
    vec4 inkA;
    vec4 floorCol;    // the well's floor: ink under a sign fades towards it
    vec4 glyphCol;
};
layout(binding = 1) uniform sampler2D cover;
layout(binding = 2) uniform sampler2D glyph;

out gl_PerVertex { vec4 gl_Position; };

const float PI = 3.14159265;

float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
float above(float y) { return 1.0 - (acos(y) - y * sqrt(max(0.0, 1.0 - y * y))) / PI; }   // share of the disc above height y (y down)
float heightOf(float share) {
    float a = -1.0, b = 1.0;
    for (int i = 0; i < 10; i++) { float m = (a + b) * 0.5; if (above(m) < share) a = m; else b = m; }
    return (a + b) * 0.5;
}
vec2 perp(vec2 v) { return vec2(-v.y, v.x); }

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5);
    float q = floor(col / 2.0);
    vec2 corner = vec2(mod(col, 2.0), qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vCol = col;
    vColor = vec4(0.0); vDot = vec3(0.0);
    if (q >= count) { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); return; }

    float s1 = h(q, 1.0), s2 = h(q, 2.0), s3 = h(q, 3.0);
    // ── home: the cover ──
    float r0 = sqrt((q + 0.5) / count) * 0.985, a0 = q * 2.39996323;
    vec2 jit = (vec2(s1, s2) - 0.5) * 0.22 * grain / rad;
    vec2 home = vec2(cos(a0), sin(a0)) * r0 + jit;
    vec3 tex = textureLod(cover, home * 0.5 + 0.5, 0.0).rgb;
    float lum = dot(tex, vec3(0.3, 0.59, 0.11));
    vec3 ink = light > 0.5 ? tex * 0.96 : tex * 1.04 + 0.025;
    if (themed > 0.5) {
        float l = light > 0.5 ? 1.0 - lum : lum;
        ink = l < 0.5 ? mix(mix(floorCol.rgb, inkA.rgb, 0.22), inkA.rgb, l * 2.0) : mix(inkA.rgb, textCol.rgb, (l - 0.5) * 2.0);
    }

    // ── the other shapes ──
    // pool: the same grains, let down level by level to the bottom of the well
    float u = above(clamp(home.y, -0.999, 0.999)), lv = clamp(level, 0.012, 0.995);
    float top = heightOf(1.0 - lv), py = heightOf(1.0 - lv + lv * u);
    float chord0 = sqrt(max(0.0004, 1.0 - home.y * home.y)), chord1 = sqrt(max(0.0004, 1.0 - py * py));
    vec2 pool = vec2(home.x / chord0 * chord1 * 0.985, py * 0.985);
    pool.y += sin(pool.x * 5.5 + time * 5.0) * wave * 0.035 * max(0.0, 1.0 - (pool.y - top) * 2.4);
    // wall: pressed out against the side
    vec2 dir = normalize(home + 1e-4);
    vec2 wall = dir * mix(0.90, 0.985, sqrt(s3));
    // swirl: three arms
    float su = pow(s1, 0.7), sa = su * 5.2 + floor(s2 * 3.0) * 2.0944 + (s3 - 0.5) * 0.55 * (1.2 - su) + spin;
    vec2 swirl = vec2(cos(sa), sin(sa)) * (0.12 + su * 0.82);

    // each grain sets off at its own moment
    float ord = 0.55 * s2 + 0.45 * (1.0 - u);
    vec4 k = clamp(shape * 1.65 - 0.65 * ord, 0.0, 1.0);
    k = k * k * (3.0 - 2.0 * k);
    k.x += 0.0004;
    k /= k.x + k.y + k.z + k.w;
    float turn = (s1 > 0.5 ? 1.0 : -1.0) * 0.9;
    vec2 pos = home * k.x + pool * k.y + wall * k.z + swirl * k.w
        + turn * (perp(pool - home) * k.y * k.x + perp(wall - home) * k.z * k.x + perp(swirl - home) * k.w * k.x);
    float alpha = 0.97 * k.x + 0.62 * k.y + 0.62 * k.z + (0.35 + 0.6 * su) * k.w;
    vec3 c = mix(ink, mix(inkA.rgb, textCol.rgb, s3 * 0.8), k.w);
    float size = grain * (0.92 + s1 * 0.22);

    // ── the beat, the drift and the pointer ──
    float r = length(pos), lift = 0.0;
    if (sway > 0.005 && r < 1.02) {
        float d = (r - front) / 0.15;
        lift = kick * exp(-d * d) * (1.0 - glyphK);
        float a = 0.010 * sway * sin(time * 0.7 + r * 5.0 + s2) * (1.0 - glyphK);
        pos = pos * (1.0 + lift * (1.02 - r) * 1.6) + perp(pos) * a;
    }
    if (ptrK > 0.003) {
        vec2 d = pos - ptr; float dd = dot(d, d);
        if (dd < 0.14) {
            float f = (1.0 - dd / 0.14); f *= f * ptrK;
            pos += (normalize(d + 1e-4) * 0.17 + perp(normalize(d + 1e-4)) * (s1 - 0.5) * 0.12 + ptrV * 0.05) * f;
            float rr = length(pos); if (rr > 0.985) pos *= 0.985 / rr;
        }
    }

    float signBy = mix(1.0, 0.72, abs(cut.x));          // and how large it is there

    // ── the sign: grains under it hold still in its colour, the ink around it keeps clear ──
    if (glyphK > 0.003) {
        vec2 lattice = vec2(cos(a0), sin(a0)) * r0;
        vec2 gp = (lattice - signAt) / signBy;
        float m = length(gp) < 0.9 && r0 < 0.95 ? textureLod(glyph, gp * 0.5 + 0.5, 0.0).a : 0.0;
        float gk = clamp(glyphK * 1.5 - 0.5 * s2, 0.0, 1.0); gk = gk * gk * (3.0 - 2.0 * gk);
        if (m > 0.4) {
            pos = mix(pos, lattice, gk) + turn * perp(lattice - pos) * gk * (1.0 - gk);
            c = mix(c, glyphCol.rgb, gk); alpha = mix(alpha, min(1.0, m * 1.15), gk); size = mix(size, grain * 1.12, gk);
        } else {
            // the pool closes over the places the sign's grains came from
            pos.x += (s1 - 0.5) * 0.42 * k.y * gk * chord1; pos.y += (s3 - 0.5) * 0.05 * k.y * gk;
            float rp = length(pos); if (rp > 0.985) pos *= 0.985 / rp;
            float near = textureLod(glyph, clamp((pos - signAt) / signBy * 0.5 + 0.5, 0.0, 1.0), 3.0).a;
            alpha *= 1.0 - 0.94 * gk * smoothstep(0.01, 0.22, near);
            c = mix(c, floorCol.rgb, 0.42 * gk);
        }
    }

    // ── the missing quarter: nothing lies in it but the hub, which a dark line sets apart while the cover shows
    if (abs(cut.x) > 0.001) {
        float rr = length(pos), hub = smoothstep(0.315, 0.29, rr);
        float open = smoothstep(-0.008, 0.008, -min(pos.x * sign(cut.x), pos.y * sign(cut.y)));
        float line = 1.0 - smoothstep(0.29, 0.315, rr) * smoothstep(0.345, 0.32, rr) * k.x * (1.0 - glyphK);
        alpha *= mix(1.0, max(open * line, hub * k.x), abs(cut.x));
    }

    // ── leaving: the sleep timer lets it fall, a song change pours it out by the mouth ──
    if (drain > 0.001) {
        float f = clamp((drain * 1.25 - s3) / 0.25, 0.0, 1.0);
        pos.y = mix(pos.y, sqrt(max(0.0, 0.97 - pos.x * pos.x)), f * f); alpha *= 1.0 - f * f;
    }
    if (pour > 0.001) {
        float far = min(1.0, length(pos - mouth) / (length(mouth) + 1.0));
        float p = clamp(pour * 1.75 - 0.75 * (0.75 * far + 0.25 * s2), 0.0, 1.0);
        float e = p * p * (3.0 - 2.0 * p);
        vec2 to = mouth + vec2(s1 - 0.5, s3 - 0.5) * 0.1;
        pos = mix(pos, to, e) + side * perp(to - pos) * e * (1.0 - e) * (0.55 + 0.5 * s2) * mix(1.0, 0.3, abs(cut.x));      // it keeps to the neck
        float slim = clamp((abs(mouth.x) - 3.0) / 3.0, 0.0, 1.0), past = smoothstep(0.55, 1.35, pos.x * sign(cut.x));
        pos.y = mouth.y + (pos.y - mouth.y) * mix(1.0, 0.24, slim * past);      // and draws together where the neck is thin
        alpha *= 1.0 - smoothstep(0.72, 1.0, p);
    }

    if (alpha < 0.012) { gl_Position = vec4(0.0, 0.0, 0.0, 1.0); return; }
    float rd = size * 0.5 * (1.0 + lift * 3.0);
    vColor = vec4(clamp(c + lift * 1.6, 0.0, 1.0), alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(centre + pos * rad + corner * (rd + 1.0), 0.0, 1.0);
}
