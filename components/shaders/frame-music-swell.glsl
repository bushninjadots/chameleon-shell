// frame-music-swell.glsl — what frame-music-swell.vert and .frag share: the uniforms (components/FrameSwellField.qml sets them)
// and where the empty middle of the screen begins, so the mesh leaves out exactly what the pixels would.
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 opening;        // the frame's opening: x0, y0, x1, y1
    vec4 edges;          // top, right, bottom, left: swells (1) or stays still (0)
    vec4 geometry;       // depth px, span, position, taper
    vec4 corner;         // how far down an open panel at the top reaches, chamfer, blend, joined
    vec4 material;       // thickness, detail, glow, materialIndex
    vec4 appearance;     // bodyOpacity, crestStrength, glowSpread, audioRange
    vec4 response;       // bassDrive, trebleDrive, transientStrength, beatGlow
    vec4 effects;        // effectIndex, effectStrength, colorModeIndex, shapeIndex
    vec4 motion;         // idleMotion, colorSpeed, direction
    mat4 sound;          // what moves with every picture, in two pieces: the twelve bands, and energy, pulse, onset, presence (0 = resting frame)
    mat4 fading;         // their peaks, and the phase
    vec4 line;           // width, keyline width, keyline alpha, halo alpha
    vec4 frame;          // how far a resting line takes the music's colours, swell strength, the swell's height at an open panel's mouth px, reach of a panel at the bottom
    vec4 hold;           // spans an open panel grows out of: top x0, x1, bottom x0, x1
    vec4 holdAmount;     // top, bottom, corner radius at the top, at the bottom (a tab near a corner leaves it less room)
    vec4 cover;          // where an open panel starts, px off the opening: top, bottom (it hangs from a bay's floor); room beside a floating bar's notch; how deep the plate is filled here, for the line
    vec4 barTop;         // a floating bar the frame flows round while it plays (same layout as a bay)
    vec4 barBottom;
    vec4 fillet;         // rounding of the bays' shoulders on the top, bottom, left and right edge
    vec4 lineColor;
    vec4 inkColor;       // keyline
    vec4 plateColor;     // the frame's fill, top and bottom of the screen
    vec4 plateColorEnd;
    vec4 top0;           // bays: centre along the edge, half width at the floor, depth, slope run per px of depth (negative: S-curved shoulders)
    vec4 top1;
    vec4 top2;
    vec4 top3;
    vec4 top4;
    vec4 top5;
    vec4 bottom0;
    vec4 bottom1;
    vec4 bottom2;
    vec4 bottom3;
    vec4 bottom4;
    vec4 bottom5;
    vec4 left0;
    vec4 left1;
    vec4 right0;
    vec4 right1;
    vec4 primaryColor;
    vec4 secondaryColor;
    vec4 tertiaryColor;
    vec4 drop0;          // broken-off drops: x, y, radius, stretch along the way they fly
    vec4 drop1;
    vec4 drop2;
    vec4 drop3;
    vec4 drop4;
    vec4 drop5;
    vec4 pull0;          // the edge raised round a point of it: x, y, half width, height
    vec4 pull1;
    vec4 bolt0;          // lightning from one point of the frame to another
    vec4 bolt1;
    vec4 bolt2;
    vec4 boltGlow;       // strength of each
    vec4 boltSeed;
    vec4 spark;          // the song: place on the loop, strength (0 = off), and that place as a point: x, y
    vec4 crest;          // an alert: place on the loop, how far off it its two crests are (loop), height px, urgent
    vec4 drain;          // battery: how much of the frame is lit from the bottom up, on; seconds; rounding of the widgets below
    vec4 alertColor;
    vec4 panel0;         // widgets that hang from the frame: centre along the edge, half width, depth, edge (0 top, 1 right, 2 bottom, 3 left)
    vec4 panel1;
    vec4 panel2;
    vec4 panel3;
    vec4 panel4;
    vec4 panel5;
    vec4 panel6;
    vec4 panel7;
    vec4 pointA;         // sharp points on the lower edge (the dark room's numbers): three places along it, how wide they are
    vec4 pointB;         // three more places
    vec4 riseA;          // their heights px
    vec4 riseB;
} u;

float deepOf(vec4 a, vec4 b, vec4 c) { return max(a.z, max(b.z, c.z)); }

// how wide the glow is, how far in from the edge anything of the frame can reach (without an alert or a reach for the
// pointer), and how far the middle of the screen, where nothing is ever drawn, lies off the opening
float glowSpread() { return mix(5.0, 26.0, u.appearance.z); }
float reachOf() { return u.geometry.x * 0.74 + 12.0 + glowSpread() * (u.effects.x >= 3.5 && u.effects.x < 4.5 ? 9.0 : 5.0); }   // the glow's tail
float deepestOf() {
    return max(max(max(deepOf(u.top0, u.top1, u.top2), deepOf(u.top3, u.top4, u.top5)), max(deepOf(u.bottom0, u.bottom1, u.bottom2), deepOf(u.bottom3, u.bottom4, u.bottom5))),
               max(max(deepOf(u.left0, u.left1, u.right0), u.right1.z), max(u.barTop.z, u.barBottom.z)));
}
float emptyFrom(float reach, float deepest) { return reach + deepest * 1.5 + u.geometry.x * 0.1; }
