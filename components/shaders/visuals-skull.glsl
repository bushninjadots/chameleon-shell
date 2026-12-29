// visuals-skull.glsl — what the shaders of the Skull look share (modules/visuals/SkullLook.qml): the block of visuals.glsl,
// then its own. Units: the skull is 400 wide, the middle of its head is 0, 0 and y goes down (Skull.js).
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;          // runs faster when it is loud
    float beat;          // seconds since the last beat
    float low;           // the bass, 0..1
    float loud;          // everything, 0..1
    vec2 box;            // px
    vec4 inkA;
    vec4 inkB;
    vec4 inkC;
    vec4 bandsA;
    vec4 bandsB;
    vec4 bandsC;
    vec4 ground;         // the three colours of the poster
    vec4 bone;
    vec4 light;
    vec4 sight;          // units: how broad and high the screen is, its middle; w: one pixel
    vec4 rings;          // their middle, how large, how much they move
    vec4 finger;         // the pointer, whether it is there; w: how loud, against the song's loudest
    vec4 shock;          // the wave of a scream: where from, its age; w: how loud the scream is now
    vec4 pastA;          // the bass of the last half second
    vec4 pastB;
    vec4 turn;           // pitch, yaw, roll; w: how deep the relief is
    vec4 at;             // where this part lies; zw: its size
    vec4 pivot;          // what it turns round, in its picture; z: 1 the skull; w: 1 only the front of the jaw
    vec4 eyes;           // the two embers, in units from the pivot
    vec4 lamp;           // the lamp in the mouth: where on the screen, how large; w: how bright this part is lit
    vec4 cord;           // the sound line: from x, y, to y; w: how the jaw swings
    vec4 pluck;
    vec4 play;           // how far the line may reach, its first and last straight part, how fast a beat fades
};
float band(int i) {
    vec4 v = i < 4 ? bandsA : i < 8 ? bandsB : bandsC;
    int k = i - (i / 4) * 4;
    return k == 0 ? v.x : k == 1 ? v.y : k == 2 ? v.z : v.w;
}
float level(float x) {
    float f = clamp(abs(x), 0.0, 1.0) * 11.0;
    int i = int(min(floor(f), 10.0));
    return mix(band(i), band(i + 1), smoothstep(0.0, 1.0, f - float(i)));
}
float hash1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
vec2 unit(vec2 tex) { return vec2((tex.x - 0.5) * sight.x, sight.z + (tex.y - 0.5) * sight.y); }
