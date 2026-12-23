// inkhold.glsl — the uniform block inkhold.vert and inkhold.frag share (a ShaderEffect gives both stages one block).
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    vec4 from;         // x, y, width, height of the picture where it leaves
    vec4 to;           // and where it lands
    vec4 ink;          // the colour some grains take on the way (premultiplying is done in the fragment stage)
    vec2 grid;         // grains across and down
    float qt_Opacity;
    float cols;        // mesh columns
    float first;       // the first grain of this part (one mesh holds 16000)
    float q;           // 0..1, linear
    float fall;        // 1: the picture runs down and is gone; `to` is ignored
    float startA;      // opacity it leaves with
    float endA;        // opacity it lands with
    float fault;       // 1: every grain takes the ink colour (a refused drop)
    float floorY;      // nothing falls past this
    float radFrom;
    float radTo;
};
