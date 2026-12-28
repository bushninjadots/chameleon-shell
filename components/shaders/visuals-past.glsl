// visuals-past.glsl — the picture before this one (VisualsStage.qml): a look bends it a little and draws into it, sixty times
// a second. New light is taken with max(), not added: what is fed back into itself would burn out to white.
layout(binding = 1) uniform sampler2D before;
// past the edge it is mirrored
vec2 placeOf(vec2 p) { return 1.0 - abs(1.0 - mod(vec2(p.x, -p.y) * min(box.x, box.y) / box + 0.5, 2.0)); }
vec3 past(vec2 p) { return texture(before, placeOf(p)).rgb; }
float light(vec3 c) { return dot(c, vec3(0.4, 0.4, 0.2)); }
