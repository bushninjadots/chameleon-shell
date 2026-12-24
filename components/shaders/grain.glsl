// grain.glsl — how the ink shaders draw thousands of loose quads with one GridMesh (3n-1 x 1). Grain q owns the vertex columns
// 3q, 3q+1 and 3q+2: the first has both its ends at one corner, the second at the two corners beside it, the last at the far
// one. So the mesh is a line without area between two grains, and nothing is filled there. With two columns a grain, that
// stretch is a sliver across half the screen for every grain, thrown away pixel by pixel: most of what the ink used to cost.
// A mesh holds 65535 vertices, 10922 grains; more grains take several meshes (`first`: where this one starts).
float grainColumn(float x, float n) { return floor(x * (3.0 * n - 1.0) + 0.5); }
// the corner of vertex (col, row), 0..1 each way
vec2 grainCorner(float col, float row) { float k = mod(col, 3.0); return k < 0.5 ? vec2(0.0) : k > 1.5 ? vec2(1.0) : vec2(row, 1.0 - row); }
