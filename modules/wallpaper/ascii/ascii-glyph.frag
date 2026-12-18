#version 440
// ascii-glyph.frag — pass 2 of the ASCII wallpaper (modules/wallpaper/ascii/AsciiField.qml): every pixel finds its
// character cell, reads what ascii-field.frag decided for it (ink, glyph, colour position) and stamps that glyph from the
// atlas (white glyphs, 16 cells a row: the look's ramp, then SPECIAL, then KANA) in the colour stops over the base. The
// cell's alpha is a faint background glow in its colour (a fire's heat, a core's halo). tone carries the theme's ink
// curve: on a light base the floor rises and the glyph mask thickens, so dark ink reads as well as light ink on dark.
// Glyph atlas technique after ASCIIGround's WebGL renderer (https://github.com/Eoic/ASCIIGround, MIT).
// Build: /usr/lib/qt6/bin/qsb --glsl "300 es,150,330" --hlsl 50 --msl 12 -o ascii-glyph.frag.qsb ascii-glyph.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 screen;      // screen w, h (px), cell w, h (px)
    vec4 grid;      // cols, rows, ramp length, ink (the strongest glyph's cover 0..1)
    vec4 base;      // Theme.base
    vec4 c0;        // colour stops: faint, body, highlight
    vec4 c1;
    vec4 c2;
    vec4 tone;      // ink floor (a cell at ink 0), glyph mask gamma, glow strength, 0
};
layout(binding = 1) uniform sampler2D atlas;
layout(binding = 2) uniform sampler2D cells;

void main() {
    vec2 px = qt_TexCoord0 * screen.xy;
    vec2 cell = min(floor(px / screen.zw), grid.xy - 1.0);
    vec4 f = texture(cells, (cell + 0.5) / grid.xy);
    float n = max(2.0, grid.z);
    float g = floor(f.g * 255.0 + 0.5) - 1.0;
    if (g < 0.0) g = clamp(floor(f.r * n), 0.0, n - 1.0);
    float t = f.b;
    vec3 col = t < 0.5 ? mix(c0.rgb, c1.rgb, t * 2.0) : mix(c1.rgb, c2.rgb, t * 2.0 - 1.0);
    // the glow, bilinear between cell centres so it reads as a soft wash, not tiles
    vec2 gq = clamp(px / screen.zw - 0.5, vec2(0.0), grid.xy - 1.0), gi = floor(gq), gf = gq - gi;
    vec2 g1 = min(gi + 1.0, grid.xy - 1.0);
    float glow = mix(mix(texture(cells, (gi + 0.5) / grid.xy).a, texture(cells, (vec2(g1.x, gi.y) + 0.5) / grid.xy).a, gf.x),
                     mix(texture(cells, (vec2(gi.x, g1.y) + 0.5) / grid.xy).a, texture(cells, (g1 + 0.5) / grid.xy).a, gf.x), gf.y);
    vec3 bg = mix(base.rgb, mix(c1.rgb, c2.rgb, 0.5), glow * tone.z);
    if (g < 0.5) { fragColor = vec4(bg, 1.0) * qt_Opacity; return; }
    vec2 local = clamp((px - cell * screen.zw) / screen.zw, 0.0, 1.0);
    vec2 at = (vec2(mod(g, 16.0), floor(g / 16.0)) + local) / vec2(16.0, 4.0);
    float m = pow(texture(atlas, at).a, tone.y);
    float ink = m * mix(tone.x, 1.0, f.r) * grid.w;
    fragColor = vec4(mix(bg, col, ink), 1.0) * qt_Opacity;
}
