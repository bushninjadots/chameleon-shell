#version 440
// visuals-open.frag — the visualiser screen opening out of the music player's cover, and going back into it
// (modules/visuals/VisualsScreen.qml): the picture inside a circle that grows, with light along its edge.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float reach;         // the circle's radius, px; less than 0: the whole picture
    vec2 box;            // px
    vec2 middle;         // px
    vec4 rim;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec4 c = texture(source, qt_TexCoord0);
    if (reach >= 0.0) {
        float d = reach - length(qt_TexCoord0 * box - middle);
        c.rgb += rim.rgb * exp(-max(d, 0.0) / 26.0) * 0.8 * c.a;
        c *= smoothstep(-1.0, 1.0, d);
    }
    fragColor = c * qt_Opacity;
}
