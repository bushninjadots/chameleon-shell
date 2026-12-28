#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-tunnel.frag — Deep tunnel of the visualiser screen (modules/visuals): the light at the edges of what flies past, and the whole picture once more, smaller.
#include "visuals.glsl"
#include "visuals-past.glsl"

void main() {
    vec2 p = here();
    vec3 c = past(p), e = past(rot(3.1416)*p*0.62);
    float d = 0.0035;
    vec2 g = vec2(light(past(p+vec2(d, 0)))-light(past(p-vec2(d, 0))), light(past(p+vec2(0, d)))-light(past(p-vec2(0, d))));
    vec3 bl = (past(p+vec2(0.012, 0))+past(p-vec2(0.012, 0))+past(p+vec2(0, 0.012))+past(p-vec2(0, 0.012)))*0.25;
    c = max(c+(c-bl)*2.2, 0.0);
    c = pow(c, vec3(1.35))*2.6+e*e*0.5;
    c += ink(time*0.07+0.6)*clamp(dot(g, normalize(p+0.001))*-2.2, 0.0, 1.0)*1.1;
    c += vec3(1.0, 0.96, 0.92)*pow(clamp(light(c)-0.55, 0.0, 1.0), 2.0)*0.6;
    fragColor = vec4(tone(c), 1.0)*qt_Opacity;
}
