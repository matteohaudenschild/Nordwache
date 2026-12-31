shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_back, depth_draw_never, blend_add, fog_disabled, shadows_disabled;
#include "res://code/Farbraum.gdshaderinc"
uniform sampler2D tiefe:hint_depth_texture,filter_nearest,repeat_disable;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform vec3 vorne;
uniform vec3 hinten;
uniform vec4 licht;
uniform vec4 zustand=vec4(1.);
uniform bool eigen;
uniform vec3 frei=vec3(19.);
varying flat vec3 eye;
varying flat vec2 center;
varying flat vec2 back;
varying flat vec2 right;
varying flat float fade;

void vertex(){
 back=normalize(MODEL_MATRIX[2].xz);
 right=vec2(back.y,-back.x);
 center=MODEL_MATRIX[3].xz;
 vec2 ray=CAMERA_POSITION_WORLD.xz-center;
 eye=vec3(dot(ray,right),CAMERA_POSITION_WORLD.y,-dot(ray,back));
 fade=1.-smoothstep(31.,53.,length(ray));
 vec2 pos=center+right*VERTEX.x+back*VERTEX.z;
 VERTEX=(VIEW_MATRIX*vec4(pos.x,VERTEX.y,pos.y,1.)).xyz;
}

float gloss(vec3 v,vec3 p,vec3 source,vec2 grain,float wet){
 vec3 l=normalize(source-p);
 vec3 h=l+v;
 vec2 slope=h.xz/max(.055,h.y)+grain;
 float q=1./(1.+dot(slope,slope)*mix(18.,52.,wet));
 return q*q*(1.-smoothstep(5.,10.4,p.z));
}

void fragment(){
 // Nur die tatsächlich sichtbare Fahrbahn anstrahlen. Das Licht darf
 // weder Reifen noch Bordsteinkanten oder die Schuhe eines Passanten schneiden.
 vec2 mat=vec2(INV_PROJECTION_MATRIX[2].w,INV_PROJECTION_MATRIX[3].w);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 mat=vec2(mat.x*2.,mat.y-mat.x);
#endif
 float raw=textureLod(tiefe,SCREEN_UV,0.).x;
 float range_m=1./max(.0001,dot(vec2(raw,1.),mat));
 vec3 hit=(INV_VIEW_MATRIX*vec4(VERTEX*(range_m/max(.0001,-VERTEX.z)),1.)).xyz;
 vec3 slope=cross(dFdx(hit),dFdy(hit));
 float normal_y=abs(slope.y)/max(1.e-10,length(slope));
 float ground=(1.-smoothstep(.032,.054,hit.y))*(1.-smoothstep(.045,.087,-hit.y));
 ground*=smoothstep(.476,.827,normal_y);
 vec2 world=hit.xz;
 vec2 local=vec2(dot(world-center,right),-dot(world-center,back));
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
 float level=licht.x*fade*clipping*ground;
 if(level<.0001)discard;
 vec4 detail=texture(patina,world/16.);
 vec4 pore=texture(patina,world.yx*.3231);
 float flecks=clamp(.78+.14*detail.a+.197*pore.r-.219*detail.g,.44,1.18);
 float pool=smoothstep(.444,.696,detail.b-.34*detail.g);
 vec2 bulbs=front?zustand.xy:zustand.zw;
 float strength=.0;
 if(wet>.01){
  vec3 p=vec3(local.x,0.,z);
  vec3 v=normalize(vec3(eye.x,eye.y,front?eye.z:-eye.z)-p);
  vec2 grain=(pore.ra-.5)*.386+(detail.aa-.5)*.273;
  float l=gloss(v,p,lens,grain,pool);
  float r=gloss(v,p,lens*vec3(-1.,1.,1.),grain,pool);
  strength=(l*bulbs.y+r*bulbs.x)*wet*(.174+.906*pool)*(.47+.57*flecks);
 }
 vec3 rgb;
 if(front){
  // Zwei überlappende Lichtbündel. Am rechten Rand steigt die
  // Hell-Dunkel-Grenze an. Nach einem Schaden bleibt der Lichtanteil
  // der jeweils intakten Seite auch über der Fahrbahnmitte erhalten.
  float biased=smoothstep(-.83,1.34+.076*t,local.x);
  float limit=mix(11.62,16.75,biased);
  float cutoff=1.-smoothstep(limit*.384,limit,t);
  float lift=.123+.877*smoothstep(.07,2.93,t);
  float attenuation=1./(1.+.0149*(t-4.34)*(t-4.34));
  vec2 aim=vec2(-lens.x,lens.x)+vec2(.009,.058)*t;
  vec2 reach=abs(vec2(local.x)-aim);
  vec2 focal=reach/(.371+.128*t);
  vec2 lobe=1./(vec2(1.)+focal*focal);
  vec2 wide=1.-smoothstep(vec2(.0),vec2(.924+.34*t),reach);
  float side=1.-smoothstep(.97+.17*t,1.64+.217*t,x);
  float core=dot(.284*lobe+.164*wide,bulbs);
  float cone=(core+.056*(bulbs.x+bulbs.y))*side*cutoff*attenuation*lift;
  if(!eigen)cone*=.866;
  vec3 bulb=mix(vec3(1.,.941,.865),vec3(.923,.943,1.),smoothstep(.0,8.,t));
  rgb=bulb*(cone*flecks*(1.-.132*wet)+strength*(eigen?.831:1.291));
 }else{
  float reverse=step(1.5,licht.w);
  float brake=licht.w-2.*reverse;
  vec2 strip=abs(vec2(local.x)-vec2(-lens.x,lens.x));
  float bulb=dot(1.-smoothstep(vec2(.0),vec2(.667+.23*t),strip),bulbs);
  float fall=1.-smoothstep(.06,3.54,t);
  float cone=(.85*bulb+.075*(bulbs.x+bulbs.y)*(1.-smoothstep(0.,2.15,x)))*fall;
  vec3 tail=vec3(1.,.092,.043)*(.161*licht.z+.537*brake)+vec3(.583,.594,.6)*reverse;
  rgb=tail*(.594*cone*flecks+strength*1.037);
 }
 ALBEDO=nordfarbe(rgb);
 ALPHA=level;
}
