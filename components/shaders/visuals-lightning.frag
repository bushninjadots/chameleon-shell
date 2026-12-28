#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-lightning.frag — Lightning of the visualiser screen (modules/visuals): arcs from side to side over slow clouds; six bands strike.
#include "visuals.glsl"

float bolt(vec2 u, float x, float k, float sd, float amp) {
    float a = 0.0, w = 0.5, f = 1.6;
    for (int i = 0; i<7; i++) {
        a += (noise(vec2(x*f*4.0+sd, k*7.3+float(i)*3.1))-0.5)*w;
        w *= 0.56;
        f *= 2.03;
    }
    return u.y-a*amp*(1.0-x*x*0.8);
}
void main() {
    vec2 u = (here()*min(box.x, box.y)/box.y);
    float x = u.x*2.0*box.y/box.x, l = level(x), X = x*max(1.0, box.x/box.y)*0.5;
    vec3 c = vec3(0);
    float px = 1.2/box.y;
    for (int i = 0; i<6; i++) {
        float k = float(i), rt = 9.0+2.0*k, q = floor(time*rt), f = fract(time*rt), am = 0.35+1.2*max(l, 0.35*loud);
        float d = abs(mix(bolt(u, X, k, hash1(q+k*31.0)*40.0, am), bolt(u, X, k, hash1(q+1.0+k*31.0)*40.0, am), smoothstep(0.5, 1.0, f)));
        float on = i==0?0.7+0.4*loud:smoothstep(0.12, 0.55, band(i*2))*(0.35+0.65*step(0.3, hash1(q*1.7+k)));
        vec3 h = i==0||i==3?inkA.rgb:i==1||i==4?inkB.rgb:inkC.rgb;
        c += on*(h*(0.005+0.006*l)*max(1.0/(d+0.006)-6.0, 0.0)+vec3(1.0, 0.97, 0.95)*smoothstep(px*2.2, 0.0, d)*(0.9+l));
    }
    float cl = noise(u*2.2+time*0.12)*0.6+noise(u*5.0+time*0.2)*0.4;
    c += mix(inkA.rgb, inkB.rgb, 0.5+0.5*x)*cl*cl*(0.06+0.10*exp(-beat*3.0)*low);
    fragColor = vec4(tone(c), 1.0)*qt_Opacity;
}
