shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform vec3 vorne;
uniform vec3 hinten;
uniform vec4 licht;
uniform bool eigen;
uniform vec3 frei=vec3(19.);
varying vec3 eye;
varying vec2 world;
varying vec2 local;
varying float fade;

void vertex(){
 vec2 back=normalize(MODEL_MATRIX[2].xz);
 vec2 right=vec2(back.y,-back.x);
 vec2 center=MODEL_MATRIX[3].xz;
 vec2 ray=CAMERA_POSITION_WORLD.xz-center;
 eye=vec3(dot(ray,right),CAMERA_POSITION_WORLD.y,-dot(ray,back));
 fade=1.-smoothstep(31.,53.,length(ray));
 local=vec2(VERTEX.x,-VERTEX.z);
 world=center+right*local.x-back*local.y;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world.x,.009,world.y,1.);
}

float gloss(vec3 v,vec3 p,vec3 source,vec2 grain,float wet){
 vec3 l=normalize(source-p);
 vec3 h=l+v;
 vec2 slope=h.xz/max(.055,h.y)+grain;
 float q=1./(1.+dot(slope,slope)*mix(18.,52.,wet));
 return q*q*(1.-smoothstep(5.,10.4,p.z));
}

void fragment(){
 bool front=local.y>0.;
 float z=abs(local.y);
 float x=abs(local.x);
 float wet=licht.y;
 vec3 lens=front?vorne:hinten;
 float t=z-lens.z;
 float clipping=smoothstep(-.125,.43,t);
 if(front){
  float side=mix(frei.x,frei.z,step(0.,local.x));
  float reach=mix(frei.y,side,smoothstep(.03,.61+.101*z,x));
  clipping*=licht.z*(1.-smoothstep(reach-clamp(reach*.17,.32,2.65),reach+.19,z));
 }
 float level=licht.x*fade*clipping;
 if(level<.0001)discard;
 vec4 detail=texture(patina,world/16.);
 vec4 pore=texture(patina,world.yx*.3231);
 float flecks=clamp(.78+.14*detail.a+.197*pore.r-.219*detail.g,.44,1.18);
 float pool=smoothstep(.444,.696,detail.b-.34*detail.g);
 float strength=.0;
 if(wet>.01){
  vec3 p=vec3(local.x,0.,z);
  vec3 v=normalize(vec3(eye.x,eye.y,front?eye.z:-eye.z)-p);
  vec2 grain=(pore.ra-.5)*.386+(detail.aa-.5)*.273;
  float l=gloss(v,p,lens,grain,pool);
  float r=gloss(v,p,lens*vec3(-1.,1.,1.),grain,pool);
  strength=(l+r)*wet*(.174+.906*pool)*(.47+.57*flecks);
 }
 vec3 rgb;
 if(front){
  float fall=1.-smoothstep(3.,16.8,t);
  float spread=.73+.246*t;
  float line=abs(x-lens.x-t*.052);
  float width=1.-smoothstep(.0,spread,line);
  float core=(.65+.35*smoothstep(.02,1.64,t))*(1.-smoothstep(1.64,7.6,t));
  float broad=1.-smoothstep(.03,1.19+.257*t,x);
  float cone=(.191*width+.111*core*(.65*width+.35*broad)+.177*broad)*fall;
  if(eigen)cone*=.18;
  rgb=vec3(.922,.943,1.)*(cone*flecks*(1.-.231*wet)+strength*(eigen?.769:1.247));
 }else{
  float reverse=step(1.5,licht.w);
  float brake=licht.w-2.*reverse;
  float bulb=1.-smoothstep(.0,.667+.23*t,abs(x-lens.x));
  float fall=1.-smoothstep(.06,3.54,t);
  float cone=(.85*bulb+.15*(1.-smoothstep(0.,2.15,x)))*fall;
  vec3 tail=vec3(1.,.092,.043)*(.161*licht.z+.537*brake)+vec3(.583,.594,.6)*reverse;
  rgb=tail*(.594*cone*flecks+strength*1.037);
 }
 ALBEDO=nordfarbe(rgb);
 ALPHA=level;
}
