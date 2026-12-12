#version 440
// inkform-field.frag — colours inkform-field.vert's quads; drops the connector cells between them.
layout(location = 0) in vec4 vColor;
layout(location = 1) in float vCol;
layout(location = 2) in vec2 vAA;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 res;
    vec2 ringC;
    float ringR;
    float t;
    float live;
    float reduced;
    float formed;
    float hasIcon;
    float elapsed;
    float dropDust;
    float mStr;
    float wakeStr;
    float hasBg;
    float cols;
    vec2 mouse;
    vec2 wake;
    vec2 mvel;
    vec2 streamFrom;
    vec4 rowsA;
    vec4 rowsB;
    float focusY;
    float rowStartX;
    vec4 textCol;
    vec4 primary;
    vec4 secondary;
    vec4 tertiary;
    vec4 accent;
    vec4 idleCol;
};

void main() {
    if (mod(vCol, 2.0) > 1.001 || vColor.a <= 0.003) discard;   // a connector, or a hidden quad
    float cover = clamp(vAA.y + 0.5 - abs(vAA.x), 0.0, 1.0);    // a line's coverage across its width
    float a = clamp(vColor.a, 0.0, 1.0) * cover * qt_Opacity;
    fragColor = vec4(vColor.rgb * a, a);
}
