#version 440
// inkwell-ring.vert — the ring of ink round Inkwell's well (modules/inkwell/InkwellRing.qml): five loose strands painted
// up to the playhead that carry the spectrum, and a dotted track for the rest of the song. A live stream has no end, so
// its ring is whole. Same quad layout as inkwell-grains.vert; closed form, the CPU only moves the clocks.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec4 vColor;
layout(location = 1) out float vCol;
layout(location = 2) out vec3 vDot;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cols;
    float rad;         // the well's radius, px
    float track;       // dots in the track
    vec2 centre;
    float prog;        // 0..1 round the ring
    float live;        // 1: no length, the ring is whole
    float idle;        // 1: nothing playing, only the track
    float flow;        // how far the ink has run
    float time;
    float sway;        // 0 paused, 1 playing
    float calm;        // muted: 0.25
    float energy;
    float race;        // repeat came on: one crest round the ring, 0..1 (-1 none)
    float share;       // share of the grains in use (a small well needs fewer)
    float scale;       // grain size
    float from;        // where the ring starts, and how far round it goes, radians
    float span;
    float fit;         // how close to the cover it lies
    mat4 specA;        // bins 0..15
    mat4 specB;        // bins 16..31
    vec4 inkA;
    vec4 inkB;
    vec4 textCol;
};

out gl_PerVertex { vec4 gl_Position; };

const float TAU = 6.2831853;

float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
float bin(float i) {
    i = clamp(floor(i), 0.0, 31.0);
    int k = int(mod(i, 16.0)), row = k / 4, c = k - row * 4;
    return i < 16.0 ? specA[c][row] : specB[c][row];
}
float specAt(float f) { return bin(abs(fract(f * 2.0) * 2.0 - 1.0) * 31.0); }

void main() {
    float col = floor(qt_MultiTexCoord0.x * (cols - 1.0) + 0.5);
    float q = floor(col / 2.0);
    vec2 corner = vec2(mod(col, 2.0), qt_MultiTexCoord0.y) * 2.0 - 1.0;
    vCol = col; vColor = vec4(0.0); vDot = vec3(0.0);
    gl_Position = vec4(0.0, 0.0, 0.0, 1.0);
    float ang, r, alpha, size; vec3 c;
    if (q < 900.0) {                                     // the track
        if (q >= track || live > 0.5) return;
        float f = q / track;
        if (f < prog && idle < 0.5) return;
        ang = f * span; r = 1.2 + specAt(f) * sway * calm * 0.05;
        c = textCol.rgb; alpha = 0.42; size = 1.15 * scale;
    } else {                                             // the strands
        float i = q - 900.0, z = h(i, 1.0), lane = mod(i, 5.0) - 2.0;
        if (idle > 0.5 || h(i, 7.0) > share || (live < 0.5 && z > 0.25 + prog * 1.1)) return;
        float j = (h(i, 2.0) + h(i, 3.0) + h(i, 4.0) - 1.5) * 0.02, tone = h(i, 5.0);
        float u = fract(h(i, 6.0) + flow * (0.012 + tone * 0.03));
        float f = live > 0.5 ? fract(u + time * 0.02) : u * prog;
        ang = f * span;
        float env = live > 0.5 ? 0.8 + 0.3 * sin(ang * 2.0) : min(1.0, 0.18 + u * 3.2) * (0.72 + 0.38 * sin(ang * 2.3 + 1.0 + time * 0.25));
        float v = specAt(f) * sway * calm, d = (1.0 - u) * prog * TAU * 1.2;
        float head = live > 0.5 ? 0.0 : exp(-d * d * 420.0);
        r = 1.19 + (lane * 0.034 + sin(ang * 3.0 + lane * 1.9 + time * 0.45) * 0.026) * env * (1.0 - head * 0.92)
            + j * (1.0 + head * 1.3) + v * (0.03 + 0.07 * z * z * z) * lane * 0.5;
        if (z > 0.965) r += 0.09 * energy * sway * fract(time * 1.3 + tone * 9.0);
        r = min(r, 1.44);
        float m = 0.5 + 0.5 * sin(ang * 1.35 + lane * 0.35 + 3.6);
        c = z < 0.1 ? mix(inkA.rgb, textCol.rgb, 0.75) : mix(inkA.rgb, inkB.rgb, m * m * m * 0.85);
        if (head > 0.4) c = mix(c, textCol.rgb, head * 0.8);
        if (race >= 0.0) {
            float w = abs(fract(f - race + 1.5) - 0.5), hh = exp(-w * w * 220.0);
            r += hh * 0.05; c = mix(c, textCol.rgb, hh);
        }
        alpha = (0.45 + 0.5 * fract(i * 0.37)) * (1.0 - 0.35 * abs(j) / 0.03) * mix(0.82, 1.0, sway);
        size = (0.95 + fract(i * 0.53) * 0.95 + head * 0.7) * scale;
        ang += head * (fract(i * 0.71) - 0.5) * 0.09;
    }
    ang += from;
    r = 1.0 + (r - 1.0) * fit;
    float rd = size * 0.62;
    vColor = vec4(c, alpha * qt_Opacity);
    vDot = vec3(corner * (rd + 1.0), rd);
    gl_Position = qt_Matrix * vec4(centre + vec2(cos(ang), sin(ang)) * r * rad + corner * (rd + 1.0), 0.0, 1.0);
}
