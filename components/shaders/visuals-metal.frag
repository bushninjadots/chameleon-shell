#version 440
#extension GL_GOOGLE_include_directive : require
// visuals-metal.frag — Liquid metal of the visualiser screen (modules/visuals): twelve drops, one a band, that run together; polished like mercury.
#include "visuals.glsl"

float F(vec2 p) {
    p += 0.035*vec2(noise(p*3.0+time*0.4), noise(p*3.0-time*0.3+9.0))-0.0175;
    float f = 0.0;
    for (int i = 0; i<12; i++) {
        float k = float(i), b = band(i), t = time*(0.16+0.05*hash1(k))+k*2.4, w = 0.10+0.030*k*(1.0+0.5*b);
        vec2 e = vec2(cos(t+sin(t*0.7)*0.8)*w*min(1.5, box.x/min(box.x, box.y)), sin(t*1.13+k)*w*min(1.4, box.y/min(box.x, box.y)));
        float r = (0.115-0.0052*k)*(0.55+0.75*b)+0.012;
        vec2 d = p-e;
        f += r*r/(dot(d, d)+0.0004);
    }
    return f;
}
void main() {
    vec2 p = here();
    float f = F(p), e = 0.0022;
    vec2 g = vec2(F(p+vec2(e, 0))-F(p-vec2(e, 0)), F(p+vec2(0, e))-F(p-vec2(0, e)))/(2.0*e);
    float aa = clamp((f-1.0)/(length(g)*1.5/min(box.x, box.y)+0.0001)+0.5, 0.0, 1.0), h = clamp(1.0-1.0/max(f, 1.0), 0.0, 1.0);
    vec3 n = normalize(vec3(-g/sqrt(dot(g, g)+14.0)*pow(1.0-h, 1.1)*1.25, 0.22+h*0.9));
    n.xy += 0.10*vec2(noise(p*9.0+time*0.5)-0.5, noise(p*9.0-time*0.5+4.0)-0.5)*h;
    n = normalize(n);
    vec3 r = reflect(vec3(0, 0, -1), n);
    float y = r.y+0.10*sin(r.x*5.0+time*0.7);
    float band1 = smoothstep(0.02, 0.10, y)*smoothstep(0.62, 0.30, y), band2 = smoothstep(0.70, 0.80, y), lo = smoothstep(-0.10, -0.75, y), sd = smoothstep(0.45, 0.9, abs(r.x));
    vec3 c = vec3(0.006)+mix(inkA.rgb, vec3(1), 0.18)*band1*(0.45+0.6*loud)+mix(vec3(1), inkB.rgb, 0.35)*band2*0.9+inkB.rgb*lo*(0.10+0.7*low)*(1.2-h)+inkC.rgb*sd*(0.45+0.8*band(6))+vec3(1.0)*pow(max(0.0, dot(r, normalize(vec3(-0.35, 0.62, 0.70)))), 60.0)*1.6;
    c += ink(p.x+time*0.05)*pow(1.0-h, 5.0)*0.35;
    float gl = clamp(f, 0.0, 1.0);
    vec3 bg = ink(length(p)*1.2-time*0.06)*(pow(gl, 3.0)*(0.10+0.45*low)+0.015);
    float ringr = beat*1.1;
    bg += ink(0.3+time*0.05)*glowLine(length(p)-ringr, 0.02+0.05*beat)*0.22*exp(-beat*3.0);
    fragColor = vec4(tone(mix(bg, c, aa)), 1.0)*qt_Opacity;
}
