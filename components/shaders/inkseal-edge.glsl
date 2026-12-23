// inkseal-edge.glsl — the wet edge of the lock screen's pour, shared by inkseal-{clock,ring}.vert and inkseal-cover.frag.
// kind 0: no pour. 1: the cover comes down over the desktop. 2: it drains away downwards.
float h(float n, float s) { return fract(sin(n * 12.9898 + s * 78.233) * 43758.5453); }
float gauss(float n, float s) { return (h(n, s) + h(n, s + 1.7) + h(n, s + 3.1) - 1.5) / 1.5; }
float frontY(float x, float q, float ph, float kind, float height) {
    float k = height / 660.0, u = x / k;
    float drip = pow(sin(u * 0.0171 + ph * 1.3) * 0.5 + 0.5, 5.0) * 88.0 * (kind > 1.5 ? -1.0 : 1.0);
    float wave = sin(u * 0.0092 + ph) * 34.0 + sin(u * 0.023 + ph * 2.1) * 17.0 + sin(u * 0.061 + ph * 3.7) * 6.0;
    return mix(-40.0 * k, height + 60.0 * k, q * q * (3.0 - 2.0 * q)) + (wave + drip) * sin(q * 3.14159265) * k;
}
// a grain the draining edge has reached is carried along by it, spreading a little sideways
vec2 carried(vec2 p, float i, float sd, float q, float ph, float kind, float height) {
    if (kind < 1.5) return p;
    float k = height / 660.0, f = frontY(p.x, q, ph, kind, height) + sd * sd * 60.0 * k;
    if (p.y >= f) return p;
    p.x += sin(i * 12.99) * sin(i * 4.1) * min(150.0 * k, (f - p.y) * 0.4);
    p.y = frontY(p.x, q, ph, kind, height) + sd * sd * 60.0 * k;
    return p;
}
