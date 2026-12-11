#version 440
// ink-grains.frag — colours ink-grains.vert's quads; drops the connector cells between them.
layout(location = 0) in vec4 vColor;
layout(location = 1) in vec2 vIconUV;
layout(location = 2) in float vUseIcon;
layout(location = 3) in float vCol;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 rect;         // the window, item px
    vec4 area;         // where the dust starts
    vec2 orb;          // the orb / icon centre
    float orbR;
    float ms;          // elapsed ms
    float dur;         // effect length, ms
    float openFx;      // 1 open, 0 close
    float time;        // the orbs' living time, s
    float nHalf;       // rim grains per side
    float step_;       // rim spacing, px
    float nDust;
    float hasIcon;
    float original;    // the icon's own colours
    float cols;        // GridMesh columns (2 per quad)
    vec4 iconBox;      // the icon's opaque bounds in its 32 px texture: centre x, y, span (IconSampler)
    vec4 primary;
    vec4 secondary;
    vec4 textCol;
};
layout(binding = 1) uniform sampler2D icon;

void main() {
    if (mod(vCol, 2.0) > 1.001 || vColor.a <= 0.003) discard;   // a connector, or a hidden quad
    vec3 rgb = vColor.rgb;
    if (vUseIcon > 0.5) {
        vec4 tx = texture(icon, vIconUV);                        // premultiplied
        if (tx.a < 0.5) { if (vUseIcon < 1.5) discard; }         // icon dots: only opaque pixels; grains keep primary
        else {
            vec3 o = tx.rgb / tx.a;
            float l = dot(o, vec3(0.3, 0.59, 0.11));
            rgb = original > 0.5 ? o : (l < 0.5 ? mix(secondary.rgb, primary.rgb, l * 2.0) : mix(primary.rgb, textCol.rgb, (l - 0.5) * 2.0));
        }
    }
    float a = clamp(vColor.a, 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(rgb * a, a);
}
