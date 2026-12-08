precision mediump float;
/* @resolution */ uniform vec2 u_res;
/* @time */ uniform float u_time;
/* @color */ uniform vec4 u_ink;
/* @color */ uniform vec4 u_glow;
/* @range 0 2 */ uniform float u_amp;
/* @range -2 2 */ uniform float u_flow;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5);}
void main(){
 vec2 p=gl_FragCoord.xy; vec2 cell=floor(p/4.0)*4.0+2.0; vec2 uv=cell/u_res;
 float t=u_time*0.6; float a=0.0;
 for(int i=0;i<4;i++){float fi=float(i);
  float x=uv.x*(3.0+fi)-t*u_flow*(0.6+0.2*fi);
  float y=0.5+0.18*sin(x+fi*1.7)*u_amp+0.06*sin(uv.x*11.0+fi-t*1.3);
  float w=0.05+0.035*sin(uv.x*5.0+fi*2.3+t);
  float d=abs(uv.y-y)/w;
  float tw=0.55+0.45*sin(t*3.0+h(cell+fi)*6.28);
  a=max(a,(1.0-smoothstep(0.0,1.0,d))*(0.35+0.65*h(cell))*tw);}
 float r=length(p-cell); float dt=1.0-smoothstep(0.6,1.2,r);
 vec4 c=mix(u_ink,u_glow,smoothstep(0.5,1.0,a));
 gl_FragColor=vec4(c.rgb,c.a*a*dt);
}